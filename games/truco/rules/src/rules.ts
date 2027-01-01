import type { GameRules, MatchResult, ModeSpec, RulesContext, Seat, Transition } from "@empirehub/shared-types";

import { handWinner, manilhaOf, shuffledDeck, strength } from "./cards.ts";
import { parseIntent } from "./intent.ts";
import type {
  Index,
  Mode,
  Raised,
  Side,
  TrucoEvent,
  TrucoIntent,
  TrucoLegal,
  TrucoPublicView,
  TrucoSeatView,
  TrucoState,
  Value,
} from "./types.ts";

type Step = Transition<TrucoState, TrucoEvent>;

const TARGET = 12;
const ELEVEN = TARGET - 1;
const TRICK_MS = 1_500;
const HAND_MS = 5_000;
const TURN = { kind: "turn", turnMs: 45_000 } as const;

const modes: readonly (ModeSpec & { id: Mode })[] = [
  { id: "paulista", minSeats: 2, maxSeats: 2, teams: false, clock: TURN },
  { id: "paulista-duplas", minSeats: 4, maxSeats: 4, teams: true, clock: TURN },
];

// State is plain JSON by contract, so this is a full copy.
const copy = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T;

const sideOf = (seat: Seat): Side => (seat % 2 === 0 ? 0 : 1);
const otherSide = (side: Side): Side => (side === 0 ? 1 : 0);
const nextRaise = (value: Value): Raised | null => (value === 1 ? 3 : value === 12 ? null : ((value + 3) as Raised));

/** Both sides one point short: cards are played blind and nobody raises. */
const isIron = (state: TrucoState): boolean => state.points[0] === ELEVEN && state.points[1] === ELEVEN;
/** The side that alone has eleven points; its hand is played for 3 without raises. */
const elevenSide = (state: TrucoState): Side | null => {
  if (isIron(state)) return null;
  return state.points[0] === ELEVEN ? 0 : state.points[1] === ELEVEN ? 1 : null;
};

const cardsOf = (state: TrucoState, seat: Seat): string[] | undefined =>
  state.hands.find((hand) => hand.seat === seat)?.cards;

/** Seats in playing order, starting after `seat`. */
function after(state: TrucoState, seat: Seat): Seat[] {
  const at = state.seats.indexOf(seat) + 1;
  return [...state.seats.slice(at), ...state.seats.slice(0, at)];
}

/** Mutates the working copy: hand number `number`, led by the next seat of the previous one. */
function deal(state: TrucoState, number: number, ctx: RulesContext, events: TrucoEvent[]): void {
  const deck = shuffledDeck(ctx);
  const first = state.seats[(state.seats.indexOf(state.opener) + number - 1) % state.seats.length]!;
  state.hand = number;
  state.hands = state.seats.map((seat) => ({ seat, cards: deck.splice(0, 3) }));
  state.vira = deck[0]!;
  state.dealt = state.hands.map(({ seat, cards }) => ({ seat, cards: cards.map((card) => ({ card, covered: false })) }));
  state.leader = first;
  state.turn = first;
  state.value = 1;
  state.raise = null;
  state.raisedBy = null;
  state.trick = [];
  state.tricks = [];
  state.phase = elevenSide(state) === null ? "play" : "eleven";
  events.push({ type: "deal", hand: number, vira: state.vira, first });
}

function finished(state: TrucoState, reason: MatchResult["reason"], winner: Side): MatchResult {
  return {
    reason,
    seats: state.seats.map((seat) => ({
      seat,
      outcome: sideOf(seat) === winner ? "win" : "loss",
      score: state.points[sideOf(seat)],
    })),
  };
}

/** Scores the hand, then ends the match or deals the next one. Mutates the working copy. */
function endHand(
  state: TrucoState,
  winner: Side | null,
  points: number,
  ctx: RulesContext,
  events: TrucoEvent[],
): { delayMs: number } {
  // Kept before the next deal takes their place.
  state.ended = { hand: state.hand, vira: state.vira, seats: copy(state.dealt) };
  if (winner !== null) state.points[winner] = Math.min(TARGET, state.points[winner] + points);
  events.push({ type: "hand_end", winner, points: winner === null ? 0 : points });
  state.trick = [];
  if (winner !== null && state.points[winner] === TARGET) {
    state.phase = "over";
    state.raise = null;
    state.result = finished(state, "normal", winner);
  } else {
    deal(state, state.hand + 1, ctx, events);
  }
  return { delayMs: HAND_MS };
}

