import type { MatchResult, Seat } from "@empirehub/shared-types";

/** Rank then suit, as in truco. */
export type Card = string;
export type Phase = "bid" | "play" | "over";

export interface Settings {
  /** `together`: everyone at once, in secret. `spoken`: in turn, and the last may not close the sum. */
  bidding: "together" | "spoken";
  handSize: number;
  /** Errors that put a seat out. */
  errorLimit: number;
  errorsPerTrickMissed: number;
  /** The bid of who lets the time run out; one more where it is not allowed. */
  timeoutBid: number;
  minSeats: number;
  maxSeats: number;
  turnMs: number;
}

export type CapoteIntent = { type: "bid"; tricks: number } | { type: "play"; card: Card };

export interface CapoteLegal {
  bids: number[];
  play: Card[];
}

export interface Played {
  seat: Seat;
  card: Card;
}

export interface Player {
  seat: Seat;
  cards: Card[];
  bid: number | null;
  taken: number;
  errors: number;
  /** Out of the match: too many errors, or gone. */
  out: boolean;
}

export interface CapoteState {
  /** Ascending; play goes round in this order. */
  players: Player[];
  hand: number;
  vira: Card;
  opener: Seat;
  leader: Seat;
  turn: Seat;
  phase: Phase;
  trick: Played[];
  result: MatchResult | null;
}

export interface CapotePublicView {
  mode: "capote";
  hand: number;
  vira: Card;
  manilha: string;
  bidding: Settings["bidding"];
  phase: Phase;
  opener: Seat;
  leader: Seat;
  /** null while everyone bids at once, and at the end. */
  turn: Seat | null;
  limit: number;
  trick: Played[];
  players: {
    seat: Seat;
    cards: number;
    bidIn: boolean;
    /** null until it may be seen. */
    bid: number | null;
    taken: number;
    errors: number;
    out: boolean;
  }[];
}

export interface CapoteSeatView {
  hand: Card[];
  bid: number | null;
}

export type CapoteEvent =
  | { type: "deal"; hand: number; vira: Card; first: Seat }
  | { type: "bid"; seat: Seat; tricks?: number }
  | { type: "bids"; bids: { seat: Seat; tricks: number }[] }
  | { type: "play"; seat: Seat; card: Card }
  | { type: "trick"; winner: Seat | null }
  | { type: "hand_end"; players: { seat: Seat; bid: number; taken: number; errors: number }[] }
  | { type: "out"; seat: Seat };
