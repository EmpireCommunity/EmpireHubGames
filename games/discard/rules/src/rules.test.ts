import type { RulesContext } from "@empirehub/shared-types";
import { describe, expect, it } from "vitest";

import { DECK } from "./cards.ts";
import { rules } from "./rules.ts";
import type { Card, DiscardEvent, DiscardIntent, DiscardState } from "./types.ts";

const ctx: RulesContext = { randomInt: () => 0 };

/** A small seeded generator (mulberry32), so that a failing match can be replayed. */
function seeded(seed: number): RulesContext {
  let value = seed >>> 0;
  return {
    randomInt(maxExclusive) {
      value = (value + 0x6d2b79f5) >>> 0;
      let mixed = Math.imul(value ^ (value >>> 15), 1 | value);
      mixed ^= mixed + Math.imul(mixed ^ (mixed >>> 7), 61 | mixed);
      return ((mixed ^ (mixed >>> 14)) >>> 0) % maxExclusive;
    },
  };
}

/** Frozen so that any mutation of an input state throws. */
function freeze<T>(value: T): T {
  if (typeof value === "object" && value !== null) Object.values(value).forEach(freeze);
  return Object.freeze(value);
}

const words = (cards: string): Card[] => (cards === "" ? [] : cards.split(" "));

/** A hand-made position: one hand per seat, red-ish 0-5 on top, seat 0 to play. */
function position(hands: string[], overrides: Partial<DiscardState> = {}): DiscardState {
  return freeze({
    mode: "descarte",
    players: hands.map((hand, seat) => ({ seat, hand: words(hand), out: false })),
    pile: words("3-1 3-2 3-3 3-4 3-6 3-7"),
    discards: ["0-5"],
    colour: 0,
    turn: 0,
    direction: 1,
    drawn: null,
    result: null,
    ...overrides,
  });
}

function act(state: DiscardState, intent: DiscardIntent, seat = state.turn) {
  const applied = rules.apply(state, seat, intent, ctx);
  if (!applied.ok) throw new Error(`${JSON.stringify(intent)}: ${applied.error}`);
  return applied;
}
const playCard = (state: DiscardState, card: Card, colour?: 0 | 1 | 2 | 3) =>
  act(state, { type: "play", card, ...(colour !== undefined && { colour }) });
const types = (events: DiscardEvent[]) => events.map((event) => event.type);
const handOf = (state: DiscardState, seat: number) => rules.seatView(state, seat).hand;

describe("deck and deal", () => {
  it("has 108 cards in the counts of the contract", () => {
    const count = (test: (card: Card) => boolean) => DECK.filter(test).length;
    expect(DECK).toHaveLength(108);
    expect(count((card) => card === "1-0")).toBe(1);
    expect(count((card) => card === "1-7")).toBe(2);
    expect(count((card) => card === "2-draw2")).toBe(2);
    expect([count((card) => card === "wild"), count((card) => card === "wild4")]).toEqual([4, 4]);
  });

  it("has one mode with a 45 s turn", () => {
    expect(rules.modes).toEqual([
      { id: "descarte", minSeats: 2, maxSeats: 4, teams: false, clock: { kind: "turn", turnMs: 45_000 } },
    ]);
  });

  it.each([2, 3, 4])("deals seven each to %i and opens with a number, losing no card", (players) => {
    for (let seed = 1; seed <= 50; seed++) {
      const seats = [0, 1, 2, 3].slice(0, players);
      const { state, events } = rules.init({ mode: "descarte", seats }, seeded(seed));
      const view = rules.publicView(state);
      expect(view.players.map((player) => player.cards)).toEqual(seats.map(() => 7));
      expect(view.top).toMatch(/^[0-3]-\d$/);
      expect(view.colour).toBe(Number(view.top[0]));
      expect(events).toEqual([{ type: "deal", top: view.top, first: view.turn }]);
      expect([...state.pile, ...state.discards, ...seats.flatMap((seat) => handOf(state, seat))].sort()).toEqual(
        [...DECK].sort(),
      );
    }
  });

  it("lets `first` open", () => {
    expect(rules.init({ mode: "descarte", seats: [0, 1, 2], first: 2 }, ctx).state.turn).toBe(2);
  });

  it.each([
    ["an unknown mode", { mode: "outro", seats: [0, 1] }],
    ["one seat", { mode: "descarte", seats: [0] }],
    ["five seats", { mode: "descarte", seats: [0, 1, 2, 3, 4] }],
    ["the same seat twice", { mode: "descarte", seats: [1, 1] }],
    ["a `first` that is not seated", { mode: "descarte", seats: [0, 1], first: 2 }],
  ])("refuses %s", (_name, setup) => {
    expect(() => rules.init(setup, ctx)).toThrow("invalid discard setup");
  });
});

