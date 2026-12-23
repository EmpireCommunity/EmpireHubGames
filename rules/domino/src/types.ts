import type { MatchResult, Seat } from "@empirehub/shared-types";

/** Two pip values from 0 to 6. In the chain the order is the orientation on the table: [left, right]. */
export type Tile = [number, number];
export type End = "left" | "right";
export type Mode = "draw" | "block";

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
}

export interface Score {
  seat: Seat;
  score: number; // rounds won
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
  scores: Score[];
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
    };