function toAct(state: TrucoState): Seat[] {
  if (state.phase === "play") return [state.turn];
  // Both opponents may answer a raise, the first answer counting; the one after the raiser comes first.
  if (state.phase === "raise") {
    return after(state, state.raise!.by).filter((seat) => sideOf(seat) !== sideOf(state.raise!.by));
  }
  if (state.phase === "eleven") return state.seats.filter((seat) => sideOf(seat) === elevenSide(state));
  return [];
}

function legalIntents(state: TrucoState, seat: Seat): TrucoLegal | null {
  if (!toAct(state).includes(seat)) return null;
  const legal: TrucoLegal = { play: [], cover: false, raise: null, answer: false, decide: false };
  if (state.phase === "eleven") return { ...legal, decide: true };
  if (state.phase === "raise") return { ...legal, answer: true, raise: nextRaise(state.raise!.to) };
  const mayRaise = !isIron(state) && elevenSide(state) === null && state.raisedBy !== sideOf(seat);
  return {
    ...legal,
    play: cardsOf(state, seat)!.map((_, index) => index),
    cover: state.tricks.length > 0,
    raise: mayRaise ? nextRaise(state.value) : null,
  };
}

function isLegal(legal: TrucoLegal, intent: TrucoIntent): boolean {
  switch (intent.type) {
    case "play":
      return legal.play.includes(intent.index) && (!intent.covered || legal.cover);
    case "raise":
      return legal.raise !== null;
    case "accept":
    case "run":
      return legal.answer;
    case "decide":
      return legal.decide;
  }
}

/** Applies an intent already known to be legal. */
function perform(previous: TrucoState, seat: Seat, intent: TrucoIntent, ctx: RulesContext): Step {
  const state = copy(previous);
  const events: TrucoEvent[] = [];
  const side = sideOf(seat);
  const done = (delayMs = 0): Step => ({ state, events, newTurn: { delayMs } });

  switch (intent.type) {
    case "decide": {
      events.push({ type: "eleven", side, play: intent.play });
      if (!intent.play) return done(endHand(state, otherSide(side), 1, ctx, events).delayMs);
      state.value = 3;
      state.phase = "play";
      return done();
    }
    case "raise": {
      // Raising in answer accepts what was asked first.
      if (state.raise) {
        state.value = state.raise.to;
        state.raisedBy = sideOf(state.raise.by);
      }
      const to = nextRaise(state.value)!;
      state.raise = { by: seat, to };
      state.phase = "raise";
      events.push({ type: "raise", seat, to });
      return done();
    }
    case "accept": {
      state.value = state.raise!.to;
      state.raisedBy = sideOf(state.raise!.by);
      state.raise = null;
      state.phase = "play";
      events.push({ type: "accept", seat, value: state.value });
      return done();
    }
    case "run": {
      events.push({ type: "run", seat });
      // The raiser takes what the hand was worth before asking.
      return done(endHand(state, sideOf(state.raise!.by), state.value, ctx, events).delayMs);
    }
    case "play": {
      const [played] = cardsOf(state, seat)!.splice(intent.index, 1) as [string];
      if (intent.covered) {
        state.dealt.find((hand) => hand.seat === seat)!.cards.find((dealt) => dealt.card === played)!.covered = true;
      }
      const card = intent.covered ? null : played;
      state.trick.push({ seat, card });
      events.push({ type: "play", seat, card });
      if (state.trick.length < state.seats.length) {
        state.turn = after(state, seat)[0]!;
        return done();
      }

      const manilha = manilhaOf(state.vira);
      const best = Math.max(...state.trick.map((entry) => strength(entry.card, manilha)));
      // In playing order, so the first is who played first of the best cards.
      const top = state.trick.filter((entry) => strength(entry.card, manilha) === best);
      const tied = top.some((entry) => sideOf(entry.seat) !== sideOf(top[0]!.seat));
      const winner = tied ? null : sideOf(top[0]!.seat);
      events.push({ type: "trick", winner, seat: tied ? null : top[0]!.seat });
      state.tricks.push(winner);
      state.trick = [];
      state.leader = top[0]!.seat;
      state.turn = state.leader;

      const handSide = handWinner(state.tricks);
      if (handSide === undefined) return done(TRICK_MS);
      return done(endHand(state, handSide, state.value, ctx, events).delayMs);
    }
  }
}

