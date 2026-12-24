import type { MatchResult, Seat } from "@empirehub/shared-types";

export type Mode = "ludo" | "ludo-rapido";
/** Clockwise. */
export type Colour = 0 | 1 | 2 | 3;
export type Phase = "roll" | "move" | "over";

export type LudoIntent = { type: "roll" } | { type: "move"; pawn: number };

export interface LudoLegal {
  roll: boolean;
  pawns: number[];
}

export interface Player {
  seat: Seat;
  colour: Colour;
  /** -1 in the yard; 0 to 50 on the track from the own start; 51 to 55 in the home column; 56 in the centre. */
  pawns: number[];
  out: boolean;
}

export interface LudoPublicView {
  mode: Mode;
  turn: Seat;
  phase: Phase;
  /** The number waiting to be moved. */
  die: number | null;
  /** Sixes in a row in this turn. */
  sixes: number;
  players: Player[];
}

/** Everything is public, so the state is the public view and the result. */
export interface LudoState extends LudoPublicView {
  result: MatchResult | null;
}

export type LudoEvent =
  | { type: "roll"; seat: Seat; value: number }
  | { type: "move"; seat: Seat; pawn: number; from: number; to: number; auto?: true }
  | { type: "capture"; seat: Seat; victim: Seat; pawn: number }
  | { type: "pass"; seat: Seat; reason: "no_move" | "three_sixes" }
  | { type: "eliminated"; seat: Seat };
