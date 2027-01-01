// A copy of the Hub's packages/shared-types/src/rules.ts, only to typecheck rules in this repository. The Hub's is the
// real one: copy it again when it changes.
// What a game's rules offer the server. The guide explains each part: EmpireHubGamesDevelopment, docs/03-o-contrato.

/** In the Hub, the list of installed ids. Here any game may be checked. */
export type GameId = string;
export type Seat = number; // 0-based, in table order; in team modes the team is seat % 2

export interface RulesContext {
  randomInt(maxExclusive: number): number; // server: crypto.randomInt
}

export type ClockSpec =
  | { kind: "none" }
  | { kind: "turn"; turnMs: number }
  | { kind: "bank"; bankMs: number; incrementMs: number };

export interface ModeSpec {
  id: string;
  minSeats: number;
  maxSeats: number;
  teams: boolean;
  clock: ClockSpec;
}

export interface SeatResult {
  seat: Seat;
  outcome: "win" | "loss" | "draw";
  score: number | null;
}
export interface MatchResult {
  reason: "normal" | "blocked" | "forfeit" | "timeout" | "draw";
  seats: SeatResult[];
}

export interface Transition<S, E> {
  state: S;
  events: E[];
  /**
   * A new turn starts here even if `toAct` is the same, as after a pool shot that keeps the table: its clock is full.
   * `delayMs` is how long the table animates first; the clock starts after it (at most 30 s).
   */
  newTurn?: { delayMs: number };
}
export type Applied<S, E> =
  | ({ ok: true } & Transition<S, E>)
  | { ok: false; error: "not_your_turn" | "illegal_move" | "bad_intent" };

/** A hand as it was dealt, and which of its cards were played face down. Seats in the order of the match. */
export interface EndedHand {
  /** The hand's number in the match, from 1. */
  hand: number;
  vira: string;
  seats: { seat: Seat; cards: { card: string; covered: boolean }[] }[];
}

export interface GameRules<State, PublicView, SeatView, Event, Legal> {
  readonly id: GameId;
  readonly modes: readonly ModeSpec[];
  /** `first` opens the match, where the game's own rules do not choose who does; absent: as the game decides. */
  init(setup: { mode: string; seats: readonly Seat[]; first?: Seat }, ctx: RulesContext): Transition<State, Event>;
  /** Validates the raw intent, then applies it. */
  apply(state: State, seat: Seat, intent: unknown, ctx: RulesContext): Applied<State, Event>;
  /** What this seat may do now; null when nothing. */
  legalIntents(state: State, seat: Seat): Legal | null;
  /** Everything a spectator may see. */
  publicView(state: State): PublicView;
  /** Only the private extra of this seat. */
  seatView(state: State, seat: Seat): SeatView;
  toAct(state: State): Seat[];
  timeout(state: State, seat: Seat, ctx: RulesContext): Transition<State, Event>;
  /**
   * What the others may see of a move being prepared, as the aim in pool. Validates the raw value and rebuilds it;
   * null drops it. It changes no state and must reveal nothing of `seatView`. Absent: the game has no preview.
   */
  preview?(state: State, seat: Seat, raw: unknown): unknown;
  /** The seat left for good. */
  forfeit(state: State, seat: Seat, ctx: RulesContext): Transition<State, Event>;
  result(state: State): MatchResult | null;
  /**
   * What a watcher may see of the last hand that ended by play; null before the first one ends and after a forfeit.
   * It is part of no view and no event.
   */
  endedHand?(state: State): EndedHand | null;
}
