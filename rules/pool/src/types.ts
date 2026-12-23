import type { MatchResult, Seat } from "@empirehub/shared-types";

/** Ball centre in table units; x to the right, y down the screen. Number 0 is the cue ball. */
export interface Ball {
  n: number;
  x: number;
  y: number;
}

export interface Shot {
  /** Radians from +x towards +y, within one turn either way. */
  angle: number;
  /** Above 0 up to 1. */
  power: number;
  /** Point of the cue ball that is struck, inside the unit circle: x is side spin, y is follow (+) or draw (-). */
  spin: { x: number; y: number };
}

export type PoolIntent =
  | ({ type: "shot"; calledPocket?: number } & Shot)
  | { type: "place"; x: number; y: number };

export interface Track {
  n: number;
  /** [milliseconds, x, y]; the client interpolates between keys. */
  keys: [number, number, number][];
  pocket?: number;
}

export type FoulCode = "scratch" | "no_contact" | "wrong_ball_first" | "no_rail" | "illegal_break" | "timeout";

export type PoolEvent =
  | { type: "shot"; seat: Seat; durationMs: number; tracks: Track[] }
  | { type: "foul"; seat: Seat; code: FoulCode };

export type Group = "solids" | "stripes";
export type BallInHand = "anywhere" | "kitchen" | null;

export interface PoolState {
  mode: "bola-8";
  seats: [Seat, Seat];
  turn: Seat;
  /** Balls on the table, the cue ball always among them. */
  balls: Ball[];
  /** The break has not been played yet. */
  breaking: boolean;
  ballInHand: BallInHand;
  /** Null while the table is open. */
  groups: { seat: Seat; group: Group }[] | null;
  result: MatchResult | null;
}

export interface PoolPublicView {
  mode: "bola-8";
  balls: Ball[];
  breaking: boolean;
  ballInHand: BallInHand;
  groups: PoolState["groups"];
  /** Balls of its own group each seat has off the table. */
  scores: { seat: Seat; score: number }[];
}

export interface PoolLegal {
  shot: boolean;
  place: boolean;
  /** Balls the cue ball may touch first. */
  targets: number[];
  mustCallPocket: boolean;
}
