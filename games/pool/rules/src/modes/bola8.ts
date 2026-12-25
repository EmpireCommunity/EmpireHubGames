// Bola 8, WPA rules of play, chapter 4: rack, legal targets and the judgement of a shot.
import type { RulesContext, Seat } from "@empirehub/shared-types";

import type { Simulation } from "../physics.ts";
import { FOOT_SPOT, freeCueSpot, HEAD_STRING } from "../table.ts";
import type { Ball, Ended, FoulCode, Group, PoolState } from "../types.ts";
import { objectBalls, otherSeat, rackPlace, ROW_STEP, shuffle, spotOnFoot } from "./mode.ts";
import type { PoolMode } from "./mode.ts";

const EIGHT = 8;
const SOLIDS = [1, 2, 3, 4, 5, 6, 7];
const STRIPES = [9, 10, 11, 12, 13, 14, 15];
const numbersOf = (group: Group): number[] => (group === "solids" ? SOLIDS : STRIPES);
const groupOf = (n: number): Group => (n < EIGHT ? "solids" : "stripes");

/** Triangle with the apex on the foot spot, the 8 in the middle and one ball of each group on the back corners. */
function rack(ctx: RulesContext): Ball[] {
  const solids = shuffle([...SOLIDS], ctx);
  const stripes = shuffle([...STRIPES], ctx);
  const corners = shuffle([solids.pop()!, stripes.pop()!], ctx);
  const rest = shuffle([...solids, ...stripes], ctx);

  const balls: Ball[] = [];
  let slot = 0;
  for (let row = 0; row < 5; row++) {
    for (let place = 0; place <= row; place++, slot++) {
      const n = slot === 4 ? EIGHT : slot === 10 ? corners[0]! : slot === 14 ? corners[1]! : rest.pop()!;
      balls.push({ n, ...rackPlace(FOOT_SPOT.x + row * ROW_STEP, place, row + 1, ctx) });
    }
  }
  return balls;
}

const groupFor = (state: PoolState, seat: Seat): Group | null =>
  state.groups?.find((entry) => entry.seat === seat)?.group ?? null;

const leftOf = (balls: readonly Ball[], group: Group): number[] =>
  balls.filter((ball) => numbersOf(group).includes(ball.n)).map((ball) => ball.n);

/** Balls the shooter may touch first. */
function targets(state: PoolState): number[] {
  const objects = objectBalls(state.balls);
  if (state.breaking) return objects;
  const group = groupFor(state, state.turn);
  if (group) {
    const left = leftOf(state.balls, group);
    return left.length > 0 ? left : [EIGHT];
  }
  // Open table: anything but the 8, unless a group is already gone and can be claimed.
  const cleared = leftOf(state.balls, "solids").length === 0 || leftOf(state.balls, "stripes").length === 0;
  return cleared ? objects : objects.filter((n) => n !== EIGHT);
}

const mustCallPocket = (state: PoolState): boolean => !state.breaking && targets(state).includes(EIGHT);

interface Judgement {
  foul: FoulCode | null;
  /** Set when the shot ends the match. */
  winner: Seat | null;
  ended?: Ended;
  /** The shooter stays at the table. */
  again: boolean;
  groups: PoolState["groups"];
  spotEight: boolean;
}

/** `state` is the table before the shot. */
function judge(state: PoolState, shot: Simulation, calledPocket: number | undefined): Judgement {
  const shooter = state.turn;
  const opponent = otherSeat(state, shooter);
  const objects = shot.potted.filter((ball) => ball.n !== 0);
  const eight = objects.find((ball) => ball.n === EIGHT);

  let foul: FoulCode | null = null;
  if (shot.potted.some((ball) => ball.n === 0)) foul = "scratch";
  else if (shot.firstContact === null) foul = "no_contact";
  else if (state.breaking) {
    if (objects.length === 0 && shot.railed.length < 4) foul = "illegal_break";
  } else if (!targets(state).includes(shot.firstContact)) foul = "wrong_ball_first";
  else if (objects.length === 0 && !shot.railAfterContact) foul = "no_rail";

  const judgement: Judgement = { foul, winner: null, again: false, groups: state.groups, spotEight: false };

  if (state.breaking) {
    judgement.spotEight = eight !== undefined;
    judgement.again = !foul && objects.length > 0;
    return judgement;
  }
  if (eight) {
    // An 8 potted too early is told as that even when it was also a foul.
    if (!mustCallPocket(state)) judgement.ended = "eight_early";
    else if (foul) judgement.ended = "eight_with_foul";
    else judgement.ended = eight.pocket === calledPocket ? "cleared" : "eight_wrong_pocket";
    judgement.winner = judgement.ended === "cleared" ? shooter : opponent;
    return judgement;
  }
  if (foul) return judgement;

  const group = groupFor(state, shooter);
  if (group) judgement.again = objects.some((ball) => groupOf(ball.n) === group);
  else if (objects[0]) {
    // The first ball to drop decides the groups.
    const claimed = groupOf(objects[0].n);
    judgement.groups = [
      { seat: shooter, group: claimed },
      { seat: opponent, group: claimed === "solids" ? "stripes" : "solids" },
    ];
    judgement.again = true;
  }
  return judgement;
}

export const bola8: PoolMode = {
  hand: { allows: (x) => x < HEAD_STRING, spot: freeCueSpot },

  init: (seats, ctx) => ({
    mode: "bola-8",
    seats,
    // The lower seat breaks.
    turn: seats[0],
    balls: rack(ctx),
    breaking: true,
    ballInHand: "kitchen",
    groups: null,
    result: null,
  }),

  targets,
  mustCallPocket,

  settle(state, shot, calledPocket) {
    const { foul, winner, ended, again, groups, spotEight } = judge(state, shot, calledPocket);
    const next: PoolState = {
      ...state,
      balls: spotEight ? spotOnFoot(EIGHT, shot.balls) : shot.balls,
      groups,
      breaking: false,
      ballInHand: null,
      ...(ended && { ended }),
    };
    if (winner === null) {
      if (foul) next.ballInHand = state.breaking ? "kitchen" : "anywhere";
      if (foul || !again) next.turn = otherSeat(state, state.turn);
    }
    return { state: next, foul, winner };
  },

  timeout: (state) => ({
    state: { ...state, turn: otherSeat(state, state.turn), ballInHand: state.breaking ? "kitchen" : "anywhere" },
    foul: "timeout",
    winner: null,
  }),

  score(state, seat) {
    const group = groupFor(state, seat);
    return group ? 7 - leftOf(state.balls, group).length : 0;
  },
};