describe("what may be played", () => {
  it("is the colour in force, the value on top or a wild, each listed once", () => {
    const state = position(["0-1 0-1 2-5 2-6 wild wild4", "1-1"]);
    expect(rules.legalIntents(state, 0)).toEqual({ play: ["0-1", "2-5", "wild", "wild4"], draw: true, pass: false });
    expect(rules.legalIntents(state, 1)).toBeNull();
  });

  it("follows the colour named by a wild, not the card under it", () => {
    const after = playCard(position(["wild 0-9", "0-1 2-2"]), "wild", 2);
    expect(after.events[0]).toEqual({ type: "play", seat: 0, card: "wild", colour: 2 });
    expect(rules.publicView(after.state)).toMatchObject({ top: "wild", colour: 2 });
    expect(rules.legalIntents(after.state, 1)?.play).toEqual(["2-2"]);
  });

  it.each([
    null,
    "draw",
    [],
    {},
    { type: "draw", card: "0-1" },
    { type: "pass", extra: 1 },
    { type: "play" },
    { type: "play", card: "9-9" },
    { type: "play", card: "0-1", colour: 0 },
    { type: "play", card: "wild" },
    { type: "play", card: "wild", colour: 4 },
    { type: "play", card: "wild", colour: 1.5 },
    { type: "play", card: "wild", colour: "1" },
    { type: "play", card: "wild", colour: NaN },
  ])("answers bad_intent to %j", (intent) => {
    expect(rules.apply(position(["0-1 wild", "1-1"]), 0, intent, ctx)).toEqual({ ok: false, error: "bad_intent" });
  });

  it.each([
    ["a card that does not fit", { type: "play", card: "2-6" }],
    ["a card not held", { type: "play", card: "0-9" }],
    ["a pass before drawing", { type: "pass" }],
  ])("refuses %s", (_name, intent) => {
    const state = position(["0-1 2-6", "1-1"]);
    expect(rules.apply(state, 0, intent, ctx)).toEqual({ ok: false, error: "illegal_move" });
  });

  it("refuses a move out of turn", () => {
    expect(rules.apply(position(["0-1", "0-2"]), 1, { type: "draw" }, ctx)).toEqual({ ok: false, error: "not_your_turn" });
  });
});

