import type { GameRules, MatchResult, ModeSpec, RulesContext, Seat, Transition } from "@empirehub/shared-types";

import { CENTRE, cellOf, destination, SAFE_CELLS, YARD } from "./board.ts";
import { parseIntent } from "./intent.ts";
import type {
  Colour,
  LudoEvent,
  LudoIntent,
  LudoLegal,
  LudoPublicView,
  LudoState,
  Mode,
  Player,
} from "./types.ts";

type Step = Transition<LudoState, LudoEvent>;

const ROLL_MS = 900;
const CELL_MS = 160;
const CAPTURE_MS = 500;
const TURN = { kind: "turn", turnMs: 30_000 } as const;

const modes: readonly (ModeSpec & { id: Mode })[] = [
  { id: "ludo", minSeats: 2, maxSeats: 4, teams: false, clock: TURN },
  { id: "ludo-rapido", minSeats: 2, maxSeats: 4, teams: false, clock: TURN },
];

// State is plain JSON by contract, so this is a full copy.
const copy = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T;

const playerAt = (state: LudoState, seat: Seat): Player | undefined =>
  state.players.find((player) => player.seat === seat);

/** Pawns that may move by this number. */
const movable = (player: Player, die: number): number[] =>
  player.pawns.flatMap((pos, pawn) => (destination(pos, die) === null ? [] : [pawn]));

/** Mutates the working copy: the next seat still playing rolls. */
function passTurn(state: LudoState): void {
  const active = state.players.filter((player) => !player.out).map((player) => player.seat);
  state.turn = active.find((seat) => seat > state.turn) ?? active[0]!;
  state.phase = "roll";
  state.die = null;
  state.sixes = 0;
}

function finished(state: LudoState, reason: MatchResult["reason"], winner: Seat): MatchResult {
  return {
    reason,
    seats: state.players.map((player) => ({
      seat: player.seat,
      outcome: player.seat === winner ? "win" : "loss",
      score: player.pawns.filter((pos) => pos === CENTRE).length,
    })),
  };
}

/** Sends home every pawn of another colour on the cell, unless the cell is safe. */
function capture(state: LudoState, mover: Player, pos: number, events: LudoEvent[]): boolean {
  const cell = cellOf(mover.colour, pos);
  if (cell === null || SAFE_CELLS.includes(cell)) return false;
  let taken = false;
  for (const victim of state.players) {
    if (victim === mover) continue;
    victim.pawns.forEach((other, pawn) => {
      if (cellOf(victim.colour, other) !== cell) return;
      victim.pawns[pawn] = YARD;
      events.push({ type: "capture", seat: mover.seat, victim: victim.seat, pawn });
      taken = true;
    });
  }
  return taken;
}

/** Moves a pawn known to be able to by the die, mutating the working copy. Returns how long the table animates it. */
function move(state: LudoState, pawn: number, events: LudoEvent[], auto: boolean): number {
  const player = playerAt(state, state.turn)!;
  const die = state.die!;
  const from = player.pawns[pawn]!;
  const to = destination(from, die)!;
  player.pawns[pawn] = to;
  events.push({ type: "move", seat: player.seat, pawn, from, to, ...(auto && { auto: true }) });
  const taken = capture(state, player, to, events);
  const delayMs = (from === YARD ? 1 : to - from) * CELL_MS + (taken ? CAPTURE_MS : 0);

  if (player.pawns.every((pos) => pos === CENTRE)) {
    state.phase = "over";
    state.die = null;
    state.result = finished(state, "normal", player.seat);
  } else if (die === 6 || taken || to === CENTRE) {
    state.phase = "roll";
    state.die = null;
  } else {
    passTurn(state);
  }
  return delayMs;
}

/** Applies an intent already known to be legal. */
function perform(previous: LudoState, intent: LudoIntent, ctx: RulesContext): Step {
  const state = copy(previous);
  const events: LudoEvent[] = [];
  const done = (delayMs: number): Step => ({ state, events, newTurn: { delayMs } });

  if (intent.type === "move") return done(move(state, intent.pawn, events, false));

  const player = playerAt(state, state.turn)!;
  const value = ctx.randomInt(6) + 1;
  events.push({ type: "roll", seat: player.seat, value });
  state.sixes = value === 6 ? state.sixes + 1 : 0;
  const pawns = state.sixes === 3 ? [] : movable(player, value);
  if (pawns.length === 0) {
    events.push({ type: "pass", seat: player.seat, reason: state.sixes === 3 ? "three_sixes" : "no_move" });
    passTurn(state);
    return done(ROLL_MS);
  }
  state.die = value;
  state.phase = "move";
  // Pawns on the same position make the same move.
  if (new Set(pawns.map((pawn) => player.pawns[pawn])).size === 1) {
    return done(ROLL_MS + move(state, pawns[0]!, events, true));
  }
  return done(ROLL_MS);
}

