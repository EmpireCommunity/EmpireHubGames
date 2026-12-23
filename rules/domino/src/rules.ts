import type { GameRules, MatchResult, ModeSpec, RulesContext, Seat, Transition } from "@empirehub/shared-types";

import { parseIntent } from "./intent.ts";
import { openingRank, pips, sameTile, shuffledSet } from "./tiles.ts";
import type {
  DominoEvent,
  DominoIntent,
  DominoPublicView,
  DominoSeatView,
  DominoState,
  End,
  Mode,
  Player,
  Round,
  Tile,
} from "./types.ts";

type Step = Transition<DominoState, DominoEvent>;

const TURN_MS = 60_000;

const modes: readonly (ModeSpec & { id: Mode })[] = [
  { id: "draw", minSeats: 2, maxSeats: 4, teams: false, clock: { kind: "turn", turnMs: TURN_MS } },
  { id: "block", minSeats: 2, maxSeats: 4, teams: false, clock: { kind: "turn", turnMs: TURN_MS } },
];

/** Compra deals 6 to three or four players, so that a boneyard remains. */
const handSize = (mode: Mode, players: number): number => (mode === "draw" && players > 2 ? 6 : 7);

// State is plain JSON by contract, so this is a full copy.
const copy = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T;

const activePlayers = (round: Round): Player[] => round.players.filter((player) => !player.out);
const playerAt = (round: Round, seat: Seat): Player | undefined => round.players.find((player) => player.seat === seat);

const chainEnds = (chain: readonly Tile[]): [number, number] | null => {
  const first = chain[0];
  const last = chain[chain.length - 1];
  return first && last ? [first[0], last[1]] : null;
};

/** The active player holding the tile that must open the round. */
function opener(round: Round): Seat {
  const best = (player: Player) => Math.max(...player.hand.map(openingRank));
  return activePlayers(round).reduce((leader, player) => (best(player) > best(leader) ? player : leader)).seat;
}

function nextSeat(round: Round, after: Seat): Seat {
  const seats = activePlayers(round).map((player) => player.seat);
  return seats.find((seat) => seat > after) ?? seats[0]!;
}

function plays(round: Round, hand: readonly Tile[]): DominoIntent[] {
  const ends = chainEnds(round.chain);
  if (!ends) {
    // Only the player in turn is asked before the first tile, and theirs is the best of the table.
    const tile = hand.reduce((best, next) => (openingRank(next) > openingRank(best) ? next : best));
    return [{ type: "play", tile: [tile[0], tile[1]], end: "left" }];
  }
  const sides: [End, number][] = [
    ["left", ends[0]],
    ["right", ends[1]],
  ];
  return hand.flatMap((tile) =>
    sides
      .filter(([, value]) => tile.includes(value))
      .map(([end]): DominoIntent => ({ type: "play", tile: [tile[0], tile[1]], end })),
  );
}

function legalIntents(state: DominoState, seat: Seat): DominoIntent[] | null {
  const { round } = state;
  const player = playerAt(round, seat);
  if (state.result || round.turn !== seat || !player) return null;
  const options = plays(round, player.hand);
  if (options.length > 0) return options;
  return state.mode === "draw" && round.boneyard.length > 0 ? [{ type: "draw" }] : [{ type: "pass" }];
}

const isBlocked = (state: DominoState): boolean =>
  state.round.chain.length > 0 &&
  !(state.mode === "draw" && state.round.boneyard.length > 0) &&
  activePlayers(state.round).every((player) => plays(state.round, player.hand).length === 0);

/** Finishes the round. With individual modes one round is the whole match. Mutates the working copy. */
function endRound(state: DominoState, reason: "out" | "blocked", winners: Seat[], events: DominoEvent[]): void {
  events.push({
    type: "round_end",
    reason,
    hands: activePlayers(state.round).map(({ seat, hand }) => ({ seat, tiles: copy(hand), pips: pips(hand) })),
    winners: [...winners],
  });
  const tied = winners.length > 1;
  if (!tied) {
    for (const entry of state.scores) if (winners.includes(entry.seat)) entry.score += 1;
  }
  state.result = {
    reason: reason === "out" ? "normal" : "blocked",
    seats: state.scores.map(({ seat, score }) => ({
      seat,
      outcome: winners.includes(seat) ? (tied ? "draw" : "win") : "loss",
      score,
    })),
  };
}

function endIfBlocked(state: DominoState, events: DominoEvent[]): void {
  if (!isBlocked(state)) return;
  const players = activePlayers(state.round);
  const fewest = Math.min(...players.map((player) => pips(player.hand)));
  const winners = players.filter((player) => pips(player.hand) === fewest).map((player) => player.seat);
  endRound(state, "blocked", winners, events);
}