describe("drawing", () => {
  it("lets only the card drawn be played, or passed", () => {
    const state = position(["0-1 2-6", "1-1"], { pile: ["3-5"] });
    const drew = act(state, { type: "draw" });
    expect(drew.events).toEqual([{ type: "draw", seat: 0, count: 1 }]);
    expect(drew.newTurn).toBeUndefined();
    expect(rules.publicView(drew.state).drawn).toBe(true);
    expect(rules.seatView(drew.state, 0).drawn).toBe("3-5");
    expect(rules.seatView(drew.state, 1).drawn).toBeNull();
    expect(rules.legalIntents(drew.state, 0)).toEqual({ play: ["3-5"], draw: false, pass: true });
    expect(rules.apply(drew.state, 0, { type: "play", card: "0-1" }, ctx)).toEqual({ ok: false, error: "illegal_move" });
    expect(rules.apply(drew.state, 0, { type: "draw" }, ctx)).toEqual({ ok: false, error: "illegal_move" });
    const passed = act(drew.state, { type: "pass" });
    expect(passed.events).toEqual([{ type: "pass", seat: 0 }]);
    expect(passed.state).toMatchObject({ turn: 1, drawn: null });
    expect(playCard(drew.state, "3-5").state.turn).toBe(1);
  });

  it("shuffles the discards but the top one when the pile ends", () => {
    const state = position(["2-6", "1-1"], { pile: [], discards: ["1-4", "wild", "0-5"] });
    const after = act(state, { type: "draw" });
    expect(after.events).toEqual([
      { type: "shuffle", pile: 2 },
      { type: "draw", seat: 0, count: 1 },
    ]);
    expect(after.state.discards).toEqual(["0-5"]);
    expect([...after.state.pile, after.state.drawn].sort()).toEqual(["1-4", "wild"]);
  });

  it("draws what there is when two or four are more than that", () => {
    // One in the pile, and the card under the wild comes back: two, not four.
    const after = playCard(position(["wild4 2-6", "1-1"], { pile: ["3-1"] }), "wild4", 1);
    expect(after.events).toContainEqual({ type: "draw", seat: 1, count: 2, forced: true });
    expect(handOf(after.state, 1)).toEqual(["1-1", "3-1", "0-5"]);
  });
});

describe("nothing left to draw or to shuffle", () => {
  const dry = (hands: string[], overrides: Partial<DiscardState> = {}) => position(hands, { pile: [], ...overrides });
  const pass: DiscardIntent = { type: "pass" };
  const passAll = (state: DiscardState) => {
    let step = act(state, pass);
    while (!rules.result(step.state)) step = act(step.state, pass);
    return step;
  };
  const standing = (state: DiscardState) =>
    rules.result(state)?.seats.map((entry) => [entry.outcome, entry.score]);

  it.each([
    ["a coloured card that fits", "0-1 2-6", ["0-1"], false],
    ["only a wild", "2-6 wild", ["wild"], false],
    ["nothing that fits", "2-6 3-7", [], true],
  ])("allows no draw, and a pass only without a card to play: %s", (_name, hand, play, passes) => {
    const state = dry([hand, "1-1"]);
    expect(rules.legalIntents(state, 0)).toEqual({ play, draw: false, pass: passes });
    expect(rules.apply(state, 0, { type: "draw" }, ctx)).toEqual({ ok: false, error: "illegal_move" });
  });

  it("still lets whoever drew the last card pass", () => {
    const drew = act(position(["2-6", "1-1"], { pile: ["0-1"] }), { type: "draw" }).state;
    expect(rules.legalIntents(drew, 0)).toEqual({ play: ["0-1"], draw: false, pass: true });
    expect(rules.result(act(drew, pass).state)).toBeNull();
  });

  it("ends when everyone passes in a row, and the fewest cards win", () => {
    const first = act(dry(["2-6 2-7", "1-1", "1-2 1-3"]), pass);
    const second = act(first.state, pass);
    expect(rules.result(second.state)).toBeNull();
    const last = act(second.state, pass);
    expect(rules.result(last.state)?.reason).toBe("blocked");
    expect(standing(last.state)).toEqual([["loss", 2], ["win", 1], ["loss", 2]]);
    expect(types(last.events)).toEqual(["pass", "end"]);
    expect(last.events.at(-1)).toMatchObject({ winner: 1, hands: [{ seat: 0 }, { seat: 1 }, { seat: 2 }] });
    expect(rules.toAct(last.state)).toEqual([]);
    // Nothing was played, so only the hands are on show.
    expect(last.newTurn).toEqual({ delayMs: 1_740 });
  });

  it.each([
    ["a number is its face, under an action's 20", "2-9", "3-skip"],
    ["a reverse and a one, under a nine and a draw2", "2-reverse 2-1", "3-9 3-draw2"],
  ])("breaks equal counts by points: %s", (_name, mine, theirs) => {
    const { state } = passAll(dry([mine, theirs]));
    expect(rules.result(state)?.seats.map((entry) => entry.outcome)).toEqual(["win", "loss"]);
  });

  it("is a tie among those equal in cards and points, with no winner named", () => {
    const after = passAll(dry(["2-6", "3-6", "1-7"]));
    expect(rules.result(after.state)?.reason).toBe("blocked");
    expect(standing(after.state)).toEqual([["draw", 1], ["draw", 1], ["loss", 1]]);
    expect(after.events.at(-1)).not.toHaveProperty("winner");
  });

  it("starts the count again after a play, which leaves a card to shuffle back", () => {
    const passed = act(dry(["2-6", "1-5 3-7", "1-2"]), pass).state;
    const { state } = playCard(passed, "1-5");
    expect(state.dryPasses).toBeUndefined();
    expect(rules.legalIntents(state, 2)?.draw).toBe(true);
  });

  it("starts the count again after someone leaves, whose cards refill the pile", () => {
    const passed = act(dry(["2-6", "1-1", "1-2"]), pass).state;
    const left = rules.forfeit(passed, 2, ctx).state;
    expect(rules.legalIntents(left, 1)?.draw).toBe(true);
    expect(left.dryPasses).toBeUndefined();
  });

  it.each([
    ["the first coloured card that fits", "wild 2-5 0-1", "2-5", 2],
    ["the wild, naming the colour held most", "1-1 wild 2-6 2-7", "wild", 2],
    ["the lower colour of two held as often", "wild 3-6 1-1", "wild", 1],
    ["colour 0 with no coloured card", "wild4 wild", "wild4", 0],
  ])("plays at the end of the time %s", (_name, hand, card, colour) => {
    const after = rules.timeout(dry([hand, "1-2"]), 0, ctx);
    expect(after.events[0]).toEqual({ type: "play", seat: 0, card, colour });
  });

  it("passes at the end of the time with nothing that fits, and that pass counts", () => {
    const one = rules.timeout(dry(["2-6", "1-1 1-2"]), 0, ctx);
    expect(one.events).toEqual([{ type: "pass", seat: 0 }]);
    expect(rules.result(rules.timeout(one.state, 1, ctx).state)?.reason).toBe("blocked");
  });
});

