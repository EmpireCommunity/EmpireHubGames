// The shapes of docs/specs/002-playable-activity/games.md, section 3, on the EmpireHub.
import type { MatchResult, Seat } from "@empirehub/shared-types";

export type Mode = "xadrez" | "xadrez-relampago";
export type End = "mate" | "stalemate" | "material" | "repetition" | "fifty";

/** Pieces are FEN letters: PNBRQK white, pnbrqk black. Squares are "a1" to "h8". */
export interface Captured {
  white: string; // pieces white has lost, in order
  black: string;
}

export interface LastMove {
  from: string;
  to: string;
}

export interface ChessState {
  mode: Mode;
  white: Seat;
  black: Seat;
  fen: string;
  /** Positions since the last capture or pawn move, the current one last: for the third repetition. */
  positions: string[];
  history: string[];
  moves: number;
  captured: Captured;
  last: LastMove | null;
  end: End | null;
  result: MatchResult | null;
}

export interface ChessPublicView {
  mode: Mode;
  board: string; // 64 characters, a8 to h1 by rows, "." empty
  white: Seat;
  black: Seat;
  turn: Seat;
  check: string | null;
  last: LastMove | null;
  captured: Captured;
  history: string[];
  moves: number;
  end: End | null;
}

export interface ChessIntent {
  type: "move";
  move: string; // UCI: "e2e4", "e1g1", "e7e8q"
}

export interface ChessEvent {
  type: "move";
  seat: Seat;
  from: string;
  to: string;
  piece: string;
  san: string;
  capture?: { square: string; piece: string };
  castle?: { from: string; to: string };
  promotion?: string;
  check?: true;
}
