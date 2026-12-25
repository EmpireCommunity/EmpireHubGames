// Regra brasileira, CBBS consolidation of 2012. A ball's number is its value.
import type { RulesContext, Seat } from "@empirehub/shared-types";

import type { Simulation } from "../physics.ts";
import { BALL_RADIUS, isFree } from "../table.ts";
import type { Ball, FoulCode, PoolState, SeatScore, Stage } from "../types.ts";
import { ballOnView, inOrder, objectBalls, otherSeat } from "./mode.ts";
import type { PoolMode, Settled } from "./mode.ts";

export const D = { x: 400, y: 500, radius: 170 };
/** Red, yellow, green, brown, blue, pink and black. */
export const SPOTS: Readonly<Record<number, { x: number; y: number }>> = {
  1: { x: 1500, y: 250 },
  2: { x: D.x, y: D.y + D.radius },
  3: { x: D.x, y: D.y - D.radius },
  4: { x: D.x, y: D.y },
  5: { x: 1000, y: 500 },
  6: { x: 1500, y: 500 },
  7: { x: 1820, y: 500 },
};
const NEUTRAL = { x: D.x - D.radius, y: D.y };
/** Off the long axis: from here the red on its spot can be hit straight, past the brown and the yellow. */
const CUE = { x: 330, y: 425 };
/** The break is taken again without penalty; after this many in a row the other player takes it, so it cannot stall. */
const MAX_RETAKES = 3;
const FOUL_POINTS = 7;
/** A lead larger than this ends the match once that ball is on: the other side can no longer catch up. */
const DECIDED: Readonly<Record<number, number>> = { 5: 46, 6: 27, 7: 7 };

const inD = (x: number, y: number): boolean => x <= D.x && (x - D.x) ** 2 + (y - D.y) ** 2 <= D.radius ** 2;

function cueSpot(others: readonly Ball[]): { x: number; y: number } {
  if (isFree(others, CUE.x, CUE.y)) return { ...CUE };
  for (let dy = 0; dy <= D.radius; dy += 10) {
    for (let x = D.x - 70; x >= D.x - D.radius; x -= 10) {
      for (const y of [D.y + dy, D.y - dy]) if (inD(x, y) && isFree(others, x, y)) return { x, y };
    }
  }
  // Seven balls cannot cover the whole half circle.
  throw new Error("no free spot for the cue ball");
}

/** Returns balls to their spots, the most valuable first (article 6). */
function respot(balls: readonly Ball[], numbers: readonly number[]): Ball[] {
  const table = [...balls];
  for (const n of [...numbers].sort((a, b) => b - a)) {
    const marks = [SPOTS[n]!, ...[1, 2, 3, 4, 5, 6, 7].filter((other) => other > n).map((other) => SPOTS[other]!)];
    let at = [...marks, NEUTRAL].find((mark) => isFree(table, mark.x, mark.y));
    // Every mark taken: the first free place along the long axis from the neutral point.
    for (let x = NEUTRAL.x; !at; x += 2 * BALL_RADIUS) if (isFree(table, x, NEUTRAL.y)) at = { x, y: NEUTRAL.y };
    table.push({ n, x: at.x, y: at.y });
  }
  return table;
}

/** Only asked while an object ball is on the table. */
const ballOn = (state: PoolState): number => inOrder(state.balls)[0]!;
const stageOf = (state: PoolState): Stage => state.stage ?? "start";

function targets(state: PoolState): number[] {
  const balls = inOrder(state.balls);
  return state.breaking || stageOf(state) === "ball_on" ? balls.slice(0, 1) : balls;
}

function punished(state: PoolState): number[] {
  const stage = stageOf(state);
  if (state.breaking || (stage !== "start" && stage !== "second_colour")) return [];
  return inOrder(state.balls).slice(1);
}

const pointsOf = (state: PoolState, seat: Seat): number =>
  state.points!.find((entry) => entry.seat === seat)!.score;

const credit = (points: readonly SeatScore[], seat: Seat, value: number): SeatScore[] =>
  points.map((entry) => ({ seat: entry.seat, score: entry.seat === seat ? entry.score + value : entry.score }));

