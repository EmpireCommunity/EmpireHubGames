import type { GameRules, MatchResult, ModeSpec, RulesContext, Seat, Transition } from "@empirehub/shared-types";

import { parseIntent } from "./intent.ts";
import { bola8 } from "./modes/bola8.ts";
import { bola9 } from "./modes/bola9.ts";
import { brasileira } from "./modes/brasileira.ts";
import { otherSeat } from "./modes/mode.ts";
import type { PoolMode, Settled } from "./modes/mode.ts";
import { simulate } from "./physics.ts";
import { inBounds, isFree } from "./table.ts";
import type { Ball, ModeId, PoolEvent, PoolIntent, PoolLegal, PoolPublicView, PoolState } from "./types.ts";

type Step = Transition<PoolState, PoolEvent>;
type ShotIntent = Extract<PoolIntent, { type: "shot" }>;

const definitions: Readonly<Record<ModeId, PoolMode>> = {
  "bola-8": bola8,
  "bola-9": bola9,
  "regra-brasileira": brasileira,
};

const modes: readonly ModeSpec[] = Object.keys(definitions).map((id) => ({
  id,
  minSeats: 2,
  maxSeats: 2,
  teams: false,
  clock: { kind: "turn", turnMs: 60_000 },
}));

const modeOf = (state: PoolState): PoolMode => definitions[state.mode];

function finished(state: PoolState, reason: MatchResult["reason"], winner: Seat): MatchResult {
  return {
    reason,
    seats: state.seats.map((seat) => ({
      seat,
      outcome: seat === winner ? "win" : "loss",
      score: modeOf(state).score(state, seat),
    })),
  };
}

/**
 * The cue ball is always on the table, so that a player in hand may shoot without placing it first. It moves to a free
 * spot when it was potted, or when the hand is restricted to an area it is not in.
 */
function withCueBall(state: PoolState): PoolState {
  const { hand } = modeOf(state);
  const cue = state.balls.find((ball) => ball.n === 0);
  const others: Ball[] = state.balls.filter((ball) => ball.n !== 0);
  const restricted = state.ballInHand === "kitchen" || state.ballInHand === "d";
  if (cue && (!restricted || hand.allows(cue.x, cue.y))) return state;
  return { ...state, balls: [{ n: 0, ...hand.spot(others) }, ...others] };
}

/** Puts the cue ball back and closes the match when the mode found a winner. */
function conclude({ state, winner }: Settled, reason: MatchResult["reason"]): PoolState {
  const next = withCueBall(state);
  return winner === null ? next : { ...next, result: finished(next, reason, winner) };
}

function shoot(state: PoolState, intent: ShotIntent, ctx: RulesContext): Step {
  const seat = state.turn;
  const { angle, power, spin } = intent;
  const simulation = simulate(state.balls, { angle, power, spin });
  const settled = modeOf(state).settle(state, simulation, intent.calledPocket, ctx);

  const events: PoolEvent[] = [
    { type: "shot", seat, durationMs: simulation.durationMs, tracks: simulation.tracks },
  ];
  if (settled.foul) events.push({ type: "foul", seat, code: settled.foul });
  return { state: conclude(settled, "normal"), events };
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
    if (!Object.hasOwn(definitions, setup.mode) || !validSeats) throw new Error("invalid pool setup");

    const mode = definitions[setup.mode as ModeId];
    return { state: withCueBall(mode.init([first!, second!], ctx)), events: [] };
  },

  apply(state, seat, raw, ctx) {
    const intent = parseIntent(raw);
    if (!intent) return { ok: false, error: "bad_intent" };
    if (state.result) return { ok: false, error: "illegal_move" };
    if (!toMove(state, seat)) return { ok: false, error: "not_your_turn" };
    const mode = modeOf(state);

    if (intent.type === "shot") {
      const uncalled = mode.mustCallPocket(state) && intent.calledPocket === undefined;
      if (uncalled) return { ok: false, error: "illegal_move" };
      return { ok: true, ...shoot(state, intent, ctx) };
    }

    const { x, y } = intent;
    const others = state.balls.filter((ball) => ball.n !== 0);
    const allowed =
      state.ballInHand !== null &&
      (state.ballInHand === "anywhere" || mode.hand.allows(x, y)) &&
      inBounds(x, y) &&
      isFree(others, x, y);
    if (!allowed) return { ok: false, error: "illegal_move" };
    return { ok: true, state: { ...state, balls: [{ n: 0, x, y }, ...others] }, events: [] };
  },

  legalIntents(state, seat) {
    if (!toMove(state, seat)) return null;
    const mode = modeOf(state);
    return {
      shot: true,
      place: state.ballInHand !== null,
      targets: mode.targets(state),
      mustCallPocket: mode.mustCallPocket(state),
      ...(mode.punished && { punished: mode.punished(state) }),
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
      scores: state.seats.map((seat) => ({ seat, score: modeOf(state).score(state, seat) })),
      ...modeOf(state).view?.(state),
    };
  },

  // Nothing is hidden in pool.
  seatView: () => null,

  toAct: (state) => (state.result ? [] : [state.turn]),

  timeout(state, seat) {
    if (!toMove(state, seat)) return { state, events: [] };
    return { state: conclude(modeOf(state).timeout(state), "timeout"), events: [{ type: "foul", seat, code: "timeout" }] };
  },

  forfeit(state, seat) {
    if (state.result || !state.seats.includes(seat)) return { state, events: [] };
    return { state: { ...state, result: finished(state, "forfeit", otherSeat(state, seat)) }, events: [] };
  },

  result: (state) =>
    state.result && { reason: state.result.reason, seats: state.result.seats.map((entry) => ({ ...entry })) },
};