describe("effects", () => {
  const four = (card: string) => position([`${card} 2-6`, "1-1", "1-2", "1-3"]);

  it("skips the next one", () => {
    const after = playCard(four("0-skip"), "0-skip");
    expect(after.events).toContainEqual({ type: "skip", seat: 1 });
    expect(after.state.turn).toBe(2);
  });

  it("reverses the direction, and it stays reversed", () => {
    const after = playCard(four("0-reverse"), "0-reverse");
    expect(after.events).toContainEqual({ type: "reverse", direction: -1 });
    expect(after.state.turn).toBe(3);
    expect(act(after.state, { type: "draw" }).state.turn).toBe(3);
    expect(rules.timeout(after.state, 3, ctx).state.turn).toBe(2);
  });

  it.each([
    ["0-skip", ["play", "last_card", "skip"]],
    ["0-reverse", ["play", "last_card", "reverse", "skip"]],
  ])("gives the turn back with two players after %s, with a new clock", (card, events) => {
    const after = playCard(position([`${card} 2-6`, "1-1"]), card);
    expect(types(after.events)).toEqual(events);
    expect(after.state.turn).toBe(0);
    expect(after.newTurn?.delayMs).toBeGreaterThan(0);
  });

  it.each([
    ["0-draw2", undefined, 2],
    ["wild4", 3, 4],
  ] as const)("makes the next one draw and lose the turn after %s", (card, colour, count) => {
    const after = playCard(four(card), card, colour);
    expect(after.events).toContainEqual({ type: "draw", seat: 1, count, forced: true });
    expect(after.events).toContainEqual({ type: "skip", seat: 1 });
    expect(handOf(after.state, 1)).toHaveLength(1 + count);
    expect(after.state.turn).toBe(2);
  });

  it("does not stack: the one who drew two had no turn to answer", () => {
    const after = playCard(position(["0-draw2 2-6", "1-draw2"]), "0-draw2");
    expect(rules.legalIntents(after.state, 1)).toBeNull();
  });

  // What the table shows: the card (300), each thing said (750), cards drawn (120 each) and the rest (240).
  it.each([
    ["a plain card", ["0-1 2-6 2-7", "1-1", "1-2"], "0-1", 540],
    ["a reverse, a skip and the last card with two", ["0-reverse 2-6", "1-1"], "0-reverse", 2_790],
    ["two cards to draw, which say who is skipped", ["0-draw2 2-6 2-7", "1-1", "1-2"], "0-draw2", 1_530],
  ])("leaves the next turn until %s is shown", (_case, hands, card, delayMs) => {
    expect(playCard(position(hands), card).newTurn).toEqual({ delayMs });
  });

  it("announces the last card", () => {
    expect(playCard(position(["0-1 2-6", "1-1"]), "0-1").events).toContainEqual({ type: "last_card", seat: 0 });
    expect(types(playCard(position(["0-1 2-6 2-7", "1-1"]), "0-1").events)).toEqual(["play"]);
  });
});