/** Applies an intent already known to be legal. */
function perform(previous: DominoState, seat: Seat, intent: DominoIntent): Step {
  const state = copy(previous);
  const { round } = state;
  const player = playerAt(round, seat)!;
  const events: DominoEvent[] = [];

  if (intent.type === "play") {
    const index = player.hand.findIndex((tile) => sameTile(tile, intent.tile));
    const [tile] = player.hand.splice(index, 1) as [Tile];
    const ends = chainEnds(round.chain);
    const [a, b] = tile;
    if (!ends) round.chain.push([a, b]);
    else if (intent.end === "left") round.chain.unshift(b === ends[0] ? [a, b] : [b, a]);
    else round.chain.push(a === ends[1] ? [a, b] : [b, a]);
    events.push({ type: "play", seat, tile: [a, b], end: intent.end });
    if (player.hand.length === 0) {
      endRound(state, "out", [seat], events);
      return { state, events };
    }
    round.turn = nextSeat(round, seat);
  } else if (intent.type === "draw") {
    // The boneyard was shuffled at the deal; the turn stays with this seat.
    player.hand.push(round.boneyard.pop()!);
    events.push({ type: "draw", seat });
  } else {
    events.push({ type: "pass", seat });
    round.turn = nextSeat(round, seat);
  }

  endIfBlocked(state, events);
  return { state, events };
}

export const rules: GameRules<DominoState, DominoPublicView, DominoSeatView, DominoEvent, DominoIntent[]> = {
  id: "domino",
  modes,

  init(setup, ctx: RulesContext) {
    const mode = modes.find((candidate) => candidate.id === setup.mode);
    const seats = [...setup.seats].sort((a, b) => a - b);
    const validSeats =
      mode !== undefined &&
      seats.length >= mode.minSeats &&
      seats.length <= mode.maxSeats &&
      new Set(seats).size === seats.length &&
      seats.every((seat) => Number.isInteger(seat) && seat >= 0);
    // The server builds the setup, so a bad one is a bug and not a player's intent.
    if (!mode || !validSeats) throw new Error("invalid domino setup");

    const tiles = shuffledSet(ctx);
    const size = handSize(mode.id, seats.length);
    const round: Round = {
      number: 1,
      players: seats.map((seat) => ({ seat, hand: tiles.splice(0, size), out: false })),
      boneyard: tiles,
      chain: [],
      turn: seats[0]!,
    };
    round.turn = opener(round);
    const scores = seats.map((seat) => ({ seat, score: 0 }));
    return { state: { mode: mode.id, scores, round, result: null }, events: [] };
  },

  apply(state, seat, raw) {
    const intent = parseIntent(raw);
    if (!intent) return { ok: false, error: "bad_intent" };
    if (state.result) return { ok: false, error: "illegal_move" };
    const legal = legalIntents(state, seat);
    if (!legal) return { ok: false, error: "not_your_turn" };
    const allowed = legal.some((option) =>
      option.type === "play" && intent.type === "play"
        ? option.end === intent.end && sameTile(option.tile, intent.tile)
        : option.type === intent.type,
    );
    if (!allowed) return { ok: false, error: "illegal_move" };
    return { ok: true, ...perform(state, seat, intent) };
  },

  legalIntents,

  publicView({ mode, round, scores }) {
    return {
      mode,
      round: round.number,
      chain: copy(round.chain),
      ends: chainEnds(round.chain),
      players: round.players.map(({ seat, hand, out }) => ({ seat, tiles: hand.length, out })),
      boneyard: round.boneyard.length,
      scores: copy(scores),
    };
  },

  seatView({ round }, seat) {
    const player = playerAt(round, seat);
    return { hand: player && !player.out ? copy(player.hand) : [] };
  },

  toAct: (state) => (state.result ? [] : [state.round.turn]),

  timeout(state, seat) {
    // Plays come first in the legal list; without one it holds only the draw or the pass.
    const first = legalIntents(state, seat)?.[0];
    return first ? perform(state, seat, first) : { state, events: [] };
  },

  forfeit(previous, seat) {
    const leaver = playerAt(previous.round, seat);
    if (previous.result || !leaver || leaver.out) return { state: previous, events: [] };

    const state = copy(previous);
    const { round } = state;
    playerAt(round, seat)!.out = true;
    const events: DominoEvent[] = [{ type: "eliminated", seat }];
    const remaining = activePlayers(round);

    if (remaining.length === 1) {
      // No round_end: the hands of an abandoned round are never revealed.
      const winner = remaining[0]!.seat;
      const result: MatchResult = {
        reason: "forfeit",
        seats: state.scores.map((entry) => ({
          seat: entry.seat,
          outcome: entry.seat === winner ? "win" : "loss",
          score: entry.score,
        })),
      };
      state.result = result;
      return { state, events };
    }

    // Before the first tile the opening may pass to someone else.
    if (round.chain.length === 0) round.turn = opener(round);
    else if (round.turn === seat) round.turn = nextSeat(round, seat);
    endIfBlocked(state, events);
    return { state, events };
  },

  result: (state) => copy(state.result),
};