function foulOf(state: PoolState, shot: Simulation): FoulCode | null {
  if (shot.potted.some((ball) => ball.n === 0)) return "scratch";
  const first = shot.firstContact;
  if (first === null) return "no_contact";
  if (!targets(state).includes(first)) return "wrong_ball_first";
  // The ball touched first is the one played: no other may drop.
  if (shot.potted.some((ball) => ball.n !== first)) return "wrong_ball_potted";
  return punished(state).includes(first) && shot.potted.length === 0 ? "colour_missed" : null;
}

/** Ends the match when it is decided; a tie after the last ball goes to the black alone (article 9). */
function close(state: PoolState, ctx: RulesContext): PoolState | Seat | null {
  const [first, second] = state.points!;
  const lead = first!.score - second!.score;
  const leader = lead > 0 ? first!.seat : second!.seat;
  // In the decider any point decides, by a pot or by a foul; a miss leaves the score level.
  if (state.decider) return lead === 0 ? null : leader;
  if (objectBalls(state.balls).length > 0) {
    const limit = DECIDED[ballOn(state)];
    return limit !== undefined && Math.abs(lead) > limit ? leader : null;
  }
  if (lead !== 0) return leader;
  // Drawn by lot who plays the black.
  return {
    ...state,
    // The cue ball is in hand, so wherever it lies does not count.
    balls: respot(state.balls.filter((ball) => ball.n !== 0), [7]),
    turn: state.seats[ctx.randomInt(2)]!,
    breaking: false,
    decider: true,
    stage: "start",
    ballInHand: "d",
    retakes: 0,
  };
}

function settle(state: PoolState, shot: Simulation, _calledPocket: number | undefined, ctx: RulesContext): Settled {
  const shooter = state.turn;
  const opponent = otherSeat(state, shooter);
  const potted = shot.potted.filter((ball) => ball.n !== 0).map((ball) => ball.n);
  const foul = foulOf(state, shot);

  if (state.breaking) {
    // A break with a foul or a pot is taken again, with no penalty (article 2).
    if (foul || potted.length > 0) {
      const retakes = (state.retakes ?? 0) + 1;
      const passed = retakes >= MAX_RETAKES;
      const again: PoolState = { ...state, ballInHand: "d", retakes: passed ? 0 : retakes, turn: passed ? opponent : shooter };
      return { state: again, foul: "rebreak", winner: null };
    }
    const next: PoolState = { ...state, balls: shot.balls, breaking: false, ballInHand: null, turn: opponent, retakes: 0 };
    return { state: next, foul: null, winner: null };
  }

  const next: PoolState = { ...state, balls: shot.balls, stage: "start", ballInHand: null };
  if (foul) {
    next.balls = respot(shot.balls, potted);
    next.points = credit(state.points!, opponent, FOUL_POINTS);
    next.turn = opponent;
    // Only a potted cue ball comes back into the hand.
    if (foul === "scratch") next.ballInHand = "d";
  } else if (potted.length === 0) {
    next.turn = opponent;
  } else {
    const n = potted[0]!;
    const stage = stageOf(state);
    next.points = credit(state.points!, shooter, n);
    // Right after the ball on, the next one up counts as a colour and comes back (article 1.10).
    if (n === ballOn(state) && stage !== "free_colour") next.stage = "free_colour";
    else {
      next.balls = respot(shot.balls, [n]);
      next.stage = stage === "free_colour" ? "second_colour" : "ball_on";
    }
  }

  const closed = close(next, ctx);
  if (closed === null) return { state: next, foul, winner: null };
  if (typeof closed === "object") return { state: closed, foul, winner: null };
  const ended = state.decider || objectBalls(next.balls).length === 0 ? "cleared" : "points";
  return { state: { ...next, ended }, foul, winner: closed };
}

export const brasileira: PoolMode = {
  hand: { allows: inD, spot: cueSpot },

  init(seats) {
    const balls = respot([], [1, 2, 3, 4, 5, 6, 7]);
    return {
      mode: "regra-brasileira",
      seats,
      turn: seats[0],
      balls: [{ n: 0, ...cueSpot(balls) }, ...balls],
      breaking: true,
      ballInHand: "d",
      groups: null,
      result: null,
      points: seats.map((seat) => ({ seat, score: 0 })),
      stage: "start",
    };
  },

  targets,
  punished,
  mustCallPocket: () => false,
  settle,

  timeout: (state) => ({
    state: { ...state, turn: otherSeat(state, state.turn), stage: "start", ballInHand: "d", retakes: 0 },
    foul: "timeout",
    winner: null,
  }),

  score: pointsOf,
  view: (state) => ballOnView(state.balls),
};
