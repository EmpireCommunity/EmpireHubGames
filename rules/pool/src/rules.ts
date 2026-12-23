import type { GameRules, MatchResult, ModeSpec, Seat, Transition } from "@empirehub/shared-types";

import { parseIntent } from "./intent.ts";
import { groupFor, judge, leftOf, mustCallPocket, rack, spotEight, targets } from "./modes/bola8.ts";
import { simulate } from "./physics.ts";
import { freeCueSpot, HEAD_STRING, inBounds, isFree } from "./table.ts";
import type { Ball, BallInHand, PoolEvent, PoolIntent, PoolLegal, PoolPublicView, PoolState } from "./types.ts";

type Step = Transition<PoolState, PoolEvent>;
type ShotIntent = Extract<PoolIntent, { type: "shot" }>;

const modes: readonly ModeSpec[] = [
  { id: "bola-8", minSeats: 2, maxSeats: 2, teams: false, clock: { kind: "turn", turnMs: 60_000 } },
];

const otherSeat = (state: PoolState, seat: Seat): Seat => (state.seats[0] === seat ? state.seats[1] : state.seats[0]);
const scoreOf = (state: PoolState, seat: Seat): number => {
  const group = groupFor(state, seat);
  return group ? 7 - leftOf(state.balls, group).length : 0;
};

function finished(state: PoolState, reason: MatchResult["reason"], winner: Seat): MatchResult {
  return {
    reason,
    seats: state.seats.map((seat) => ({
      seat,
      outcome: seat === winner ? "win" : "loss",
      score: scoreOf(state, seat),
    })),
  };
}

/**
 * The cue ball is always on the table, so that a player in hand may shoot without placing it first. It moves to a free
 * spot when it was potted, or when it must be behind the head string and is not.
 */
function withCueBall(balls: readonly Ball[], ballInHand: BallInHand): Ball[] {
  const cue = balls.find((ball) => ball.n === 0);
  const others = balls.filter((ball) => ball.n !== 0);
  if (cue && (ballInHand !== "kitchen" || cue.x < HEAD_STRING)) return [...balls];
  return [{ n: 0, ...freeCueSpot(others) }, ...others];
}

/** Gives the turn to the other seat with the cue ball in hand. */
function handOver(state: PoolState, ballInHand: "anywhere" | "kitchen"): PoolState {
  return { ...state, turn: otherSeat(state, state.turn), ballInHand, balls: withCueBall(state.balls, ballInHand) };
}

function shoot(state: PoolState, intent: ShotIntent): Step {
  const seat = state.turn;
  const { angle, power, spin } = intent;
  const simulation = simulate(state.balls, { angle, power, spin });
  const judgement = judge(state, simulation, intent.calledPocket);

  const events: PoolEvent[] = [
    { type: "shot", seat, durationMs: simulation.durationMs, tracks: simulation.tracks },
  ];
  if (judgement.foul) events.push({ type: "foul", seat, code: judgement.foul });

  const next: PoolState = {
    ...state,
    balls: judgement.spotEight ? spotEight(simulation.balls) : simulation.balls,
    groups: judgement.groups,
    breaking: false,
    ballInHand: null,
  };

  if (judgement.winner !== null) {
    const settled = { ...next, balls: withCueBall(next.balls, null) };
    return { state: { ...settled, result: finished(settled, "normal", judgement.winner) }, events };
  }
  if (judgement.foul) return { state: handOver(next, state.breaking ? "kitchen" : "anywhere"), events };
  return { state: { ...next, turn: judgement.again ? seat : otherSeat(state, seat) }, events };
}

const toMove = (state: PoolState, seat: Seat): boolean => !state.result && state.turn === seat;

export const rules: GameRules<PoolState, PoolPublicView, null, PoolEvent, PoolLegal> = {
  id: "pool",
  modes,

  init(setup, ctx) {
    const [first, second] = [...setup.seats].sort((a, b) => a - b);
    const validSeats =
      setup.seats.length === 2 && first !== second && setup.seats.every((seat) => Number.isInteger(seat) && seat >= 0);
    // The server builds the setup, so a bad one is a bug and not a player's intent.
    if (setup.mode !== "bola-8" || !validSeats) throw new Error("invalid pool setup");

    const state: PoolState = {
      mode: "bola-8",
      seats: [first!, second!],
      // The lower seat breaks.
      turn: first!,
      balls: withCueBall(rack(ctx), "kitchen"),
      breaking: true,
      ballInHand: "kitchen",
      groups: null,
      result: null,
    };
    return { state, events: [] };
  },

  apply(state, seat, raw) {
    const intent = parseIntent(raw);
    if (!intent) return { ok: false, error: "bad_intent" };
    if (state.result) return { ok: false, error: "illegal_move" };
    if (!toMove(state, seat)) return { ok: false, error: "not_your_turn" };

    if (intent.type === "shot") {
      if (mustCallPocket(state) && intent.calledPocket === undefined) return { ok: false, error: "illegal_move" };
      return { ok: true, ...shoot(state, intent) };
    }

    const { x, y } = intent;
    const others = state.balls.filter((ball) => ball.n !== 0);
    const allowed =
      state.ballInHand !== null &&
      (state.ballInHand === "anywhere" || x < HEAD_STRING) &&
      inBounds(x, y) &&
      isFree(others, x, y);
    if (!allowed) return { ok: false, error: "illegal_move" };
    return { ok: true, state: { ...state, balls: [{ n: 0, x, y }, ...others] }, events: [] };
  },

  legalIntents(state, seat) {
    if (!toMove(state, seat)) return null;
    return {
      shot: true,
      place: state.ballInHand !== null,
      targets: targets(state),
      mustCallPocket: mustCallPocket(state),
    };
  },

  publicView(state) {
    const { mode, balls, breaking, ballInHand, groups } = state;
    return {
      mode,
      balls: balls.map(({ n, x, y }) => ({ n, x: Math.round(x), y: Math.round(y) })),
      breaking,
      ballInHand,
      groups: groups && groups.map((entry) => ({ ...entry })),
      scores: state.seats.map((seat) => ({ seat, score: scoreOf(state, seat) })),
    };
  },

  // Nothing is hidden in pool.
  seatView: () => null,

  toAct: (state) => (state.result ? [] : [state.turn]),

  timeout(state, seat) {
    if (!toMove(state, seat)) return { state, events: [] };
    return {
      state: handOver(state, state.breaking ? "kitchen" : "anywhere"),
      events: [{ type: "foul", seat, code: "timeout" }],
    };
  },

  forfeit(state, seat) {
    if (state.result || !state.seats.includes(seat)) return { state, events: [] };
    return { state: { ...state, result: finished(state, "forfeit", otherSeat(state, seat)) }, events: [] };
  },

  result: (state) =>
    state.result && { reason: state.result.reason, seats: state.result.seats.map((entry) => ({ ...entry })) },
};
