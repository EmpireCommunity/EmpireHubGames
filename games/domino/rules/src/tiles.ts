import type { RulesContext } from "@empirehub/shared-types";

import type { Tile } from "./types.ts";

export const MAX_PIP = 6;

/** The 28 tiles of a double-six set, shuffled. */
export function shuffledSet(ctx: RulesContext): Tile[] {
  const tiles: Tile[] = [];
  for (let a = 0; a <= MAX_PIP; a++) {
    for (let b = a; b <= MAX_PIP; b++) tiles.push([a, b]);
  }
  for (let i = tiles.length - 1; i > 0; i--) {
    const j = ctx.randomInt(i + 1);
    [tiles[i], tiles[j]] = [tiles[j]!, tiles[i]!];
  }
  return tiles;
}

export const sameTile = (x: Tile, y: Tile): boolean => (x[0] === y[0] && x[1] === y[1]) || (x[0] === y[1] && x[1] === y[0]);

export const pips = (hand: readonly Tile[]): number => hand.reduce((sum, [a, b]) => sum + a + b, 0);

/** Opening order: any double beats any other tile; then the pip sum, then the higher face. */
export function openingRank([a, b]: Tile): number {
  if (a === b) return 1000 + a;
  return (a + b) * 10 + Math.max(a, b);
}