describe("the end", () => {
  it("goes to the first without cards, with the hands shown and counted", () => {
    const after = playCard(position(["0-1", "1-1 1-2", "1-3"]), "0-1");
    expect(after.events.at(-1)).toEqual({
      type: "end",
      winner: 0,
      hands: [
        { seat: 0, cards: [] },
        { seat: 1, cards: ["1-1", "1-2"] },
        { seat: 2, cards: ["1-3"] },
      ],
    });
    expect(rules.result(after.state)).toEqual({
      reason: "normal",
      seats: [
        { seat: 0, outcome: "win", score: 0 },
        { seat: 1, outcome: "loss", score: 2 },
        { seat: 2, outcome: "loss", score: 1 },
      ],
    });
    expect(rules.toAct(after.state)).toEqual([]);
    expect(rules.legalIntents(after.state, 1)).toBeNull();
    expect(rules.apply(after.state, 1, { type: "draw" }, ctx)).toEqual({ ok: false, error: "illegal_move" });
    // The room counts the next game of a series and the update notice from it.
    expect(after.newTurn).toEqual({ delayMs: 2_040 });
  });

  it("counts for the next one the four of a last wild4", () => {
    const after = playCard(position(["wild4", "1-1"]), "wild4", 1);
    expect(after.state.result?.seats.map((entry) => [entry.outcome, entry.score])).toEqual([["win", 0], ["loss", 5]]);
  });

  it("keeps who left as a loser with the cards they held, out of the hands shown", () => {
    const left = rules.forfeit(position(["0-1", "1-1", "1-2 1-3 1-4"]), 2, ctx).state;
    const after = playCard(left, "0-1");
    expect(after.state.result?.seats.map((entry) => [entry.outcome, entry.score])).toEqual([["win", 0], ["loss", 1], ["loss", 3]]);
    expect(after.events.at(-1)).toMatchObject({ type: "end", hands: [{ seat: 0 }, { seat: 1 }] });
    // Leaving after the end changes nothing.
    expect(rules.forfeit(after.state, 1, ctx).state).toBe(after.state);
  });

  it("counts what the last card made the next one draw", () => {
    const after = playCard(position(["0-draw2", "1-1"]), "0-draw2");
    expect(rules.result(after.state)?.seats[1]?.score).toBe(3);
  });
});

