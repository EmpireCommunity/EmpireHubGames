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
  Knock,
  Mode,
  Player,
  Round,
  Tile,
} from "./types.ts";

type Step = Transition<DominoState, DominoEvent>;

const TURN_MS = 60_000;
/** How long the table shows a finished hand before the clock of the next one starts. */
const NEXT_HAND_MS = 2_000;
const TEAM_TARGET = 6;
const KNOCK_POINTS: Readonly<Record<Knock, number>> = { simples: 1, carroca: 2, la_e_lo: 3, cruzada: 4 };

const modes: readonly (ModeSpec & { id: Mode })[] = [
  { id: "draw", minSeats: 2, maxSeats: 4, teams: false, clock: { kind: "turn", turnMs: TURN_MS } },
  { id: "block", minSeats: 2, maxSeats: 4, teams: false, clock: { kind: "turn", turnMs: TURN_MS } },
  { id: "duplas", minSeats: 4, maxSeats: 4, teams: true, clock: { kind: "turn", turnMs: TURN_MS } },
];

/** Compra deals 6 to three or four players, so that a boneyard remains. */
const handSize = (mode: Mode, players: number): number => (mode === "draw" && players > 2 ? 6 : 7);

// State is plain JSON by contract, so this is a full copy.
const copy = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T;

const activePlayers = (round: Round): Player[] => round.players.filter((player) => !player.out);
const playerAt = (round: Round, seat: Seat): Player | undefined => round.players.find((player) => player.seat === seat);
const teamOf = (seat: Seat): number => seat % 2;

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

/** Shuffles and deals a hand. Without a `starter`, the highest tile of the table opens and must be played. */
function deal(mode: Mode, seats: readonly Seat[], ctx: RulesContext, number: number, starter: Seat | null): Round {
  const tiles = shuffledSet(ctx);
  const size = handSize(mode, seats.length);
  const round: Round = {
    number,
    players: seats.map((seat) => ({ seat, hand: tiles.splice(0, size), out: false })),
    boneyard: tiles,
    chain: [],
    turn: starter ?? seats[0]!,
    ...(mode === "duplas" && { last: [null, null] }),
    ...(mode === "block" && { passed: [] }),
  };
  if (starter === null) round.turn = opener(round);
  else round.free = true;
  return round;
}

/** A double that fits both ends is a cruzada; another tile that fits two different ends is a lá e lô. */
function knockOf(ends: [number, number] | null, [a, b]: Tile): Knock {
  const bothEnds = ends !== null && ((ends[0] === a && ends[1] === b) || (ends[0] === b && ends[1] === a));
  if (a === b) return bothEnds ? "cruzada" : "carroca";
  return bothEnds ? "la_e_lo" : "simples";
}

