import type { GameRules, ModeSpec, RulesContext, Seat, Transition } from "@empirehub/shared-types";

import { COLOURS, colourOf, DECK, isNumber, isWild, pointsOf, shuffled, valueOf } from "./cards.ts";
import { parseIntent } from "./intent.ts";
import type {
  Card,
  DiscardEvent,
  DiscardIntent,
  DiscardLegal,
  DiscardPublicView,
  DiscardSeatView,
  DiscardState,
  Mode,
  Player,
} from "./types.ts";

type Step = Transition<DiscardState, DiscardEvent>;

const HAND = 7;
// What the table shows before the next one can act: the stages of godot/discard (`discard_table.gd`, `_stage`).
const PLAY_MS = 300;
const CARD_MS = 120; // each card drawn, one after the other
const MOVE_MS = 240; // the last one coming to rest
const SAY_MS = 750; // the words: cards to draw, skip, reverse, last card, out
const PASS_MS = 450;
const SHUFFLE_MS = 1_300; // the discards gathered and riffled back into the pile
const END_MS = 1_500; // every hand, after the winning card

function shownMs(events: DiscardEvent[]): number {
  // At the end only the winning card and the hands are shown: the hub's window comes right after.
  if (events.some((event) => event.type === "end")) {
    // A blocked match ends on a pass, with no card to show first.
    return (events.some((event) => event.type === "play") ? PLAY_MS : 0) + END_MS + MOVE_MS;
  }
  let ms = MOVE_MS;
  let forced = false;
  for (const event of events) {
    if (event.type === "play") ms += PLAY_MS;
    else if (event.type === "draw") ms += CARD_MS * event.count + (event.forced ? SAY_MS : MOVE_MS);
    else if (event.type === "pass") ms += PASS_MS;
    else if (event.type === "shuffle") ms += SHUFFLE_MS;
    else if (event.type !== "skip" || !forced) ms += SAY_MS; // the cards to draw already said who is skipped
    forced = event.type === "draw" && event.forced === true;
  }
  return ms;
}

const modes: readonly (ModeSpec & { id: Mode })[] = [
  { id: "descarte", minSeats: 2, maxSeats: 4, teams: false, clock: { kind: "turn", turnMs: 45_000 } },
];

// State is plain JSON by contract, so this is a full copy.
const copy = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T;

const playerAt = (state: DiscardState, seat: Seat): Player | undefined =>
  state.players.find((player) => player.seat === seat);
const active = (state: DiscardState): Player[] => state.players.filter((player) => !player.out);
const top = (state: DiscardState): Card => state.discards[state.discards.length - 1]!;

/** The seat after this one, in the direction of play, among those still in. */
function after(state: DiscardState, seat: Seat): Seat {
  const seats = active(state).map((player) => player.seat);
  if (state.direction === -1) seats.reverse();
  return seats.find((other) => (other - seat) * state.direction > 0) ?? seats[0]!;
}

const fits = (state: DiscardState, card: Card): boolean =>
  isWild(card) || colourOf(card) === state.colour || valueOf(card) === valueOf(top(state));

/** Nothing to draw and nothing to shuffle back, before the seat in turn has drawn. */
const isDry = (state: DiscardState): boolean =>
  state.drawn === null && state.pile.length === 0 && state.discards.length === 1;

function legalIntents(state: DiscardState, seat: Seat): DiscardLegal | null {
  const player = playerAt(state, seat);
  if (state.result || state.turn !== seat || !player) return null;
  const drawn = state.drawn !== null;
  // After drawing, only that card may still be played.
  const candidates = drawn ? [state.drawn!] : player.hand;
  const play = [...new Set(candidates.filter((card) => fits(state, card)))];
  if (isDry(state)) return { play, draw: false, pass: play.length === 0 };
  return { play, draw: !drawn, pass: drawn };
}

/** Takes up to `count` cards into the hand, shuffling the discards back when the pile ends. Mutates the working copy. */
function take(state: DiscardState, player: Player, count: number, ctx: RulesContext, events: DiscardEvent[]): Card[] {
  const taken: Card[] = [];
  while (taken.length < count) {
    if (state.pile.length === 0) {
      if (state.discards.length === 1) break;
      state.pile = shuffled(state.discards.slice(0, -1), ctx);
      state.discards = [top(state)];
      events.push({ type: "shuffle", pile: state.pile.length });
    }
    taken.push(state.pile.pop()!);
  }
  player.hand.push(...taken);
  return taken;
}

