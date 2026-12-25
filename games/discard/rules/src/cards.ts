import type { RulesContext } from "@empirehub/shared-types";

import type { Card, Colour } from "./types.ts";

export const COLOURS: readonly Colour[] = [0, 1, 2, 3];
const ACTIONS = ["skip", "reverse", "draw2"] as const;

/** 108 cards: per colour one 0, two of each 1 to 9 and of each action; four of each wild. */
export const DECK: readonly Card[] = [
  ...COLOURS.flatMap((colour) => {
    const twice = ["1", "2", "3", "4", "5", "6", "7", "8", "9", ...ACTIONS].map((value) => `${colour}-${value}`);
    return [`${colour}-0`, ...twice, ...twice];
  }),
  ...["wild", "wild4"].flatMap((card) => [card, card, card, card]),
];

export const isCard = (value: unknown): value is Card => typeof value === "string" && DECK.includes(value);
export const isWild = (card: Card): boolean => card.startsWith("wild");
export const colourOf = (card: Card): Colour | null => (isWild(card) ? null : (Number(card[0]) as Colour));
export const valueOf = (card: Card): string => (isWild(card) ? card : card.slice(2));
export const isNumber = (card: Card): boolean => /^\d$/.test(valueOf(card));

/** What a card left in hand weighs when the match is blocked. */
export const pointsOf = (card: Card): number => (isWild(card) ? 50 : isNumber(card) ? Number(valueOf(card)) : 20);

export function shuffled(cards: readonly Card[], ctx: RulesContext): Card[] {
  const deck = [...cards];
  for (let index = deck.length - 1; index > 0; index--) {
    const other = ctx.randomInt(index + 1);
    [deck[index], deck[other]] = [deck[other]!, deck[index]!];
  }
  return deck;
}