function plays(round: Round, hand: readonly Tile[]): DominoIntent[] {
  const ends = chainEnds(round.chain);
  if (!ends && round.free) return hand.map((tile) => ({ type: "play", tile: [tile[0], tile[1]], end: "left" }));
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

interface Ending {
  reason: "out" | "blocked";
  winners: Seat[];
  /** How the winner went out. */
  knock?: Knock;
}

/**
 * Finishes the hand. With individual modes one hand is the whole match; Duplas deals the next one until a team reaches
 * the target. Mutates the working copy.
 */
function endRound(state: DominoState, ending: Ending, events: DominoEvent[], ctx: RulesContext): void {
  const { reason, winners, knock } = ending;
  const teams = state.mode === "duplas";
  const tied = !teams && winners.length > 1;
  const points = teams ? (knock ? KNOCK_POINTS[knock] : winners.length > 0 ? 1 : 0) : tied ? 0 : 1;
  events.push({
    type: "round_end",
    reason,
    hands: activePlayers(state.round).map(({ seat, hand }) => ({ seat, tiles: copy(hand), pips: pips(hand) })),
    winners: [...winners],
    ...(teams && { points, ...(knock && { knock }) }),
  });
  if (state.round.passed) state.round.passed = [];
  for (const entry of state.scores) if (winners.includes(entry.seat)) entry.score += points;

  if (teams && state.scores.every((entry) => entry.score < TEAM_TARGET)) {
    const seats = state.round.players.map((player) => player.seat);
    // Whoever went out opens with any tile; after a blocked hand, the winners' last to play; after a tie, the highest.
    const team = winners[0] === undefined ? null : teamOf(winners[0]);
    const blockedStarter =
      team === null ? null : (state.round.last![team] ?? seats.find((seat) => teamOf(seat) === team)!);
    const starter = reason === "out" ? winners[0]! : blockedStarter;
    state.round = deal(state.mode, seats, ctx, state.round.number + 1, starter);
    return;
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

function endIfBlocked(state: DominoState, events: DominoEvent[], ctx: RulesContext): void {
  if (!isBlocked(state)) return;
  const players = activePlayers(state.round);
  // In Duplas the pips of the two partners count together.
  const side = (seat: Seat): number => (state.mode === "duplas" ? teamOf(seat) : seat);
  const held = (seat: Seat): number =>
    players.filter((player) => side(player.seat) === side(seat)).reduce((sum, player) => sum + pips(player.hand), 0);
  const fewest = Math.min(...players.map((player) => held(player.seat)));
  let winners = players.filter((player) => held(player.seat) === fewest).map((player) => player.seat);
  // Both teams on the same count: nobody scores.
  if (state.mode === "duplas" && winners.length === players.length) winners = [];
  endRound(state, { reason: "blocked", winners }, events, ctx);
}

/** Applies an intent already known to be legal. */
function perform(previous: DominoState, seat: Seat, intent: DominoIntent, ctx: RulesContext): Step {
  const state = copy(previous);
  const { round } = state;
  const player = playerAt(round, seat)!;
  const events: DominoEvent[] = [];
  // A new hand is a new turn even when whoever closed the last one opens it.
  const step = (): Step => ({
    state,
    events,
    ...(state.round.number !== previous.round.number && { newTurn: { delayMs: NEXT_HAND_MS } }),
  });

  if (intent.type === "play") {
    const index = player.hand.findIndex((tile) => sameTile(tile, intent.tile));
    const [tile] = player.hand.splice(index, 1) as [Tile];
    const ends = chainEnds(round.chain);
    const [a, b] = tile;
    if (!ends) round.chain.push([a, b]);
    else if (intent.end === "left") round.chain.unshift(b === ends[0] ? [a, b] : [b, a]);
    else round.chain.push(a === ends[1] ? [a, b] : [b, a]);
    events.push({ type: "play", seat, tile: [a, b], end: intent.end });
    if (round.last) round.last[teamOf(seat)] = seat;
    if (round.passed) round.passed = round.passed.filter((other) => other !== seat);
    if (player.hand.length === 0) {
      const teams = state.mode === "duplas";
      const winners = teams
        ? round.players.map((other) => other.seat).filter((other) => teamOf(other) === teamOf(seat))
        : [seat];
      // The one who went out goes first, as they open the next hand.
      winners.sort((x, y) => Number(y === seat) - Number(x === seat));
      endRound(state, { reason: "out", winners, ...(teams && { knock: knockOf(ends, tile) }) }, events, ctx);
      return step();
    }
    round.turn = nextSeat(round, seat);
  } else if (intent.type === "draw") {
    // The boneyard was shuffled at the deal; the turn stays with this seat.
    player.hand.push(round.boneyard.pop()!);
    events.push({ type: "draw", seat });
  } else {
    events.push({ type: "pass", seat });
    if (state.mode === "block") round.passed = [...(round.passed ?? []).filter((other) => other !== seat), seat];
    round.turn = nextSeat(round, seat);
  }

  endIfBlocked(state, events, ctx);
  return step();
}

export const rules: GameRules<DominoState, DominoPublicView, DominoSeatView, DominoEvent, DominoIntent[]> = {
  id: "domino",
  modes,

  init(setup, ctx) {
    const mode = modes.find((candidate) => candidate.id === setup.mode);
    const seats = [...setup.seats].sort((a, b) => a - b);
    const validSeats =
      mode !== undefined &&
      seats.length >= mode.minSeats &&
      seats.length <= mode.maxSeats &&
      new Set(seats).size === seats.length &&
      seats.every((seat) => Number.isInteger(seat) && seat >= 0) &&
      // The tiles decide who opens, so `first` is only checked.
      (setup.first === undefined || seats.includes(setup.first)) &&
      (!mode.teams || seats.filter((seat) => teamOf(seat) === 0).length === seats.length / 2);
    // The server builds the setup, so a bad one is a bug and not a player's intent.
    if (!mode || !validSeats) throw new Error("invalid domino setup");

    const round = deal(mode.id, seats, ctx, 1, null);
    const scores = seats.map((seat) => ({ seat, score: 0 }));
    return { state: { mode: mode.id, scores, round, result: null }, events: [] };
  },

  apply(state, seat, raw, ctx) {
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
    return { ok: true, ...perform(state, seat, intent, ctx) };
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
      ...(mode === "block" && { passed: [...(round.passed ?? [])] }),
      ...(mode === "duplas" && {
        teams: [0, 1].map((team) => {
          const members = scores.filter((entry) => teamOf(entry.seat) === team);
          return { team, seats: members.map((entry) => entry.seat), score: members[0]!.score };
        }),
      }),
    };
  },

  seatView({ round }, seat) {
    const player = playerAt(round, seat);
    return { hand: player && !player.out ? copy(player.hand) : [] };
  },

  toAct: (state) => (state.result ? [] : [state.round.turn]),

  timeout(state, seat, ctx) {
    // Plays come first in the legal list; without one it holds only the draw or the pass.
    const first = legalIntents(state, seat)?.[0];
    return first ? perform(state, seat, first, ctx) : { state, events: [] };
  },

  forfeit(previous, seat, ctx) {
    const leaver = playerAt(previous.round, seat);
    if (previous.result || !leaver || leaver.out) return { state: previous, events: [] };

    const state = copy(previous);
    const { round } = state;
    playerAt(round, seat)!.out = true;
    if (round.passed) round.passed = round.passed.filter((other) => other !== seat);
    const events: DominoEvent[] = [{ type: "eliminated", seat }];
    const remaining = activePlayers(round);

    // Duplas is lost by the leaver's team, whatever the score; otherwise the match goes on while two remain.
    const winning = state.mode === "duplas" ? remaining.filter((player) => teamOf(player.seat) !== teamOf(seat)) : remaining;
    if (state.mode === "duplas" || remaining.length === 1) {
      // No round_end: the hands of an abandoned round are never revealed.
      const winners = winning.map((player) => player.seat);
      const result: MatchResult = {
        reason: "forfeit",
        seats: state.scores.map((entry) => ({
          seat: entry.seat,
          outcome: winners.includes(entry.seat) ? "win" : "loss",
          score: entry.score,
        })),
      };
      if (round.passed) round.passed = [];
      state.result = result;
      return { state, events };
    }

    // Before the first tile the opening may pass to someone else.
    if (round.chain.length === 0) round.turn = opener(round);
    else if (round.turn === seat) round.turn = nextSeat(round, seat);
    endIfBlocked(state, events, ctx);
    return { state, events };
  },

  result: (state) => copy(state.result),
};