/** Hands the turn on. */
function pass(state: DiscardState, to: Seat, events: DiscardEvent[]): Step {
  state.turn = to;
  state.drawn = null;
  return { state, events, newTurn: { delayMs: shownMs(events) } };
}

/** Several `winners` are a tie among them. */
function finish(state: DiscardState, winners: Seat[], reason: "normal" | "blocked", events: DiscardEvent[]): Step {
  state.drawn = null;
  const [winner] = winners;
  const tied = winners.length > 1;
  state.result = {
    reason,
    seats: state.players.map((player) => ({
      seat: player.seat,
      outcome: !winners.includes(player.seat) ? "loss" : tied ? "draw" : "win",
      score: player.left ?? player.hand.length,
    })),
  };
  events.push({ type: "end", ...(!tied && { winner }), hands: active(state).map(({ seat, hand }) => ({ seat, cards: [...hand] })) });
  // Also with no next turn: the room counts the next game of a series from it.
  return { state, events, newTurn: { delayMs: shownMs(events) } };
}

/** Everyone passed with nothing to draw: fewest cards wins, then fewest points in hand. */
function block(state: DiscardState, events: DiscardEvent[]): Step {
  const weight = ({ hand }: Player): number => hand.reduce((sum, card) => sum + pointsOf(card), 0);
  const ranked = active(state).sort((a, b) => a.hand.length - b.hand.length || weight(a) - weight(b));
  const best = ranked[0]!;
  const winners = ranked.filter((player) => player.hand.length === best.hand.length && weight(player) === weight(best));
  return finish(state, winners.map((player) => player.seat), "blocked", events);
}

function play(state: DiscardState, player: Player, card: Card, colour: number | undefined, ctx: RulesContext): Step {
  const events: DiscardEvent[] = [];
  const { seat } = player;
  player.hand.splice(player.hand.indexOf(card), 1);
  state.discards.push(card);
  state.colour = colourOf(card) ?? (colour as DiscardState["colour"]);
  events.push({ type: "play", seat, card, colour: state.colour });
  if (player.hand.length === 1) events.push({ type: "last_card", seat });

  let next = after(state, seat);
  const value = valueOf(card);
  let skips = value === "skip";
  if (value === "reverse") {
    state.direction = state.direction === 1 ? -1 : 1;
    events.push({ type: "reverse", direction: state.direction });
    // With two there is nobody to turn to: the other one loses the turn.
    if (active(state).length === 2) skips = true;
    else next = after(state, seat);
  }
  if (value === "draw2" || value === "wild4") {
    const count = take(state, playerAt(state, next)!, value === "draw2" ? 2 : 4, ctx, events).length;
    events.push({ type: "draw", seat: next, count, forced: true });
    skips = true;
  }
  if (skips) {
    events.push({ type: "skip", seat: next });
    next = after(state, next);
  }
  // The effect of the last card still counts: it is in the hands that are scored.
  return player.hand.length === 0 ? finish(state, [seat], "normal", events) : pass(state, next, events);
}

/** Applies an intent already known to be legal. */
function perform(previous: DiscardState, seat: Seat, intent: DiscardIntent, ctx: RulesContext): Step {
  const state = copy(previous);
  const player = playerAt(state, seat)!;
  const events: DiscardEvent[] = [];
  if (intent.type === "pass") {
    events.push({ type: "pass", seat });
    if (isDry(state)) {
      state.dryPasses = (state.dryPasses ?? 0) + 1;
      if (state.dryPasses >= active(state).length) return block(state, events);
    }
    return pass(state, after(state, seat), events);
  }
  delete state.dryPasses;
  if (intent.type === "play") return play(state, player, intent.card, intent.colour, ctx);
  // Draw is only legal with a card to take.
  state.drawn = take(state, player, 1, ctx, events)[0]!;
  events.push({ type: "draw", seat, count: 1 });
  return { state, events };
}

