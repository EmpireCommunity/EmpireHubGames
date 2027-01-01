import type { EndedHand, MatchResult, Seat } from "@empirehub/shared-types";

export type Mode = "paulista" | "paulista-duplas";
/** Rank then suit, as "7d" or "Ac": d ouros, s espadas, h copas, c paus. */
export type Card = string;
/** `seat % 2`, in 1 x 1 too. */
export type Side = 0 | 1;
export type Value = 1 | 3 | 6 | 9 | 12;
export type Raised = 3 | 6 | 9 | 12;
export type Phase = "play" | "raise" | "eleven" | "over";
export type Index = 0 | 1 | 2;

export type TrucoIntent =
  | { type: "play"; index: Index; covered?: true }
  | { type: "raise" }
  | { type: "accept" }
  | { type: "run" }
  | { type: "decide"; play: boolean };

export interface TrucoLegal {
  /** Indexes of `TrucoSeatView.hand`. */
  play: number[];
  cover: boolean;
  raise: Raised | null;
  answer: boolean;
  decide: boolean;
}

/** `card` null: face down. Which card it was is only told with the hand once it has ended (`endedHand`). */
export interface Played {
  seat: Seat;
  card: Card | null;
}

export interface TrucoState {
  mode: Mode;
  /** Ascending; play goes round in this order. */
  seats: Seat[];
  opener: Seat;
  hand: number;
  vira: Card;
  hands: { seat: Seat; cards: Card[] }[];
  /** The hand under way as it was dealt, with the cards played face down marked. */
  dealt: EndedHand["seats"];
  /** The last hand that ended by play. */
  ended: EndedHand | null;
  leader: Seat;
  turn: Seat;
  value: Value;
  raise: { by: Seat; to: Raised } | null;
  raisedBy: Side | null;
  phase: Phase;
  trick: Played[];
  tricks: (Side | null)[];
  points: [number, number];
  result: MatchResult | null;
}

export interface TrucoPublicView {
  mode: Mode;
  hand: number;
  vira: Card;
  manilha: string;
  leader: Seat;
  turn: Seat | null;
  value: Value;
  raise: { by: Seat; to: Raised } | null;
  raisedBy: Side | null;
  phase: Phase;
  iron: boolean;
  players: { seat: Seat; cards: number }[];
  trick: Played[];
  tricks: (Side | null)[];
  sides: { side: Side; seats: Seat[]; points: number }[];
}

export interface TrucoSeatView {
  /** null in the iron hand, when nobody sees their own cards. */
  hand: (Card | null)[];
  /** Only for the side deciding at eleven, in duplas. */
  partner?: Card[];
}

export type TrucoEvent =
  | { type: "deal"; hand: number; vira: Card; first: Seat }
  | { type: "play"; seat: Seat; card: Card | null }
  | { type: "trick"; winner: Side | null; seat: Seat | null }
  | { type: "raise"; seat: Seat; to: Raised }
  | { type: "accept"; seat: Seat; value: Value }
  | { type: "run"; seat: Seat }
  | { type: "eleven"; side: Side; play: boolean }
  | { type: "hand_end"; winner: Side | null; points: number };
