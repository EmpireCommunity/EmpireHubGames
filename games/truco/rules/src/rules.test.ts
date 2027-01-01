import type { RulesContext, Seat } from "@empirehub/shared-types";
import { describe, expect, it } from "vitest";

import { handWinner, manilhaOf, RANKS, strength, SUITS } from "./cards.ts";
import { rules } from "./rules.ts";
import type { TrucoEvent, TrucoIntent, TrucoState } from "./types.ts";

/** Deterministic context (Park-Miller). */
function seeded(seed: number): RulesContext {
  let value = seed;
  return {
    randomInt: (max) => {
      value = (value * 48_271) % 2_147_483_647;
      return value % max;
    },
  };
}
const ctx = seeded(7);

/** Everything a view gives: the watcher's and each seat's. */
const shown = (state: TrucoState) =>
  JSON.stringify([rules.publicView(state), ...state.seats.map((seat) => rules.seatView(state, seat))]);

/** Frozen so that any mutation of an input state throws. */
function freeze<T>(value: T): T {
  if (typeof value === "object" && value !== null) Object.values(value).forEach(freeze);
  return Object.freeze(value);
}

/** A hand-made position: one hand per seat. The vira is 4d, so the manilha is 5. */
function position(hands: string[][], patch: Partial<TrucoState> = {}): TrucoState {
  const seats = hands.map((_, seat) => seat);
  return freeze({
    mode: hands.length === 2 ? "paulista" : "paulista-duplas",
    seats,
    opener: 0,
    hand: 1,
    vira: "4d",
    hands: seats.map((seat) => ({ seat, cards: [...hands[seat]!] })),
    dealt: seats.map((seat) => ({ seat, cards: hands[seat]!.map((card) => ({ card, covered: false })) })),
    ended: null,
    leader: 0,
    turn: 0,
    value: 1,
    raise: null,
    raisedBy: null,
    phase: "play",
    trick: [],
    tricks: [],
    points: [0, 0],
    result: null,
    ...patch,
  } satisfies TrucoState);
}

const HANDS = [
  ["3s", "7d", "4c"],
  ["2h", "Ks", "6d"],
];
const DUPLAS = [
  ["4s", "6s", "7s"],
  ["4h", "6h", "7h"],
  ["As", "Ks", "Js"],
  ["Ah", "Kh", "Jh"],
];

const play = (index: 0 | 1 | 2, covered?: true): TrucoIntent => ({ type: "play", index, ...(covered && { covered }) });
const raise: TrucoIntent = { type: "raise" };
const accept: TrucoIntent = { type: "accept" };
const run: TrucoIntent = { type: "run" };
const decide = (value: boolean): TrucoIntent => ({ type: "decide", play: value });

function act(state: TrucoState, ...moves: [Seat, TrucoIntent][]): { state: TrucoState; events: TrucoEvent[] } {
  const events: TrucoEvent[] = [];
  for (const [seat, intent] of moves) {
    const applied = rules.apply(state, seat, intent, ctx);
    if (!applied.ok) throw new Error(`${applied.error}: seat ${seat} ${JSON.stringify(intent)}`);
    state = freeze(applied.state);
    events.push(...applied.events);
  }
  return { state, events };
}
const refused = (state: TrucoState, seat: Seat, intent: unknown) => {
  const applied = rules.apply(state, seat, intent, ctx);
  return applied.ok ? null : applied.error;
};

describe("cards", () => {
  it("orders 4 to 3, with the manilha above them by suit d s h c", () => {
    const order = [...RANKS].filter((rank) => rank !== "5").map((rank) => `${rank}c`);
    const manilhas = [...SUITS].map((suit) => `5${suit}`);
    const values = [...order, ...manilhas].map((card) => strength(card, "5"));
    expect(values).toEqual([...values].sort((a, b) => a - b));
    expect(new Set(values).size).toBe(values.length);
    expect(strength("Ks", "5")).toBe(strength("Kc", "5"));
    expect(strength(null, "5")).toBeLessThan(strength("4d", "5"));
    expect([manilhaOf("4d"), manilhaOf("7d"), manilhaOf("3c")]).toEqual(["5", "Q", "4"]);
  });

  it.each([
    [[0, 0], 0],
    [[1, 1], 1],
    [[0], undefined],
    [[0, 1], undefined],
    [[null, 1], 1],
    [[0, null], 0],
    [[null, null], undefined],
    [[null, null, 1], 1],
    [[null, null, null], null],
    [[0, 1, 1], 1],
    [[1, 0, null], 1],
    [[0, 1, null], 0],
  ] as const)("tricks %j give the hand to %s", (tricks, winner) => {
    expect(handWinner(tricks)).toBe(winner);
  });
});

