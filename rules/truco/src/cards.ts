import type { RulesContext } from "@empirehub/shared-types";

import type { Card, Side } from "./types.ts";

/** Weakest first. No 8, 9, 10 or joker. */
export const RANKS = "4567QJKA23";
/** Weakest first among manilhas; other suits do not break ties. */
export const SUITS = "dshc";
export const DECK_SIZE = RANKS.length * SUITS.length;

export function shuffledDeck(ctx: RulesContext): Card[] {
  const deck = [...RANKS].flatMap((rank) => [...SUITS].map((suit) => rank + suit));
  for (let i = deck.length - 1; i > 0; i--) {
    const j = ctx.randomInt(i + 1);
    [deck[i], deck[j]] = [deck[j]!, deck[i]!];
  }
  return deck;
}

/** The rank after the card turned up; after 3 comes 4. */
export const manilhaOf = (vira: Card): string => RANKS[(RANKS.indexOf(vira[0]!) + 1) % RANKS.length]!;

/** A covered card, null, beats nothing. */
export function strength(card: Card | null, manilha: string): number {
  if (card === null) return -1;
  return card[0] === manilha ? RANKS.length + SUITS.indexOf(card[1]!) : RANKS.indexOf(card[0]!);
}

/**
 * Who won the hand after these tricks: a side, null when all three tied, or undefined while it goes on. A tied trick
 * hands the decision to the first trick that is not tied, or keeps it where the first trick put it.
 */
export function handWinner(tricks: readonly (Side | null)[]): Side | null | undefined {
  const [a, b, c] = tricks;
  if (a === undefined || b === undefined) return undefined;
  if (a === b && a !== null) return a;
  if (a === null && b !== null) return b;
  if (a !== null && b === null) return a;
  if (c === undefined) return undefined;
  // Either both tied, and the third decides, or one trick each, and the third decides or else the first.
  return c ?? a;
}
