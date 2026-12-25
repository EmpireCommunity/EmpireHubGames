import type { Colour } from "./types.ts";

export const YARD = -1;
export const LAST_ON_TRACK = 50;
export const CENTRE = 56;
/** The four start cells and the four eight cells after them. */
export const SAFE_CELLS: readonly number[] = [0, 8, 13, 21, 26, 34, 39, 47];

/** The cell of the 52-cell track, or null for a pawn that is not on it. */
export const cellOf = (colour: Colour, pos: number): number | null =>
  pos >= 0 && pos <= LAST_ON_TRACK ? (13 * colour + pos) % 52 : null;

/** Where a pawn would go with this number, or null when it cannot move. */
export function destination(pos: number, die: number): number | null {
  if (pos === YARD) return die === 6 ? 0 : null;
  return pos + die <= CENTRE ? pos + die : null;
}