describe("timeout", () => {
  it("draws and passes in one step, without playing", () => {
    const state = position(["0-1", "1-1"]);
    const after = rules.timeout(state, 0, ctx);
    expect(types(after.events)).toEqual(["draw", "pass"]);
    expect(handOf(after.state, 0)).toHaveLength(2);
    expect(after.state).toMatchObject({ turn: 1, drawn: null });
  });

  it("reshuffles on the way, and the next one waits for it", () => {
    const state = position(["0-1", "1-1"], { pile: [], discards: ["1-4", "wild", "0-5"] });
    const after = rules.timeout(state, 0, ctx);
    expect(types(after.events)).toEqual(["shuffle", "draw", "pass"]);
    expect(after.state.drawn).toBeNull();
    expect(after.newTurn?.delayMs).toBe(1_800);
  });

  it("does not play the card it draws, even one that fits", () => {
    const after = rules.timeout(position(["1-1", "1-2"], { pile: ["0-9"] }), 0, ctx);
    expect(handOf(after.state, 0)).toEqual(["1-1", "0-9"]);
    expect(rules.publicView(after.state).top).toBe("0-5");
  });

  it("only passes after a draw, and ignores a seat that is not in turn", () => {
    const drew = act(position(["0-1", "1-1"]), { type: "draw" }).state;
    expect(types(rules.timeout(drew, 0, ctx).events)).toEqual(["pass"]);
    expect(rules.timeout(drew, 1, ctx)).toEqual({ state: drew, events: [] });
  });
});

describe("leaving", () => {
  it("puts the hand under the pile and goes on", () => {
    const state = position(["0-1 0-2", "1-1", "1-2"], { drawn: "0-2" });
    const after = rules.forfeit(state, 0, ctx);
    expect(after.events).toEqual([{ type: "eliminated", seat: 0 }]);
    expect(after.state.pile.slice(0, 2).sort()).toEqual(["0-1", "0-2"]);
    expect(after.state).toMatchObject({ turn: 1, drawn: null });
    expect(rules.publicView(after.state).players[0]).toEqual({ seat: 0, cards: 0, out: true });
    // The seat that left is passed over from then on.
    expect(rules.timeout(rules.timeout(after.state, 1, ctx).state, 2, ctx).state.turn).toBe(1);
    expect(rules.forfeit(after.state, 0, ctx)).toEqual({ state: after.state, events: [] });
  });

  it("shuffles that hand, so its order under the pile is not the one the leaver saw", () => {
    const after = rules.forfeit(position(["1-1 2-2 3-3", "1-2", "1-3"], { pile: [] }), 0, ctx);
    // What the shuffle gives when every draw of the generator is 0.
    expect(after.state.pile).toEqual(["2-2", "3-3", "1-1"]);
  });

  it("passes the turn against the direction when the seat in turn leaves a reversed table", () => {
    const state = position(["0-1", "1-1", "1-2", "1-3"], { turn: 2, direction: -1 });
    expect(rules.forfeit(state, 2, ctx).state.turn).toBe(1);
  });

  it("keeps the turn when another one leaves", () => {
    expect(rules.forfeit(position(["0-1", "1-1", "1-2"]), 2, ctx).state.turn).toBe(0);
  });

  it("skips the other one with a reverse once only two are left", () => {
    const two = rules.forfeit(position(["0-reverse 1-1", "1-2", "1-3"]), 2, ctx).state;
    const after = playCard(two, "0-reverse");
    expect(after.events).toContainEqual({ type: "skip", seat: 1 });
    expect(after.state.turn).toBe(0);
  });

  it("counts past who left, against the direction too", () => {
    const state = position(["1-1", "1-2", "1-3", "0-draw2 1-4"], { turn: 3, direction: -1 });
    const after = playCard(rules.forfeit(state, 2, ctx).state, "0-draw2");
    expect(after.events).toContainEqual({ type: "draw", seat: 1, count: 2, forced: true });
    expect(after.state.turn).toBe(0);
  });

  it("keeps the card drawn playable when another one leaves", () => {
    const drew = act(position(["1-1", "1-2", "1-3"], { pile: ["0-9"] }), { type: "draw" }).state;
    const after = rules.forfeit(drew, 2, ctx).state;
    expect(rules.legalIntents(after, 0)).toEqual({ play: ["0-9"], draw: false, pass: true });
  });

  it("leaves one winner, with every score kept, when two leave one by one", () => {
    const first = rules.forfeit(position(["0-1 0-2", "1-1", "1-2 1-3 1-4"]), 0, ctx).state;
    const state = rules.forfeit(first, 1, ctx).state;
    expect(rules.result(state)).toEqual({
      reason: "forfeit",
      seats: [
        { seat: 0, outcome: "loss", score: 2 },
        { seat: 1, outcome: "loss", score: 1 },
        { seat: 2, outcome: "win", score: state.players[2]!.hand.length },
      ],
    });
  });

  it("leaves the last one as winner, showing no hand", () => {
    const after = rules.forfeit(position(["0-1 0-2", "1-1"]), 0, ctx);
    expect(after.events).toEqual([{ type: "eliminated", seat: 0 }]);
    expect(after.newTurn).toEqual({ delayMs: 0 });
    expect(rules.result(after.state)).toEqual({
      reason: "forfeit",
      seats: [
        { seat: 0, outcome: "loss", score: 2 },
        { seat: 1, outcome: "win", score: 1 },
      ],
    });
  });
});