describe("init", () => {
  it("deals three cards each and turns one up", () => {
    const { state, events } = rules.init({ mode: "paulista-duplas", seats: [2, 0, 3, 1], first: 2 }, seeded(3));
    expect(state.hands.map((hand) => hand.cards.length)).toEqual([3, 3, 3, 3]);
    const cards = [...state.hands.flatMap((hand) => hand.cards), state.vira];
    expect(new Set(cards).size).toBe(13);
    expect(cards.every((card) => /^[4567QJKA23][dshc]$/.test(card))).toBe(true);
    expect([state.leader, state.turn]).toEqual([2, 2]);
    expect(events).toEqual([{ type: "deal", hand: 1, vira: state.vira, first: 2 }]);
    expect(rules.publicView(state).manilha).toBe(manilhaOf(state.vira));
  });

  it("gives the lead to the next seat each hand", () => {
    const { state } = act(position(HANDS, { raise: { by: 0, to: 3 }, phase: "raise" }), [1, run]);
    expect([state.hand, state.leader, state.turn]).toEqual([2, 1, 1]);
  });

  it.each([
    [{ mode: "mineiro", seats: [0, 1] }],
    [{ mode: "paulista", seats: [0] }],
    [{ mode: "paulista", seats: [0, 2] }],
    [{ mode: "paulista", seats: [0, 0] }],
    [{ mode: "paulista", seats: [0, 1], first: 2 }],
    [{ mode: "paulista-duplas", seats: [0, 1] }],
  ])("refuses %j", (setup) => {
    expect(() => rules.init(setup, ctx)).toThrow("invalid truco setup");
  });

  it("declares a 45 s turn in both modes", () => {
    expect(rules.modes.map((mode) => [mode.id, mode.maxSeats, mode.teams, mode.clock])).toEqual([
      ["paulista", 2, false, { kind: "turn", turnMs: 45_000 }],
      ["paulista-duplas", 4, true, { kind: "turn", turnMs: 45_000 }],
    ]);
  });
});

