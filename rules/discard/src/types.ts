// The shapes of docs/specs/002-playable-activity/games.md, section 5, on the EmpireHub.
import type { MatchResult, Seat } from "@empirehub/shared-types";

export type Mode = "descarte";
export type Colour = 0 | 1 | 2 | 3;
/** "<colour>-<value>", as "2-7" or "0-skip", or "wild", "wild4". Equal cards are the same card. */
export type Card = string;
export type Direction = 1 | -1;

export interface Player {
  seat: Seat;
  hand: Card[];
  out: boolean;
  /** Cards held on leaving, the score of who left. */
  left?: number;
}

export interface DiscardState {
  mode: Mode;
  players: Player[]; // in seat order
  pile: Card[]; // to draw from, the next one last
  discards: Card[]; // the top one last
  colour: Colour;
  turn: Seat;
  direction: Direction;
  drawn: Card | null; // drawn by the seat in turn, which may still play it
  /** Passes in a row with nothing left to draw; absent when none. */
  dryPasses?: number;
  result: MatchResult | null;
}

export interface DiscardPublicView {
  mode: Mode;
  turn: Seat;
  direction: Direction;
  top: Card;
  colour: Colour;
  pile: number;
  drawn: boolean;
  players: { seat: Seat; cards: number; out: boolean }[];
}

export interface DiscardSeatView {
  hand: Card[];
  drawn: Card | null;
}

export type DiscardIntent = { type: "play"; card: Card; colour?: Colour } | { type: "draw" } | { type: "pass" };

export interface DiscardLegal {
  play: Card[];
  draw: boolean;
  pass: boolean;
}

export type DiscardEvent =
  | { type: "deal"; top: Card; first: Seat }
  | { type: "play"; seat: Seat; card: Card; colour: Colour }
  | { type: "draw"; seat: Seat; count: number; forced?: true } // never which cards
  | { type: "skip"; seat: Seat }
  | { type: "reverse"; direction: Direction }
  | { type: "pass"; seat: Seat }
  | { type: "shuffle"; pile: number }
  | { type: "last_card"; seat: Seat }
  | { type: "eliminated"; seat: Seat }
  | { type: "end"; winner?: Seat; hands: { seat: Seat; cards: Card[] }[] };