describe("random matches", () => {
  // While the match runs only the card on top is named: in the view, in the deal and in the play that put it there.
  // Those fields are checked and set aside; nothing else may name any card, the same one included.
  const hidden = (state: DiscardState, events: DiscardEvent[]) => {
    const onTop = state.discards.at(-1);
    const { top, ...view } = rules.publicView(state);
    expect(top).toBe(onTop);
    const rest = events.map((event) => {
      if (event.type === "play") {
        const { card, ...other } = event;
        expect(card).toBe(onTop);
        return other;
      }
      if (event.type === "deal") {
        const { top: opening, ...other } = event;
        expect(opening).toBe(onTop);
        return other;
      }
      return event.type === "end" ? null : event;
    });
    return JSON.stringify([view, rest]).match(/"([0-3]-\w+|wild4?)"/g);
  };

  it("end by the rules, keep all the cards and never show a hidden one", () => {
    let shuffles = 0;
    let forfeits = 0;
    for (let seed = 1; seed <= 400; seed++) {
      const random = seeded(seed);
      const seats = [0, 1, 2, 3].slice(0, 2 + (seed % 3));
      let { state, events } = rules.init({ mode: "descarte", seats }, random);
      let steps = 0;
      for (;;) {
        expect(hidden(state, events)).toBeNull();
        const reason = rules.result(state)?.reason;
        expect(events.some((event) => event.type === "end")).toBe(reason === "normal" || reason === "blocked");
        const held = state.players.flatMap((player) => player.hand);
        if (rules.result(state)?.reason !== "forfeit") {
          expect(held.length + state.pile.length + state.discards.length).toBe(108);
        }
        expect(JSON.parse(JSON.stringify(state))).toEqual(state);
        shuffles += events.filter((event) => event.type === "shuffle").length;
        if (rules.result(state)) break;
        expect(++steps).toBeLessThan(5000);

        const [seat] = rules.toAct(state);
        const roll = random.randomInt(100);
        if (roll === 0) {
          ({ state, events } = rules.forfeit(state, seats[random.randomInt(seats.length)]!, random));
          forfeits++;
        } else if (roll < 8) {
          ({ state, events } = rules.timeout(state, seat!, random));
        } else {
          const legal = rules.legalIntents(state, seat!)!;
          const card = legal.play[random.randomInt(legal.play.length || 1)];
          const intent: DiscardIntent =
            card !== undefined && roll < 80
              ? { type: "play", card, ...(card.startsWith("wild") && { colour: random.randomInt(4) as 0 }) }
              : { type: legal.draw ? "draw" : "pass" };
          const applied = rules.apply(state, seat!, intent, random);
          if (!applied.ok) throw new Error(`seed ${seed}: ${applied.error}`);
          ({ state, events } = applied);
        }
      }
    }
    expect(shuffles).toBeGreaterThan(0);
    expect(forfeits).toBeGreaterThan(0);
  }, 600_000);
});