describe("tricks", () => {
  it("lets the winner of a trick lead the next, after 1500 ms", () => {
    const first = rules.apply(position(HANDS), 0, play(1), ctx);
    if (!first.ok) throw new Error(first.error);
    const last = rules.apply(first.state, 1, play(0), ctx);
    if (!last.ok) throw new Error(last.error);
    expect(last.events.at(-1)).toEqual({ type: "trick", winner: 1, seat: 1 });
    expect([last.state.leader, last.state.turn, last.newTurn]).toEqual([1, 1, { delayMs: 1_500 }]);
    expect(rules.publicView(last.state)).toMatchObject({ trick: [], tricks: [1] });
  });

  it("holds the table 5 s after a hand, for the deck to be gathered, shuffled and dealt", () => {
    const asked = act(position(HANDS), [0, raise]).state;
    const ran = rules.apply(asked, 1, run, ctx);
    if (!ran.ok) throw new Error(ran.error);
    expect(ran.newTurn).toEqual({ delayMs: 5_000 });
  });

  it("gives two partners with the same best rank the trick", () => {
    const hands = [["3s", "4s", "6s"], ["2h", "4h", "6h"], ["3c", "4c", "6c"], ["2d", "4d", "6d"]];
    const { events } = act(position(hands), [0, play(0)], [1, play(0)], [2, play(0)], [3, play(0)]);
    expect(events.at(-1)).toEqual({ type: "trick", winner: 0, seat: 0 });
  });

  it("lets whoever played the first of the tied cards lead", () => {
    const hands = [["4s", "6s", "7s"], ["3h", "6h", "7h"], ["3c", "6c", "7c"], ["4d", "6d", "7d"]];
    const { state, events } = act(position(hands), [0, play(0)], [1, play(0)], [2, play(0)], [3, play(0)]);
    expect(events.at(-1)).toEqual({ type: "trick", winner: null, seat: null });
    expect(state.leader).toBe(1);
  });

  it("gives the hand to whoever wins after a first tie, for its value", () => {
    const hands = [["3s", "2s", "4s"], ["3h", "4h", "6h"]];
    const { state, events } = act(position(hands), [0, play(0)], [1, play(0)], [0, play(0)], [1, play(0)]);
    expect(events.slice(-3).map((event) => event.type)).toEqual(["trick", "hand_end", "deal"]);
    expect(events.find((event) => event.type === "hand_end")).toEqual({ type: "hand_end", winner: 0, points: 1 });
    expect(state.points).toEqual([1, 0]);
  });

  it.each([
    ["the second", [["3s", "2s", "4s"], ["2h", "2d", "6h"]], 2],
    ["the third", [["3s", "4s", "Ks"], ["2h", "6h", "Kh"]], 3],
  ])("gives the hand to the winner of the first when %s ties", (_, hands, tricks) => {
    let state = position(hands);
    const events: TrucoEvent[] = [];
    for (let trick = 0; trick < tricks; trick++) {
      const leader = state.leader;
      const step = act(state, [leader, play(0)], [leader === 0 ? 1 : 0, play(0)]);
      state = step.state;
      events.push(...step.events);
    }
    expect(events.filter((event) => event.type === "trick").at(-1)).toMatchObject({ winner: null });
    expect(events.find((event) => event.type === "hand_end")).toEqual({ type: "hand_end", winner: 0, points: 1 });
  });

  it("ties when a partner and an opponent share the best rank", () => {
    const hands = [["3s", "4s", "6s"], ["3h", "4h", "6h"], ["3c", "4c", "6c"], ["2d", "4d", "6d"]];
    const { events } = act(position(hands), [0, play(0)], [1, play(0)], [2, play(0)], [3, play(0)]);
    expect(events.at(-1)).toEqual({ type: "trick", winner: null, seat: null });
  });

  it("ties a trick with every card covered", () => {
    const state = position([["7d", "4c"], ["Ks", "6d"]], { tricks: [0] });
    const { events } = act(state, [0, play(0, true)], [1, play(0, true)]);
    expect(events[2]).toEqual({ type: "trick", winner: null, seat: null });
    expect(events[3]).toEqual({ type: "hand_end", winner: 0, points: 1 });
  });

  it("scores nobody when all three tie", () => {
    const hands = [["3s", "2s", "As"], ["3h", "2h", "Ah"]];
    const moves: [Seat, TrucoIntent][] = [0, 1, 2].flatMap((): [Seat, TrucoIntent][] => [
      [0, play(0)],
      [1, play(0)],
    ]);
    const { state, events } = act(position(hands), ...moves);
    expect(events.find((event) => event.type === "hand_end")).toEqual({ type: "hand_end", winner: null, points: 0 });
    expect([state.points, state.hand]).toEqual([[0, 0], 2]);
  });
});

describe("covered cards", () => {
  it("are allowed only from the second trick on", () => {
    const state = position(HANDS);
    expect(rules.legalIntents(state, 0)?.cover).toBe(false);
    expect(refused(state, 0, play(0, true))).toBe("illegal_move");
  });

  it("beat nothing and are shown to nobody while the hand lasts", () => {
    const open = act(position(HANDS), [0, play(0)], [1, play(0)]).state;
    expect(rules.legalIntents(open, 0)?.cover).toBe(true);
    const covered = act(open, [0, play(0, true)]);
    expect(covered.events).toEqual([{ type: "play", seat: 0, card: null }]);
    expect(rules.publicView(covered.state).trick).toEqual([{ seat: 0, card: null }]);
    expect(shown(covered.state)).not.toContain("7d");
    const answered = act(covered.state, [1, play(1)]);
    expect(answered.events[1]).toEqual({ type: "trick", winner: 1, seat: 1 });
  });
});

