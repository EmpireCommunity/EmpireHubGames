import { DECK_SIZE, manilhaOf, shuffledDeck, strength } from "@empirehub/rules-truco";
import type { GameRules, MatchResult, RulesContext, Seat, Transition } from "@empirehub/shared-types";

import { parseIntent } from "./intent.ts";
import type {
  CapoteEvent,
  CapoteIntent,
  CapoteLegal,
  CapotePublicView,
  CapoteSeatView,
  CapoteState,
  Player,
  Settings,
} from "./types.ts";

export const SETTINGS: Readonly<Settings> = {
  bidding: "together",
  handSize: 3,
  errorLimit: 4,
  errorsPerTrickMissed: 1,
  timeoutBid: 0,
  minSeats: 2,
  maxSeats: 6,
  turnMs: 30_000,
};

type Step = Transition<CapoteState, CapoteEvent>;

const BIDS_MS = 1_500;
const TRICK_MS = 1_500;
const HAND_MS = 5_000; // the table shows the last trick, then gathers, shuffles and deals

// State is plain JSON by contract, so this is a full copy.
const copy = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T;

const playerOf = (state: CapoteState, seat: Seat): Player | undefined =>
  state.players.find((player) => player.seat === seat);
const standing = (state: CapoteState): Player[] => state.players.filter((player) => !player.out);
/** The next standing seat after `seat`, which need not be standing itself. */
const next = (state: CapoteState, seat: Seat): Seat => {
  const players = standing(state);
  return (players.find((player) => player.seat > seat) ?? players[0]!).seat;
};

/** Who took the trick: nobody when the highest strength is on more than one card. */
function trickWinner(state: CapoteState): Seat | null {
  const manilha = manilhaOf(state.vira);
  const best = Math.max(...state.trick.map((entry) => strength(entry.card, manilha)));
  const top = state.trick.filter((entry) => strength(entry.card, manilha) === best);
  return top.length === 1 ? top[0]!.seat : null;
}

