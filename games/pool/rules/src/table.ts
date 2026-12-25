// Table geometry, shared by every mode. The Godot table copies these numbers; see the README.
import type { Ball } from "./types.ts";

export const TABLE_WIDTH = 2000;
export const TABLE_HEIGHT = 1000;
export const BALL_RADIUS = 38;
export const HEAD_STRING = 500;
export const FOOT_SPOT = { x: 1500, y: 500 };
export const CORNER_MOUTH = 165;
export const SIDE_MOUTH = 175;

/** Distance from a corner to each jaw of its pocket, along the rail. */
export const CORNER_JAW = CORNER_MOUTH / Math.SQRT2;
const SIDE_LEFT = (TABLE_WIDTH - SIDE_MOUTH) / 2;
const SIDE_RIGHT = (TABLE_WIDTH + SIDE_MOUTH) / 2;

/** A straight piece of cushion: `axis` is the coordinate it fixes and `normal` points into the table along it. */
export interface Cushion {
  axis: "x" | "y";
  at: number;
  normal: 1 | -1;
  from: number;
  to: number;
}

const rail = (at: number, normal: 1 | -1, from: number, to: number): Cushion => ({ axis: "y", at, normal, from, to });
const end = (at: number, normal: 1 | -1): Cushion => ({
  axis: "x",
  at,
  normal,
  from: CORNER_JAW,
  to: TABLE_HEIGHT - CORNER_JAW,
});

export const CUSHIONS: readonly Cushion[] = [
  rail(0, 1, CORNER_JAW, SIDE_LEFT),
  rail(0, 1, SIDE_RIGHT, TABLE_WIDTH - CORNER_JAW),
  rail(TABLE_HEIGHT, -1, CORNER_JAW, SIDE_LEFT),
  rail(TABLE_HEIGHT, -1, SIDE_RIGHT, TABLE_WIDTH - CORNER_JAW),
  end(0, 1),
  end(TABLE_WIDTH, -1),
];

/** The tips of the cushions, which a ball can also hit. */
export const JAWS: readonly { x: number; y: number }[] = CUSHIONS.flatMap(({ axis, at, from, to }) =>
  [from, to].map((along) => (axis === "y" ? { x: along, y: at } : { x: at, y: along })),
);

/**
 * Pocket the ball centre has fallen into, or -1. Numbered 0 to 5: top left, top middle, top right, bottom left, bottom
 * middle, bottom right.
 */
export function pocketAt(x: number, y: number): number {
  const right = TABLE_WIDTH - x;
  const bottom = TABLE_HEIGHT - y;
  if (x + y < CORNER_JAW) return 0;
  if (right + y < CORNER_JAW) return 2;
  if (x + bottom < CORNER_JAW) return 3;
  if (right + bottom < CORNER_JAW) return 5;
  // Past a long rail: only the middle pockets leave room for that.
  if (y < 0) return 1;
  return bottom < 0 ? 4 : -1;
}

export const inBounds = (x: number, y: number): boolean =>
  x >= BALL_RADIUS && x <= TABLE_WIDTH - BALL_RADIUS && y >= BALL_RADIUS && y <= TABLE_HEIGHT - BALL_RADIUS;

export const isFree = (balls: readonly Ball[], x: number, y: number): boolean =>
  balls.every((ball) => (ball.x - x) ** 2 + (ball.y - y) ** 2 >= (2 * BALL_RADIUS) ** 2);

/** A free spot behind the head string, the nearest to the usual one in a fixed scan. */
export function freeCueSpot(others: readonly Ball[]): { x: number; y: number } {
  for (let column = 0; column < 10; column++) {
    for (let row = 0; row < 11; row++) {
      const x = 450 - column * 40;
      const y = 500 + (row % 2 === 0 ? 1 : -1) * Math.ceil(row / 2) * 80;
      if (inBounds(x, y) && isFree(others, x, y)) return { x, y };
    }
  }
  // Fifteen balls cannot cover every spot of the scan.
  throw new Error("no free spot for the cue ball");
}