describe("raises", () => {
  it("stops play until either opponent answers", () => {
    const { state, events } = act(position(DUPLAS, { turn: 1, leader: 1 }), [1, raise]);
    expect(events).toEqual([{ type: "raise", seat: 1, to: 3 }]);
    expect(rules.toAct(state)).toEqual([2, 0]);
    expect(rules.publicView(state)).toMatchObject({ phase: "raise", turn: null, value: 1, raise: { by: 1, to: 3 } });
    expect(rules.legalIntents(state, 0)).toEqual({ play: [], cover: false, raise: 6, answer: true, decide: false });
    expect(rules.legalIntents(state, 3)).toBeNull();
    expect(refused(state, 1, play(0))).toBe("not_your_turn");
    expect(refused(state, 0, play(0))).toBe("illegal_move");
    const answered = act(state, [0, accept]);
    expect(answered.events).toEqual([{ type: "accept", seat: 0, value: 3 }]);
    expect(refused(answered.state, 2, accept)).toBe("not_your_turn");
    expect([answered.state.turn, answered.state.value, answered.state.raisedBy]).toEqual([1, 3, 1]);
  });

  it("is only for the side that did not make the last one", () => {
    const { state } = act(position(HANDS), [0, raise], [1, accept]);
    expect(rules.legalIntents(state, 0)?.raise).toBeNull();
    expect(refused(state, 0, raise)).toBe("illegal_move");
    expect(rules.legalIntents(act(state, [0, play(0)]).state, 1)?.raise).toBe(6);
  });

  it("climbs 3, 6, 9, 12 in answers and stops there", () => {
    const top = act(position(HANDS), [0, raise], [1, raise], [0, raise], [1, raise]);
    expect(top.events.map((event) => event.type === "raise" && event.to)).toEqual([3, 6, 9, 12]);
    expect([top.state.value, top.state.raisedBy, top.state.raise]).toEqual([9, 0, { by: 1, to: 12 }]);
    expect(rules.legalIntents(top.state, 0)?.raise).toBeNull();
    expect(refused(top.state, 0, raise)).toBe("illegal_move");
    const played = act(top.state, [0, accept]).state;
    expect(played.value).toBe(12);
    expect(rules.legalIntents(played, 0)?.raise).toBeNull();
  });

  it.each([
    [1, [0, 0] as const, [1, 0]],
    [2, [0, 0] as const, [0, 3]],
    [3, [0, 0] as const, [6, 0]],
    [4, [0, 0] as const, [0, 9]],
  ])("after %i raises, running gives the value before the last", (count, points, expected) => {
    const moves: [Seat, TrucoIntent][] = Array.from({ length: count }, (_, i) => [i % 2, raise]);
    moves.push([count % 2, run]);
    const { state, events } = act(position(HANDS, { points: [...points] }), ...moves);
    expect(state.points).toEqual(count === 1 ? [1, 0] : expected);
    expect(events.map((event) => event.type).slice(-3)).toEqual(["run", "hand_end", "deal"]);
    expect(state.hand).toBe(2);
  });
});

describe("raises, the turn and the score", () => {
  it("gives the value before the last raise when the answer times out", () => {
    const raised = act(position(HANDS), [0, raise], [1, raise]).state;
    const { state } = rules.timeout(raised, 0, ctx);
    expect([state.points, state.hand]).toEqual([[0, 3], 2]);
  });

  it("returns the turn to who was to play after raises back and forth", () => {
    const { state } = act(position(HANDS), [0, raise], [1, raise], [0, raise], [1, accept]);
    expect(state).toMatchObject({ turn: 0, value: 9, raisedBy: 0 });
  });

  it("keeps the open trick and the turn across a raise", () => {
    const { state } = act(position(DUPLAS), [0, play(0)], [1, raise], [2, accept]);
    expect([state.trick, state.turn]).toEqual([[{ seat: 0, card: "4s" }], 1]);
  });

  it("gives each hand to the next seat after the opener, around the table", () => {
    let { state } = rules.init({ mode: "paulista-duplas", seats: [0, 1, 2, 3], first: 2 }, seeded(5));
    for (const leader of [2, 3, 0, 1, 2]) {
      expect([state.leader, state.turn]).toEqual([leader, leader]);
      const raised = act(state, [leader, raise]).state;
      state = act(raised, [rules.toAct(raised)[0]!, run]).state;
    }
  });

  it.each([
    ["a raise", position(HANDS, { phase: "raise", raise: { by: 0, to: 3 } })],
    ["the eleven", position(HANDS, { phase: "eleven", value: 1, points: [11, 0] })],
  ])("lets nobody answer %s once someone left", (_name, waiting) => {
    const { state } = rules.forfeit(waiting, 1, ctx);
    expect([rules.toAct(state), state.raise]).toEqual([[], null]);
    expect(rules.timeout(state, 0, ctx).state).toBe(state);
  });
});