export function createRules(
  changes: Partial<Settings> = {},
): GameRules<CapoteState, CapotePublicView, CapoteSeatView, CapoteEvent, CapoteLegal> {
  const settings: Settings = { ...SETTINGS, ...changes };
  // Every seat gets a whole hand and one card is left for the vira.
  const { handSize, maxSeats } = settings;
  if (!Number.isInteger(handSize) || handSize < 1 || handSize * maxSeats + 1 > DECK_SIZE) {
    throw new Error("invalid capote settings");
  }
  const secret = settings.bidding === "together";

  /** Mutates the working copy. The rest of the deck is not kept: nothing may read it. */
  function deal(state: CapoteState, opener: Seat, ctx: RulesContext, events: CapoteEvent[]): void {
    const deck = shuffledDeck(ctx);
    state.hand += 1;
    state.opener = state.leader = state.turn = opener;
    for (const player of state.players) {
      player.cards = player.out ? [] : deck.splice(0, settings.handSize);
      player.bid = null;
      player.taken = 0;
    }
    state.vira = deck[0]!;
    state.phase = "bid";
    state.trick = [];
    events.push({ type: "deal", hand: state.hand, vira: state.vira, first: opener });
  }

  function finish(state: CapoteState, reason: MatchResult["reason"], winners: Seat[]): void {
    state.phase = "over";
    state.result = {
      reason,
      seats: state.players.map((player) => ({
        seat: player.seat,
        outcome: !winners.includes(player.seat) ? "loss" : winners.length === 1 ? "win" : "draw",
        score: player.errors,
      })),
    };
  }

  /** Charges the errors of the hand, then ends the match or deals the next one. */
  function endHand(state: CapoteState, ctx: RulesContext, events: CapoteEvent[]): void {
    const played = standing(state);
    for (const player of played) {
      player.errors += Math.abs(player.bid! - player.taken) * settings.errorsPerTrickMissed;
    }
    events.push({
      type: "hand_end",
      players: played.map(({ seat, bid, taken, errors }) => ({ seat, bid: bid!, taken, errors })),
    });
    for (const player of played) {
      if (player.errors < settings.errorLimit) continue;
      player.out = true;
      events.push({ type: "out", seat: player.seat });
    }
    const left = standing(state);
    if (left.length === 1) return finish(state, "normal", [left[0]!.seat]);
    if (left.length === 0) {
      const fewest = Math.min(...played.map((player) => player.errors));
      const winners = played.filter((player) => player.errors === fewest).map((player) => player.seat);
      return finish(state, winners.length === 1 ? "normal" : "draw", winners);
    }
    deal(state, next(state, state.opener), ctx, events);
  }

  /** Opens the play once every standing seat has bid; true when it did. */
  function closeBids(state: CapoteState, events: CapoteEvent[]): boolean {
    if (standing(state).some((player) => player.bid === null)) return false;
    events.push({ type: "bids", bids: standing(state).map(({ seat, bid }) => ({ seat, tricks: bid! })) });
    state.phase = "play";
    // The opener leads, or whoever is next if they left while the others bid.
    state.leader = state.turn = playerOf(state, state.opener)!.out ? next(state, state.opener) : state.opener;
    return true;
  }

  /** Resolves the trick once every standing seat has played; the delay of what was shown, or null. */
  function closeTrick(state: CapoteState, ctx: RulesContext, events: CapoteEvent[]): number | null {
    if (state.trick.length < standing(state).length) return null;
    const winner = trickWinner(state);
    events.push({ type: "trick", winner });
    if (winner !== null) {
      playerOf(state, winner)!.taken += 1;
      state.leader = winner;
    }
    state.turn = state.leader;
    state.trick = [];
    if (standing(state).some((player) => player.cards.length > 0)) return TRICK_MS;
    endHand(state, ctx, events);
    return HAND_MS;
  }

  function toAct(state: CapoteState): Seat[] {
    if (state.phase === "over") return [];
    if (state.phase === "bid" && secret) {
      return standing(state).filter((player) => player.bid === null).map((player) => player.seat);
    }
    return [state.turn];
  }

  function legalIntents(state: CapoteState, seat: Seat): CapoteLegal | null {
    if (!toAct(state).includes(seat)) return null;
    if (state.phase === "play") return { bids: [], play: [...playerOf(state, seat)!.cards] };
    let bids = Array.from({ length: settings.handSize + 1 }, (_, tricks) => tricks);
    const others = standing(state).filter((player) => player.seat !== seat);
    if (!secret && others.every((player) => player.bid !== null)) {
      const sum = others.reduce((total, player) => total + player.bid!, 0);
      bids = bids.filter((tricks) => sum + tricks !== settings.handSize);
    }
    return { bids, play: [] };
  }

  /** Applies an intent already known to be legal. */
  function perform(previous: CapoteState, seat: Seat, intent: CapoteIntent, ctx: RulesContext): Step {
    const state = copy(previous);
    const events: CapoteEvent[] = [];
    const player = playerOf(state, seat)!;

    if (intent.type === "bid") {
      player.bid = intent.tricks;
      events.push({ type: "bid", seat, ...(!secret && { tricks: intent.tricks }) });
      if (closeBids(state, events)) return { state, events, newTurn: { delayMs: BIDS_MS } };
      // Secret bids are one turn for everyone: no new turn starts.
      if (secret) return { state, events };
      state.turn = next(state, seat);
      return { state, events, newTurn: { delayMs: 0 } };
    }

    player.cards = player.cards.filter((card) => card !== intent.card);
    state.trick.push({ seat, card: intent.card });
    events.push({ type: "play", seat, card: intent.card });
    const delayMs = closeTrick(state, ctx, events);
    if (delayMs === null) state.turn = next(state, seat);
    return { state, events, newTurn: { delayMs: delayMs ?? 0 } };
  }

  return {
    id: "capote",
    modes: [
      {
        id: "capote",
        minSeats: settings.minSeats,
        maxSeats: settings.maxSeats,
        teams: false,
        clock: { kind: "turn", turnMs: settings.turnMs },
      },
    ],

    init(setup, ctx) {
      const seats = [...setup.seats].sort((a, b) => a - b);
      const valid =
        setup.mode === "capote" &&
        seats.length >= settings.minSeats &&
        seats.length <= settings.maxSeats &&
        new Set(seats).size === seats.length &&
        seats.every((seat) => Number.isInteger(seat) && seat >= 0) &&
        (setup.first === undefined || seats.includes(setup.first));
      // The server builds the setup, so a bad one is a bug and not a player's intent.
      if (!valid) throw new Error("invalid capote setup");

      const opener = setup.first ?? seats[0]!;
      const state: CapoteState = {
        players: seats.map((seat) => ({ seat, cards: [], bid: null, taken: 0, errors: 0, out: false })),
        hand: 0,
        vira: "",
        opener,
        leader: opener,
        turn: opener,
        phase: "bid",
        trick: [],
        result: null,
      };
      const events: CapoteEvent[] = [];
      deal(state, opener, ctx, events);
      return { state, events };
    },

    apply(state, seat, raw, ctx) {
      const intent = parseIntent(raw);
      if (!intent) return { ok: false, error: "bad_intent" };
      if (state.result) return { ok: false, error: "illegal_move" };
      const legal = legalIntents(state, seat);
      if (!legal) return { ok: false, error: "not_your_turn" };
      const allowed = intent.type === "bid" ? legal.bids.includes(intent.tricks) : legal.play.includes(intent.card);
      if (!allowed) return { ok: false, error: "illegal_move" };
      return { ok: true, ...perform(state, seat, intent, ctx) };
    },

    legalIntents,

    publicView(state) {
      const shown = !secret || state.phase !== "bid";
      return {
        mode: "capote",
        hand: state.hand,
        vira: state.vira,
        manilha: manilhaOf(state.vira),
        bidding: settings.bidding,
        phase: state.phase,
        opener: state.opener,
        leader: state.leader,
        turn: state.phase === "over" || (state.phase === "bid" && secret) ? null : state.turn,
        limit: settings.errorLimit,
        trick: copy(state.trick),
        players: state.players.map(({ seat, cards, bid, taken, errors, out }) => ({
          seat,
          cards: cards.length,
          bidIn: bid !== null,
          bid: shown ? bid : null,
          taken,
          errors,
          out,
        })),
      };
    },

    seatView(state, seat) {
      const player = playerOf(state, seat);
      return { hand: [...(player?.cards ?? [])], bid: player?.bid ?? null };
    },

    toAct,

    timeout(state, seat, ctx) {
      if (!toAct(state).includes(seat)) return { state, events: [] };
      if (state.phase === "play") {
        const manilha = manilhaOf(state.vira);
        const cards = playerOf(state, seat)!.cards;
        const strengths = cards.map((card) => strength(card, manilha));
        return perform(state, seat, { type: "play", card: cards[strengths.indexOf(Math.min(...strengths))]! }, ctx);
      }
      // Time is up for everyone who had not bid, not only for the seat the server names.
      let step: Step = { state, events: [] };
      const events: CapoteEvent[] = [];
      for (const late of toAct(state)) {
        const { bids } = legalIntents(step.state, late)!;
        // The set bid, or the next one up when the sum forbids it, or else the highest still open.
        const tricks = bids.find((open) => open >= settings.timeoutBid) ?? bids[bids.length - 1]!;
        step = perform(step.state, late, { type: "bid", tricks }, ctx);
        events.push(...step.events);
      }
      return { ...step, events };
    },

    forfeit(previous, seat, ctx) {
      const gone = playerOf(previous, seat);
      if (previous.result || !gone || gone.out) return { state: previous, events: [] };
      const state = copy(previous);
      const events: CapoteEvent[] = [{ type: "out", seat }];
      const player = playerOf(state, seat)!;
      // Their cards are dropped unseen, and their bid and card on the table no longer count.
      player.out = true;
      player.cards = [];
      player.bid = null;
      state.trick = state.trick.filter((entry) => entry.seat !== seat);

      const left = standing(state);
      if (left.length === 1) {
        finish(state, "forfeit", [left[0]!.seat]);
        return { state, events };
      }
      if (state.phase === "bid") {
        if (closeBids(state, events)) return { state, events, newTurn: { delayMs: BIDS_MS } };
        if (!secret && state.turn === seat) state.turn = next(state, seat);
        return { state, events };
      }
      if (state.leader === seat) state.leader = state.trick[0]?.seat ?? next(state, seat);
      if (state.turn === seat) state.turn = next(state, seat);
      // With nothing on the table the leader is who plays.
      if (state.trick.length === 0) state.turn = state.leader;
      else {
        const delayMs = closeTrick(state, ctx, events);
        if (delayMs !== null) return { state, events, newTurn: { delayMs } };
      }
      return { state, events };
    },

    result: (state) => copy(state.result),
  };
}

export const rules = createRules();
