import type { MatchResult, Seat } from "@empirehub/shared-types";

/** Two pip values from 0 to 6. In the chain the order is the orientation on the table: [left, right]. */
export type Tile = [number, number];
export type End = "left" | "right";
export type Mode = "draw" | "block" | "duplas";
/** How a hand was won by going out, in Duplas: see the package README. */
export type Knock = "simples" | "carroca" | "la_e_lo" | "cruzada";

export type DominoIntent = { type: "play"; tile: Tile; end: End } | { type: "draw" } | { type: "pass" };

export interface Player {
  seat: Seat;
  hand: Tile[];
  /** Left for good; the hand stays set aside, face down. */
  out: boolean;
}

/** One hand of the match: deal, play, finish. A match may hold several. */
export interface Round {
  number: number;
  players: Player[]; // in seat order
  boneyard: Tile[];
  chain: Tile[];
  turn: Seat;
  /** Duplas: the hand may be opened with any tile. */
  free?: boolean;
  /** Duplas: the last seat of each team to have played a tile, by team. */
  last?: (Seat | null)[];
  /** Bloqueio: the seats that passed and have not played since. */
  passed?: Seat[];
}

export interface Score {
  seat: Seat;
  score: number; // rounds won; in Duplas, the points of the seat's team
}

export interface DominoState {
  mode: Mode;
  scores: Score[];
  round: Round;
  result: MatchResult | null;
}

export interface DominoPublicView {
  mode: Mode;
  round: number;
  chain: Tile[];
  /** Open values of the chain; null before the first tile. */
  ends: [number, number] | null;
  players: { seat: Seat; tiles: number; out: boolean }[];
  boneyard: number;
  /** Bloqueio only: who passed and has not played since. Everyone saw them pass, and it tells what they lack. */
  passed?: Seat[];
  scores: Score[];
  /** Duplas only. */
  teams?: { team: number; seats: Seat[]; score: number }[];
}

export interface DominoSeatView {
  hand: Tile[];
}

export type DominoEvent =
  | { type: "play"; seat: Seat; tile: Tile; end: End }
  | { type: "draw"; seat: Seat }
  | { type: "pass"; seat: Seat }
  | { type: "eliminated"; seat: Seat }
  | {
      type: "round_end";
      reason: "out" | "blocked";
      hands: { seat: Seat; tiles: Tile[]; pips: number }[];
      winners: Seat[];
      /** Duplas only: points to the winning team, and how it went out (absent when blocked). */
      points?: number;
      knock?: Knock;
    };