describe("eleven", () => {
  const eleven = () => position(DUPLAS, { points: [3, 11], phase: "eleven" });

  it("asks the side before the first card, the partners seeing each other", () => {
    const state = eleven();
    expect(rules.toAct(state)).toEqual([1, 3]);
    expect(rules.legalIntents(state, 1)).toEqual({ play: [], cover: false, raise: null, answer: false, decide: true });
    expect(rules.seatView(state, 1)).toEqual({ hand: DUPLAS[1], partner: DUPLAS[3] });
    expect(rules.seatView(state, 3)).toEqual({ hand: DUPLAS[3], partner: DUPLAS[1] });
    expect(rules.seatView(state, 0)).toEqual({ hand: DUPLAS[0] });
    expect(rules.publicView(state)).toMatchObject({ phase: "eleven", turn: null, iron: false });
    expect(refused(state, 0, decide(true))).toBe("not_your_turn");
    expect(refused(state, 1, play(0))).toBe("illegal_move");
  });

  it("plays for 3 without raises, and hides the partner again", () => {
    const { state, events } = act(eleven(), [3, decide(true)]);
    expect(events).toEqual([{ type: "eleven", side: 1, play: true }]);
    expect([state.value, state.phase, state.turn]).toEqual([3, "play", 0]);
    expect(rules.seatView(state, 1)).toEqual({ hand: DUPLAS[1] });
    expect(rules.legalIntents(state, 0)?.raise).toBeNull();
    expect(refused(state, 0, raise)).toBe("illegal_move");
  });

  it("gives 1 to the others when it runs", () => {
    const { state, events } = act(eleven(), [1, decide(false)]);
    expect(events.slice(0, 2)).toEqual([
      { type: "eleven", side: 1, play: false },
      { type: "hand_end", winner: 0, points: 1 },
    ]);
    expect(state.points).toEqual([4, 11]);
    expect(state.phase).toBe("eleven");
  });

  it("keeps the first partner's answer", () => {
    const asked = position(DUPLAS, { phase: "eleven", points: [3, 11] });
    const { state } = act(asked, [3, decide(true)]);
    expect(refused(state, 1, decide(false))).not.toBeNull();
    expect(state.value).toBe(3);
  });

  it("is asked again, with nobody scoring, when all three tricks tie", () => {
    const last = position([["2c"], ["2h"]], { points: [11, 3], value: 3, tricks: [null, null] });
    const { state } = act(last, [0, play(0)], [1, play(0)]);
    expect([state.points, state.phase, state.hand]).toEqual([[11, 3], "eleven", 2]);
  });

  it("leads to the iron hand when the side at eleven runs from ten", () => {
    const { state } = act(position(HANDS, { points: [11, 10], phase: "eleven" }), [0, decide(false)]);
    expect([state.points, state.phase, state.hand]).toEqual([[11, 11], "play", 2]);
    expect(rules.publicView(state).iron).toBe(true);
    expect(rules.seatView(state, 1)).toEqual({ hand: [null, null, null] });
  });

  it("is asked when a side reaches eleven", () => {
    const { state } = act(position(HANDS, { points: [10, 2], raise: { by: 0, to: 3 }, phase: "raise" }), [1, run]);
    expect([state.points, state.phase, rules.toAct(state)]).toEqual([[11, 2], "eleven", [0]]);
  });
});

