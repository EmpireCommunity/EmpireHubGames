// Bola 8: rack and legal targets as in the WPA rules of play, chapter 4; fouls as in the Brazilian bar rule, where the
// price of a foul is a ball of the opponent leaving the table. The README has the rule and the choices made in it.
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

  // On the break and on an open table nobody has a ball yet: only missing everything or potting the cue is a foul.
  const theirs = groupFor(state, opponent);
  let foul: FoulCode | null = null;
  if (shot.potted.some((ball) => ball.n === 0)) foul = "scratch";
  else if (shot.firstContact === null) foul = "no_contact";
  else if (theirs && !targets(state).includes(shot.firstContact)) foul = "wrong_ball_first";
  else if (theirs && objects.some((ball) => ball.n !== EIGHT && groupOf(ball.n) === theirs)) foul = "wrong_ball_potted";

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

/** The price of a foul: the lowest ball of the opponent of who is at the table, if there is one besides the 8. */
function penalty(state: PoolState, balls: readonly Ball[]): (Ball & { seat: Seat }) | undefined {
  const opponent = otherSeat(state, state.turn);
  const group = groupFor(state, opponent);
  const lowest = group ? Math.min(...leftOf(balls, group)) : Infinity;
  const ball = balls.find((entry) => entry.n === lowest);
  return ball && { ...ball, seat: opponent };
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
    let removed: ReturnType<typeof penalty>;
    if (winner === null) {
      if (foul) {
        removed = penalty(state, next.balls);
        // With a ball taken off, the cue ball stays where it stopped, or goes to the kitchen when it was potted. With
        // nothing to take, the opponent gets it in hand instead.
        if (!removed) next.ballInHand = "anywhere";
        else if (foul === "scratch") next.ballInHand = "kitchen";
        next.balls = next.balls.filter((ball) => ball.n !== removed?.n);
      }
      if (foul || !again) next.turn = otherSeat(state, state.turn);
    }
    return { state: next, foul, winner, ...(removed && { removed }) };
  },

  timeout(state) {
    const removed = penalty(state, state.balls);
    return {
      state: {
        ...state,
        turn: otherSeat(state, state.turn),
        balls: state.balls.filter((ball) => ball.n !== removed?.n),
        // The break still to be played is taken from the kitchen.
        ballInHand: state.breaking ? "kitchen" : removed ? null : "anywhere",
      },
      foul: "timeout",
      ...(removed && { removed }),
      winner: null,
    };
  },

  score(state, seat) {
    const group = groupFor(state, seat);
    return group ? 7 - leftOf(state.balls, group).length : 0;
  },
};