export const rules: GameRules<DiscardState, DiscardPublicView, DiscardSeatView, DiscardEvent, DiscardLegal> = {
  id: "discard",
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
      (setup.first === undefined || seats.includes(setup.first));
    // The server builds the setup, so a bad one is a bug and not a player's intent.
    if (!mode || !validSeats) throw new Error("invalid discard setup");

    const pile = shuffled(DECK, ctx);
    const players = seats.map((seat) => ({ seat, hand: pile.splice(-HAND), out: false }));
    // The first number turned up opens; what comes before it goes under the pile.
    let opening = pile.pop()!;
    while (!isNumber(opening)) {
      pile.unshift(opening);
      opening = pile.pop()!;
    }
    const first = setup.first ?? seats[ctx.randomInt(seats.length)]!;
    const state: DiscardState = {
      mode: mode.id,
      players,
      pile,
      discards: [opening],
      colour: colourOf(opening)!,
      turn: first,
      direction: 1,
      drawn: null,
      result: null,
    };
    return { state, events: [{ type: "deal", top: opening, first }] };
  },

  apply(state, seat, raw, ctx) {
    const intent = parseIntent(raw);
    if (!intent) return { ok: false, error: "bad_intent" };
    if (state.result) return { ok: false, error: "illegal_move" };
    const legal = legalIntents(state, seat);
    if (!legal) return { ok: false, error: "not_your_turn" };
    const allowed = intent.type === "play" ? legal.play.includes(intent.card) : legal[intent.type];
    if (!allowed) return { ok: false, error: "illegal_move" };
    return { ok: true, ...perform(state, seat, intent, ctx) };
  },

  legalIntents,

  publicView(state) {
    const { mode, turn, direction, colour, pile, drawn, players } = state;
    return {
      mode,
      turn,
      direction,
      top: top(state),
      colour,
      pile: pile.length,
      drawn: drawn !== null,
      players: players.map(({ seat, hand, out }) => ({ seat, cards: hand.length, out })),
    };
  },

  seatView(state, seat) {
    return { hand: [...(playerAt(state, seat)?.hand ?? [])], drawn: state.turn === seat ? state.drawn : null };
  },

  toAct: (state) => (state.result ? [] : [state.turn]),

  timeout(state, seat, ctx) {
    const legal = legalIntents(state, seat);
    if (!legal) return { state, events: [] };
    if (legal.pass) return perform(state, seat, { type: "pass" }, ctx);
    if (!legal.draw) {
      // Dry with a card that fits: it has to be played. A wild names the colour held most.
      const card = legal.play.find((option) => !isWild(option)) ?? legal.play[0]!;
      const { hand } = playerAt(state, seat)!;
      const held = (colour: number): number => hand.filter((other) => colourOf(other) === colour).length;
      const colour = COLOURS.reduce((best, next) => (held(next) > held(best) ? next : best));
      return perform(state, seat, { type: "play", card, ...(isWild(card) && { colour }) }, ctx);
    }
    // Draws and passes, in one transition.
    const drawn = perform(state, seat, { type: "draw" }, ctx);
    const passed = perform(drawn.state, seat, { type: "pass" }, ctx);
    const events = [...drawn.events, ...passed.events];
    return { ...passed, events, newTurn: { delayMs: shownMs(events) } };
  },

  forfeit(previous, seat, ctx) {
    const leaver = playerAt(previous, seat);
    if (previous.result || !leaver || leaver.out) return { state: previous, events: [] };

    const state = copy(previous);
    const player = playerAt(state, seat)!;
    const events: DiscardEvent[] = [{ type: "eliminated", seat }];
    player.out = true;
    delete state.dryPasses; // their cards go back to the pile
    player.left = player.hand.length;
    const remaining = active(state);
    if (remaining.length === 1) {
      // No `end` event: nothing of an abandoned match is revealed.
      state.drawn = null;
      state.result = {
        reason: "forfeit",
        seats: state.players.map((other) => ({
          seat: other.seat,
          outcome: other.out ? "loss" : "win",
          score: other.left ?? other.hand.length,
        })),
      };
      player.hand = [];
      return { state, events, newTurn: { delayMs: 0 } }; // nothing to watch: no `end`
    }
    // Shuffled, so that whoever left does not know the order of the cards they will see come back.
    state.pile.unshift(...shuffled(player.hand, ctx));
    player.hand = [];
    return state.turn === seat ? pass(state, after(state, seat), events) : { state, events };
  },

  result: (state) => copy(state.result),
};
