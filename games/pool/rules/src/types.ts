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

/**
 * What the other seat sees while a move is prepared. `power` 0 is an aim before the cue is pulled; `cue` is the spot
 * where the cue ball is being placed with ball in hand.
 */
export type PoolPreview = Shot & { calledPocket?: number; cue?: { x: number; y: number } };

export interface Track {
  n: number;
  /** [milliseconds, x, y]; the client interpolates between keys. */
  keys: [number, number, number][];
  pocket?: number;
}

export type FoulCode =
  | "scratch"
  | "no_contact"
  | "wrong_ball_first"
  | "no_rail"
  | "illegal_break"
  | "timeout"
  // Regra brasileira
  | "wrong_ball_potted"
  | "colour_missed"
  | "rebreak";

export type PoolEvent =
  | { type: "shot"; seat: Seat; durationMs: number; tracks: Track[]; calledPocket?: number }
  | { type: "foul"; seat: Seat; code: FoulCode }
  /**
   * Bola 8: the price of a foul took ball `n` of `seat` (the opponent of who fouled) off the table, from where it
   * rested. It follows that `foul` event, once the table has stopped.
   */
  | { type: "removed"; seat: Seat; n: number; x: number; y: number }
  /** Regra brasileira: a tie after the last ball; `seat` was drawn to play the black. */
  | { type: "tiebreak"; seat: Seat };

/** How a match was won at the table; see the README. Resignation and timeout are only in the result's `reason`. */
export type Ended = "eight_early" | "eight_wrong_pocket" | "eight_with_foul" | "third_foul" | "points" | "cleared";

export type Group = "solids" | "stripes";
/** "kitchen" is behind the head string; "d" is the half circle of Regra brasileira. */
export type BallInHand = "anywhere" | "kitchen" | "d" | null;
export type ModeId = "bola-8" | "bola-9" | "regra-brasileira";

export interface SeatScore {
  seat: Seat;
  score: number;
}

/**
 * Regra brasileira, within a visit: its start; after a colour or a second colour, the ball on is compulsory; after the
 * ball on, a free colour; after the free colour, another colour at risk or the ball on.
 */
export type Stage = "start" | "ball_on" | "free_colour" | "second_colour";

export interface PoolState {
  mode: ModeId;
  seats: [Seat, Seat];
  turn: Seat;
  /** Balls on the table, the cue ball always among them. */
  balls: Ball[];
  /** The break has not been played yet. */
  breaking: boolean;
  ballInHand: BallInHand;
  /** Bola 8 only; null while the table is open. */
  groups: { seat: Seat; group: Group }[] | null;
  result: MatchResult | null;
  ended?: Ended;
  /** Regra brasileira: the black is back after a tie; the first pot of it or the first foul ends the match. */
  decider?: boolean;
  /** Bola 9: consecutive fouls of each seat. */
  fouls?: { seat: Seat; count: number }[];
  /** Regra brasileira. */
  points?: SeatScore[];
  stage?: Stage;
  /** Breaks taken again in a row. */
  retakes?: number;
}

export interface PoolPublicView {
  mode: ModeId;
  balls: Ball[];
  breaking: boolean;
  ballInHand: BallInHand;
  groups: PoolState["groups"];
  /** Absent while the match goes on, and after a resignation or a timeout. */
  ended?: Ended;
  /** Bola 8: balls of its own group each seat has off the table. Regra brasileira: points. Bola 9: always 0. */
  scores: SeatScore[];
  /** Bola 9 and Regra brasileira: the lowest ball on the table. */
  ballOn?: number;
  /** Bola 9: consecutive fouls; the third loses. */
  fouls?: { seat: Seat; count: number }[];
}

export interface PoolLegal {
  shot: boolean;
  place: boolean;
  /** Balls the cue ball may touch first. */
  targets: number[];
  mustCallPocket: boolean;
  /** Regra brasileira: targets that are a foul when touched first and not potted. */
  punished?: number[];
}