export const rules: GameRules<TrucoState, TrucoPublicView, TrucoSeatView, TrucoEvent, TrucoLegal> = {
  id: "truco",
  modes,

  init(setup, ctx) {
    const mode = modes.find((candidate) => candidate.id === setup.mode);
    const seats = [...setup.seats].sort((a, b) => a - b);
    const validSeats =
      mode !== undefined &&
      seats.length === mode.maxSeats &&
      new Set(seats).size === seats.length &&
      seats.every((seat) => Number.isInteger(seat) && seat >= 0) &&
      seats.filter((seat) => sideOf(seat) === 0).length === seats.length / 2 &&
      (setup.first === undefined || seats.includes(setup.first));
    // The server builds the setup, so a bad one is a bug and not a player's intent.
    if (!mode || !validSeats) throw new Error("invalid truco setup");

    const opener = setup.first ?? seats[0]!;
    const state: TrucoState = {
      mode: mode.id,
      seats,
      opener,
      hand: 0,
      vira: "",
      hands: [],
      dealt: [],
      ended: null,
      leader: opener,
      turn: opener,
      value: 1,
      raise: null,
      raisedBy: null,
      phase: "play",
      trick: [],
      tricks: [],
      points: [0, 0],
      result: null,
    };
    const events: TrucoEvent[] = [];
    deal(state, 1, ctx, events);
    return { state, events };
  },

  apply(state, seat, raw, ctx) {
    const intent = parseIntent(raw);
    if (!intent) return { ok: false, error: "bad_intent" };
    if (state.result) return { ok: false, error: "illegal_move" };
    const legal = legalIntents(state, seat);
    if (!legal) return { ok: false, error: "not_your_turn" };
    if (!isLegal(legal, intent)) return { ok: false, error: "illegal_move" };
    return { ok: true, ...perform(state, seat, intent, ctx) };
  },

  legalIntents,

  publicView(state) {
    return {
      mode: state.mode,
      hand: state.hand,
      vira: state.vira,
      manilha: manilhaOf(state.vira),
      leader: state.leader,
      turn: state.phase === "play" ? state.turn : null,
      value: state.value,
      raise: state.raise && { ...state.raise },
      raisedBy: state.raisedBy,
      phase: state.phase,
      iron: isIron(state),
      players: state.hands.map(({ seat, cards }) => ({ seat, cards: cards.length })),
      trick: copy(state.trick),
      tricks: [...state.tricks],
      sides: ([0, 1] as const).map((side) => ({
        side,
        seats: state.seats.filter((seat) => sideOf(seat) === side),
        points: state.points[side],
      })),
    };
  },

  seatView(state, seat) {
    const cards = cardsOf(state, seat);
    if (!cards) return { hand: [] };
    if (isIron(state)) return { hand: cards.map(() => null) };
    const partner = state.seats.find((other) => other !== seat && sideOf(other) === sideOf(seat));
    const deciding = state.phase === "eleven" && sideOf(seat) === elevenSide(state);
    return { hand: [...cards], ...(deciding && partner !== undefined && { partner: [...cardsOf(state, partner)!] }) };
  },

  toAct,

  timeout(state, seat, ctx) {
    if (!toAct(state).includes(seat)) return { state, events: [] };
    if (state.phase === "raise") return perform(state, seat, { type: "run" }, ctx);
    if (state.phase === "eleven") return perform(state, seat, { type: "decide", play: false }, ctx);
    const manilha = manilhaOf(state.vira);
    const strengths = cardsOf(state, seat)!.map((card) => strength(card, manilha));
    // In the iron hand nobody sees their cards, so waiting must not pick a better one than playing would.
    const index = isIron(state) ? 0 : (strengths.indexOf(Math.min(...strengths)) as Index);
    return perform(state, seat, { type: "play", index }, ctx);
  },

  forfeit(previous, seat) {
    if (previous.result || !previous.seats.includes(seat)) return { state: previous, events: [] };
    const state = copy(previous);
    state.phase = "over";
    state.raise = null;
    state.result = finished(state, "forfeit", otherSide(sideOf(seat)));
    state.ended = null;
    return { state, events: [] };
  },

  result: (state) => copy(state.result),

  endedHand: (state) => copy(state.ended),
};