function legalIntents(state: LudoState, seat: Seat): LudoLegal | null {
  if (state.result || state.turn !== seat) return null;
  if (state.phase === "roll") return { roll: true, pawns: [] };
  return { roll: false, pawns: movable(playerAt(state, seat)!, state.die!) };
}

export const rules: GameRules<LudoState, LudoPublicView, null, LudoEvent, LudoLegal> = {
  id: "ludo",
  modes,

  init(setup) {
    const mode = modes.find((candidate) => candidate.id === setup.mode);
    const seats = [...setup.seats].sort((a, b) => a - b);
    const validSeats =
      mode !== undefined &&
      seats.length >= mode.minSeats &&
      seats.length <= mode.maxSeats &&
      new Set(seats).size === seats.length &&
      seats.every((seat) => Number.isInteger(seat) && seat >= 0) &&
      (setup.first === undefined || seats.includes(setup.first));
    // The server builds the setup, so a bad one is a bug and not a player's intent.
    if (!mode || !validSeats) throw new Error("invalid ludo setup");

    const players = seats.map((seat, index) => ({
      seat,
      // Two players sit across the board from each other.
      colour: (seats.length === 2 ? index * 2 : index) as Colour,
      pawns: mode.id === "ludo" ? [YARD, YARD, YARD, YARD] : [0, 0],
      out: false,
    }));
    const state: LudoState = {
      mode: mode.id,
      turn: setup.first ?? seats[0]!,
      phase: "roll",
      die: null,
      sixes: 0,
      players,
      result: null,
    };
    return { state, events: [] };
  },

  apply(state, seat, raw, ctx) {
    const intent = parseIntent(raw);
    if (!intent) return { ok: false, error: "bad_intent" };
    if (state.result) return { ok: false, error: "illegal_move" };
    const legal = legalIntents(state, seat);
    if (!legal) return { ok: false, error: "not_your_turn" };
    const allowed = intent.type === "roll" ? legal.roll : legal.pawns.includes(intent.pawn);
    if (!allowed) return { ok: false, error: "illegal_move" };
    return { ok: true, ...perform(state, intent, ctx) };
  },

  legalIntents,

  publicView({ mode, turn, phase, die, sixes, players }) {
    return { mode, turn, phase, die, sixes, players: copy(players) };
  },

  // Nothing is hidden in ludo.
  seatView: () => null,

  toAct: (state) => (state.result ? [] : [state.turn]),

  timeout(state, seat, ctx) {
    const legal = legalIntents(state, seat);
    if (!legal) return { state, events: [] };
    if (legal.roll) return perform(state, { type: "roll" }, ctx);
    const { pawns } = playerAt(state, seat)!;
    const ahead = legal.pawns.reduce((best, pawn) => (pawns[pawn]! > pawns[best]! ? pawn : best));
    return perform(state, { type: "move", pawn: ahead }, ctx);
  },

  forfeit(previous, seat) {
    const leaver = playerAt(previous, seat);
    if (previous.result || !leaver || leaver.out) return { state: previous, events: [] };
    const state = copy(previous);
    const player = playerAt(state, seat)!;
    player.out = true;
    // The pawns leave the board; those already in the centre still count in the score.
    player.pawns = player.pawns.map((pos) => (pos === CENTRE ? CENTRE : YARD));
    const events: LudoEvent[] = [{ type: "eliminated", seat }];
    const remaining = state.players.filter((other) => !other.out);
    if (remaining.length === 1) {
      state.phase = "over";
      state.die = null;
      state.result = finished(state, "forfeit", remaining[0]!.seat);
      return { state, events };
    }
    if (state.turn !== seat) return { state, events };
    passTurn(state);
    return { state, events, newTurn: { delayMs: 0 } };
  },

  result: (state) => copy(state.result),
};
