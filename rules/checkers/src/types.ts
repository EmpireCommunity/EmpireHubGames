import type { MatchResult, Seat } from "@empirehub/shared-types";

export type Mode = "brasileira" | "relampago" | "perde-ganha";
export type Color = "w" | "b";

/** 0 to 63: row * 8 + column, with a1 = 0, h1 = 7 and h8 = 63. White starts on the low rows. */
export type Square = number;

/** The whole move: the starting square followed by every landing square. */
export type Path = Square[];

export interface CheckersIntent {
  type: "move";
  path: Path;
}

export interface Move {
  seat: Seat;
  path: Path;
  captured: Square[];
  promoted: boolean;
}

/** The article that drew it: see the package README. */
export type DrawReason = "repetition" | "king_moves" | "material" | "endgame";

export type CheckersEvent = ({ type: "move" } & Move) | { type: "draw"; reason: DrawReason };

export interface CheckersState {
  mode: Mode;
  white: Seat;
  black: Seat;
  /** One character per square: "." empty, "w"/"b" man, "W"/"B" king. */
  board: string;
  turn: Color;
  lastMove: Move | null;
  /**
   * Positions (board and turn) since the last man move or capture, the current one included. No earlier position can
   * come back, so this is enough for repetition, and its length counts the king-only moves.
   */
  positions: string[];
  /** Plies since the last capture or crowning. */
  quietPlies: number;
  /** Consecutive plies with a lone king on the long diagonal against three pieces. */
  diagonalPlies: number;
  result: MatchResult | null;
}

export interface CheckersPublicView {
  mode: Mode;
  white: Seat;
  black: Seat;
  board: string;
  lastMove: Move | null;
}
