// What a mode provides, and the pieces the modes share. No physics here.
import type { RulesContext, Seat } from "@empirehub/shared-types";

import type { Simulation } from "../physics.ts";
import { BALL_RADIUS, FOOT_SPOT, isFree, TABLE_WIDTH } from "../table.ts";
import type { Ball, FoulCode, PoolPublicView, PoolState } from "../types.ts";

export interface Settled {
  state: PoolState;
  foul: FoulCode | null;
  /** The ball the foul took off the table, and whose it was (Bola 8). */
  removed?: Ball & { seat: Seat };
  /** Set when the match ends. */
  winner: Seat | null;
}

export interface PoolMode {
  /** Where a ball in hand goes when it is not "anywhere". */
  hand: { allows(x: number, y: number): boolean; spot(others: readonly Ball[]): { x: number; y: number } };
  init(seats: [Seat, Seat], ctx: RulesContext): PoolState;
  /** Balls the cue ball may touch first. */
  targets(state: PoolState): number[];
  mustCallPocket(state: PoolState): boolean;
  punished?(state: PoolState): number[];
  /** `state` is the table before the shot. The cue ball may be missing from the result. */
  settle(state: PoolState, shot: Simulation, calledPocket: number | undefined, ctx: RulesContext): Settled;
  timeout(state: PoolState): Settled;
  score(state: PoolState, seat: Seat): number;
  view?(state: PoolState): Partial<PoolPublicView>;
}

export const otherSeat = (state: PoolState, seat: Seat): Seat =>
  state.seats[0] === seat ? state.seats[1] : state.seats[0];

export const objectBalls = (balls: readonly Ball[]): number[] =>
  balls.filter((ball) => ball.n !== 0).map((ball) => ball.n);

export const inOrder = (balls: readonly Ball[]): number[] => objectBalls(balls).sort((a, b) => a - b);

/** No `ballOn` once the last ball is down: the view travels as JSON, which has no number for "none". */
export function ballOnView(balls: readonly Ball[]): { ballOn?: number } {
  const [on] = inOrder(balls);
  return on === undefined ? {} : { ballOn: on };
}

export function shuffle<T>(items: T[], ctx: RulesContext): T[] {
  for (let i = items.length - 1; i > 0; i--) {
    const j = ctx.randomInt(i + 1);
    [items[i], items[j]] = [items[j]!, items[i]!];
  }
  return items;
}

const SPACING = 2 * BALL_RADIUS + 1;
export const ROW_STEP = SPACING * (Math.sqrt(3) / 2);

/** Centre of the given place of a rack row whose middle is on the long axis at `x`. */
export function rackPlace(x: number, place: number, inRow: number, ctx: RulesContext): { x: number; y: number } {
  // Up to 0.3 units each way, so that two breaks are not alike and no two balls overlap.
  const jitter = () => (ctx.randomInt(7) - 3) / 10;
  return { x: x + jitter(), y: FOOT_SPOT.y + (place - (inRow - 1) / 2) * SPACING + jitter() };
}

/** Puts a ball on the foot spot, or as close as possible behind it on the long axis (WPA 1.5). */
export function spotOnFoot(n: number, balls: readonly Ball[]): Ball[] {
  const free = (x: number) => isFree(balls, x, FOOT_SPOT.y);
  let x = FOOT_SPOT.x;
  while (x < TABLE_WIDTH - BALL_RADIUS && !free(x)) x++;
  if (!free(x)) for (x = FOOT_SPOT.x; !free(x); x--);
  return [...balls, { n, x, y: FOOT_SPOT.y }];
}
