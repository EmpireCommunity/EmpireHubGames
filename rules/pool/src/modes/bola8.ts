// Bola 8: rack, legal targets and the judgement of a shot. No physics here.
import type { RulesContext, Seat } from "@empirehub/shared-types";

import type { Simulation } from "../physics.ts";
import { BALL_RADIUS, FOOT_SPOT, isFree, TABLE_WIDTH } from "../table.ts";
import type { Ball, FoulCode, Group, PoolState } from "../types.ts";

export const EIGHT = 8;
const SOLIDS = [1, 2, 3, 4, 5, 6, 7];
const STRIPES = [9, 10, 11, 12, 13, 14, 15];
const numbersOf = (group: Group): number[] => (group === "solids" ? SOLIDS : STRIPES);
const groupOf = (n: number): Group => (n < EIGHT ? "solids" : "stripes");

function shuffle<T>(items: T[], ctx: RulesContext): T[] {
  for (let i = items.length - 1; i > 0; i--) {
    const j = ctx.randomInt(i + 1);
    [items[i], items[j]] = [items[j]!, items[i]!];
  }
  return items;
}

/** Triangle with the apex on the foot spot, the 8 in the middle and one ball of each group on the back corners. */
export function rack(ctx: RulesContext): Ball[] {
  const solids = shuffle([...SOLIDS], ctx);
  const stripes = shuffle([...STRIPES], ctx);
  const corners = shuffle([solids.pop()!, stripes.pop()!], ctx);
  const rest = shuffle([...solids, ...stripes], ctx);
  const spacing = 2 * BALL_RADIUS + 1;
  // Up to 0.3 units each way, so that two breaks are not alike and no two balls overlap.
  const jitter = () => (ctx.randomInt(7) - 3) / 10;

  const balls: Ball[] = [];
  let slot = 0;
  for (let row = 0; row < 5; row++) {
    for (let place = 0; place <= row; place++, slot++) {
      const n = slot === 4 ? EIGHT : slot === 10 ? corners[0]! : slot === 14 ? corners[1]! : rest.pop()!;
      balls.push({
        n,
        x: FOOT_SPOT.x + row * spacing * (Math.sqrt(3) / 2) + jitter(),
        y: FOOT_SPOT.y + (place - row / 2) * spacing + jitter(),
      });
    }
  }
  return balls;
}

/** Puts the 8 back on the foot spot, or as close as possible behind it on the long axis. */
export function spotEight(balls: readonly Ball[]): Ball[] {
  const free = (x: number) => isFree(balls, x, FOOT_SPOT.y);
  let x = FOOT_SPOT.x;
  while (x < TABLE_WIDTH - BALL_RADIUS && !free(x)) x++;
  if (!free(x)) for (x = FOOT_SPOT.x; !free(x); x--);
  return [...balls, { n: EIGHT, x, y: FOOT_SPOT.y }];
}

export const groupFor = (state: PoolState, seat: Seat): Group | null =>
  state.groups?.find((entry) => entry.seat === seat)?.group ?? null;

export const leftOf = (balls: readonly Ball[], group: Group): number[] =>
  balls.filter((ball) => numbersOf(group).includes(ball.n)).map((ball) => ball.n);

/** Balls the shooter may touch first. */
export function targets(state: PoolState): number[] {
  const objects = state.balls.filter((ball) => ball.n !== 0).map((ball) => ball.n);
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

export const mustCallPocket = (state: PoolState): boolean => !state.breaking && targets(state).includes(EIGHT);

export interface Judgement {
  foul: FoulCode | null;
  /** Set when the shot ends the match. */
  winner: Seat | null;
  /** The shooter stays at the table. */
  again: boolean;
  groups: PoolState["groups"];
  spotEight: boolean;
}

/** `state` is the table before the shot. */
export function judge(state: PoolState, shot: Simulation, calledPocket: number | undefined): Judgement {
  const shooter = state.turn;
  const opponent = state.seats[0] === shooter ? state.seats[1] : state.seats[0];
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
    const won = !foul && mustCallPocket(state) && eight.pocket === calledPocket;
    judgement.winner = won ? shooter : opponent;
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