describe("iron hand", () => {
  const iron = (hands = HANDS) => position(hands, { points: [11, 11] });

  it("is played blind, without decision or raise", () => {
    const state = iron();
    expect(rules.publicView(state).iron).toBe(true);
    expect(rules.seatView(state, 0)).toEqual({ hand: [null, null, null] });
    expect(rules.seatView(state, 1)).toEqual({ hand: [null, null, null] });
    expect(rules.legalIntents(state, 0)).toMatchObject({ play: [0, 1, 2], raise: null });
  });

  it("takes a covered card from the second trick, and shows it to nobody", () => {
    const second = position(HANDS, { points: [11, 11], tricks: [0] });
    const { state, events } = act(second, [0, play(0, true)]);
    expect(events).toEqual([{ type: "play", seat: 0, card: null }]);
    expect(shown(state)).not.toContain("3s");
  });

  it("gives the match to whoever wins it", () => {
    const { state } = act(iron(), [0, play(0)], [1, play(1)], [0, play(0)], [1, play(1)]);
    expect(rules.result(state)).toEqual({
      reason: "normal",
      seats: [
        { seat: 0, outcome: "win", score: 12 },
        { seat: 1, outcome: "loss", score: 11 },
      ],
    });
    expect([rules.toAct(state), rules.legalIntents(state, 0)]).toEqual([[], null]);
    expect(refused(state, 0, play(0))).toBe("illegal_move");
  });

  it("is dealt again when all three tie", () => {
    const hands = [["3s", "2s", "As"], ["3h", "2h", "Ah"]];
    let state = iron(hands);
    for (let trick = 0; trick < 3; trick++) state = act(state, [0, play(0)], [1, play(0)]).state;
    expect([state.hand, state.phase, state.points]).toEqual([2, "play", [11, 11]]);
    expect([state.leader, state.turn]).toEqual([1, 1]);
    expect(rules.seatView(state, 0)).toEqual({ hand: [null, null, null] });
  });
});

describe("the end", () => {
  it("is the first side to 12, both partners with its points", () => {
    const { state } = act(
      position(DUPLAS, { points: [9, 9] }),
      [0, raise],
      [1, accept],
      [0, play(0)],
      [1, raise],
      [2, run],
    );
    expect(rules.result(state)?.seats).toEqual([
      { seat: 0, outcome: "loss", score: 9 },
      { seat: 1, outcome: "win", score: 12 },
      { seat: 2, outcome: "loss", score: 9 },
      { seat: 3, outcome: "win", score: 12 },
    ]);
    expect(rules.publicView(state).phase).toBe("over");
  });

  it("makes the side of whoever leaves lose", () => {
    const { state, events } = rules.forfeit(position(DUPLAS, { points: [8, 1] }), 2, ctx);
    expect(events).toEqual([]);
    expect(rules.result(state)).toEqual({
      reason: "forfeit",
      seats: [
        { seat: 0, outcome: "loss", score: 8 },
        { seat: 1, outcome: "win", score: 1 },
        { seat: 2, outcome: "loss", score: 8 },
        { seat: 3, outcome: "win", score: 1 },
      ],
    });
    expect(rules.forfeit(state, 1, ctx).state).toBe(state);
    expect(rules.forfeit(position(HANDS), 5, ctx).state.result).toBeNull();
  });
});

describe("timeout", () => {
  it("plays the weakest card face up", () => {
    const step = rules.timeout(position(HANDS), 0, ctx);
    expect(step.events).toEqual([{ type: "play", seat: 0, card: "4c" }]);
    expect(step.newTurn).toEqual({ delayMs: 0 });
  });

  it("plays the first card in the iron hand, whatever it is", () => {
    const step = rules.timeout(position(HANDS, { points: [11, 11] }), 0, ctx);
    expect(step.events).toEqual([{ type: "play", seat: 0, card: "3s" }]);
  });

  it("runs from a raise", () => {
    const { state } = act(position(DUPLAS), [0, raise]);
    expect(rules.timeout(state, 1, ctx).events[0]).toEqual({ type: "run", seat: 1 });
  });

  it("runs at eleven", () => {
    const step = rules.timeout(position(HANDS, { points: [11, 0], phase: "eleven" }), 0, ctx);
    expect(step.events[0]).toEqual({ type: "eleven", side: 0, play: false });
  });

  it("does nothing for who is not to act", () => {
    const state = position(HANDS);
    expect(rules.timeout(state, 1, ctx)).toEqual({ state, events: [] });
  });
});

describe("intents", () => {
  it.each([
    null,
    "play",
    [],
    {},
    { type: "play" },
    { type: "play", index: 3 },
    { type: "play", index: -1 },
    { type: "play", index: 0.5 },
    { type: "play", index: Number.NaN },
    { type: "play", index: "0" },
    { type: "play", index: 0, covered: false },
    { type: "play", index: 0, extra: 1 },
    { type: "raise", to: 12 },
    { type: "decide" },
    { type: "decide", play: 1 },
    { type: "fold" },
  ])("refuses %j as bad", (intent) => {
    expect(refused(position(HANDS), 0, intent)).toBe("bad_intent");
  });

  it("refuses a card already gone and answers nobody asked for", () => {
    const state = position([["3s"], ["2h"]]);
    expect(refused(state, 0, play(1))).toBe("illegal_move");
    expect(refused(state, 0, accept)).toBe("illegal_move");
    expect(refused(state, 0, run)).toBe("illegal_move");
    expect(refused(state, 0, decide(true))).toBe("illegal_move");
    expect(refused(state, 1, play(0))).toBe("not_your_turn");
  });
});

const CARD = /^[4567QJKA23][dshc]$/;
function cardsIn(value: unknown): string[] {
  if (typeof value === "string") return CARD.test(value) ? [value] : [];
  if (typeof value !== "object" || value === null) return [];
  return Object.values(value).flatMap(cardsIn);
}

describe("whole seeded matches", () => {
  it.each([
    ["paulista", 2],
    ["paulista-duplas", 4],
  ] as const)("%s ends, shows no hidden or covered card and keeps the points", (mode, players) => {
    for (let seed = 1; seed <= 300; seed++) {
      const random = seeded(seed);
      const choose = seeded(seed * 31 + 1);
      const seats = Array.from({ length: players }, (_, seat) => seat);
      let { state } = rules.init({ mode, seats }, random);
      const scored = [0, 0];
      /** Face-up cards of the open trick, as the table may know them. */
      let open: string[] = [];

      for (let moves = 0; !rules.result(state); moves++) {
        expect(moves).toBeLessThan(2_000);
        freeze(state);
        const actors = rules.toAct(state);
        const seat = actors[choose.randomInt(actors.length)]!;
        const legal = rules.legalIntents(state, seat)!;
        const options: TrucoIntent[] = [
          ...legal.play.flatMap((index) => {
            const i = index as 0 | 1 | 2;
            return legal.cover ? [play(i), play(i, true)] : [play(i)];
          }),
          ...(legal.raise ? [raise] : []),
          ...(legal.answer ? [accept, run] : []),
          ...(legal.decide ? [decide(true), decide(false)] : []),
        ];
        for (const option of options) expect(rules.apply(state, seat, option, seeded(1)).ok).toBe(true);

        const timedOut = choose.randomInt(10) === 0;
        const intent = options[choose.randomInt(options.length)]!;
        const step = timedOut ? rules.timeout(state, seat, random) : rules.apply(state, seat, intent, random);
        if ("error" in step) throw new Error(step.error);
        state = step.state;

        // The only cards an event may name are the one just turned face up and the new vira.
        const faceUp = step.events.flatMap((event) => (event.type === "play" && event.card ? [event.card] : []));
        const viras = step.events.flatMap((event) => (event.type === "deal" ? [event.vira] : []));
        expect(cardsIn(step.events).sort()).toEqual([...faceUp, ...viras].sort());
        if (!timedOut && intent.type === "play") expect(faceUp).toHaveLength(intent.covered ? 0 : 1);

        const boundary = step.events.some((event) => event.type === "trick" || event.type === "hand_end");
        open = boundary ? [] : [...open, ...faceUp];
        const view = rules.publicView(state);
        expect(cardsIn(view).sort()).toEqual([state.vira, ...open].sort());

        for (const event of step.events) {
          if (event.type === "hand_end" && event.winner !== null) {
            scored[event.winner] = Math.min(12, scored[event.winner]! + event.points);
          }
        }
        expect(view.sides.map((side) => side.points)).toEqual(scored);

        const held = [...state.hands.flatMap((hand) => hand.cards), state.vira, ...open];
        expect(new Set(held).size).toBe(held.length);
        for (const other of seats) {
          const seen = cardsIn(rules.seatView(state, other));
          const allowed = state.hands
            .filter((hand) => {
              const atEleven = view.phase === "eleven" && view.sides[other % 2]!.points === 11;
              return hand.seat === other || (atEleven && hand.seat % 2 === other % 2);
            })
            .flatMap((hand) => hand.cards);
          expect(seen.filter((card) => !allowed.includes(card))).toEqual([]);
          if (view.iron) expect(seen).toEqual([]);
        }
        expect(rules.seatView(state, 9)).toEqual({ hand: [] });
      }
      expect(Math.max(...scored)).toBe(12);
    }
  }, 60_000);
});

describe("the hand that ended", () => {
  /** What was dealt, with the cards of `covered` marked. */
  const ended = (hands: string[][], covered: string[] = [], hand = 1, vira = "4d") => ({
    hand,
    vira,
    seats: hands.map((cards, seat) => ({ seat, cards: cards.map((card) => ({ card, covered: covered.includes(card) })) })),
  });
  /** A context whose next deal takes none of the cards above, so the two hands cannot be mistaken for each other. */
  const apart = (state: TrucoState): RulesContext => {
    const used = new Set([...state.hands.flatMap((hand) => hand.cards), state.vira]);
    for (let seed = 1; ; seed++) {
      const next = rules.timeout(position(HANDS, { raise: { by: 0, to: 3 }, phase: "raise" }), 1, seeded(seed)).state;
      if ([...next.hands.flatMap((hand) => hand.cards), next.vira].every((card) => !used.has(card))) return seeded(seed);
    }
  };
  const TIES = [
    ["4c", "6c", "7c"],
    ["4h", "6h", "7h"],
  ];

  it.each([
    ["tricks", position(HANDS), [[0, play(0)], [1, play(0)], [0, play(0)], [1, play(1, true)]], ["6d"]],
    ["somebody running", position(HANDS), [[0, raise], [1, run]], []],
    ["the eleven refused", position(HANDS, { points: [11, 4], phase: "eleven" }), [[0, decide(false)]], []],
    ["three ties", position(TIES), [[0, play(0)], [1, play(0)], [0, play(0, true)], [1, play(0, true)], [0, play(0)], [1, play(0)]], ["6c", "6h"]],
  ] as [string, TrucoState, [Seat, TrucoIntent][], string[]][])("is told after %s", (_case, start, moves, covered) => {
    const hands = start.hands.map((hand) => hand.cards);
    const last = moves.at(-1)!;
    const before = act(start, ...moves.slice(0, -1)).state;
    expect(rules.endedHand!(before)).toBeNull();
    const after = rules.apply(before, last[0], last[1], apart(start));
    if (!after.ok) throw new Error(after.error);
    expect(after.state.hand).toBe(2);
    expect(rules.endedHand!(after.state)).toEqual(ended(hands, covered));
  });

  it("is told when the time runs out on a raise", () => {
    const { state } = act(position(HANDS), [0, raise]);
    expect(rules.endedHand!(rules.timeout(state, 1, apart(state)).state)).toEqual(ended(HANDS));
  });

  it("stays the same while the next hand is played", () => {
    let { state } = act(position(HANDS), [0, raise], [1, run]);
    const told = rules.endedHand!(state);
    state = act(state, [1, play(0)], [0, play(0)]).state;
    state = act(state, [state.turn, play(0, true)]).state;
    expect(rules.endedHand!(state)).toEqual(told);
  });

  it("is not told after a forfeit, even when hands had ended", () => {
    const { state } = act(position(HANDS), [0, raise], [1, run]);
    expect(rules.endedHand!(rules.forfeit(state, 0, ctx).state)).toBeNull();
  });

  it("is in no view and no event", () => {
    let state = rules.init({ mode: "paulista-duplas", seats: [0, 1, 2, 3] }, seeded(11)).state;
    const random = seeded(12);
    const views = (from: TrucoState) => [rules.publicView(from), ...from.seats.map((seat) => rules.seatView(from, seat))];
    for (let steps = 0; !state.result && steps < 500; steps++) {
      expect(views(state)).toEqual(views({ ...state, dealt: [], ended: null }));
      const next = rules.timeout(state, rules.toAct(state)[random.randomInt(rules.toAct(state).length)]!, random);
      expect(JSON.stringify(next.events)).not.toMatch(/covered|dealt|ended/);
      state = next.state;
    }
    expect(state.result).not.toBeNull();
  });
});
