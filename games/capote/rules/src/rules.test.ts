import type { RulesContext, Seat } from "@empirehub/shared-types";
import { describe, expect, it } from "vitest";

import { createRules, rules } from "./rules.ts";
import type { CapoteEvent, CapoteIntent, CapoteState, Player } from "./types.ts";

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
const spoken = createRules({ bidding: "spoken" });

/** Frozen so that any mutation of an input state throws. */
function freeze<T>(value: T): T {
  if (typeof value === "object" && value !== null) Object.values(value).forEach(freeze);
  return Object.freeze(value);
}

/** A hand-made position: one hand per seat. The vira is 4d, so the manilha is 5. */
function position(hands: string[][], patch: Partial<CapoteState> = {}, players: Partial<Player>[] = []): CapoteState {
  return freeze({
    players: hands.map((cards, seat) => ({
      seat,
      cards: [...cards],
      bid: null,
      taken: 0,
      errors: 0,
      out: false,
      ...players[seat],
    })),
    hand: 1,
    vira: "4d",
    opener: 0,
    leader: 0,
    turn: 0,
    phase: "bid",
    trick: [],
    result: null,
    ...patch,
  } satisfies CapoteState);
}

const bid = (tricks: number): CapoteIntent => ({ type: "bid", tricks });
const play = (card: string): CapoteIntent => ({ type: "play", card });

function act(state: CapoteState, moves: [Seat, CapoteIntent][], game = rules) {
  const events: CapoteEvent[] = [];
  let newTurn: { delayMs: number } | undefined;
  for (const [seat, intent] of moves) {
    const applied = game.apply(state, seat, intent, ctx);
    if (!applied.ok) throw new Error(`${applied.error}: seat ${seat} ${JSON.stringify(intent)}`);
    state = freeze(applied.state);
    newTurn = applied.newTurn;
    events.push(...applied.events);
  }
  return { state, events, newTurn };
}

/** The last trick of a hand, one card each, all having bid. */
const lastTrick = (cards: string[], players: Partial<Player>[] = []) =>
  position(
    cards.map((card) => [card]),
    { phase: "play" },
    cards.map((_, seat) => ({ bid: 0, ...players[seat] })),
  );
const playAll = (cards: string[]): [Seat, CapoteIntent][] => cards.map((card, seat) => [seat, play(card)]);
const outcomes = (state: CapoteState) => state.result?.seats.map((entry) => entry.outcome);

describe("setup", () => {
  it.each([2, 6])("deals three cards to each of %i seats and keeps no deck", (count) => {
    const seats = Array.from({ length: count }, (_, seat) => seat);
    const { state } = rules.init({ mode: "capote", seats }, seeded(1));
    const cards = state.players.flatMap((player) => player.cards);
    expect(state.players.map((player) => player.cards.length)).toEqual(Array(count).fill(3));
    expect(new Set([...cards, state.vira]).size).toBe(count * 3 + 1);
    expect(rules.toAct(state)).toEqual(seats);
  });

  it.each([[[0]], [[0, 1, 2, 3, 4, 5, 6]], [[0, 0]], [[0, 1.5]]])("refuses the seats %j", (seats) => {
    expect(() => rules.init({ mode: "capote", seats }, ctx)).toThrow("invalid capote setup");
  });
});

describe("settings", () => {
  it.each([[7, 6], [20, 2], [0, 6], [2.5, 6]])("refuses hands of %s for up to %i seats, which the deck cannot deal", (handSize, maxSeats) => {
    expect(() => createRules({ handSize, maxSeats })).toThrow("invalid capote settings");
  });

  it("takes the largest hand that still leaves the vira", () => {
    expect(() => createRules({ handSize: 6, maxSeats: 6 })).not.toThrow();
  });
});

describe("secret bids", () => {
  const start = () => position([["3s", "7d", "4c"], ["2h", "Ks", "6d"], ["As", "Qd", "Jc"]]);

  it("shows no number to anyone until all are in", () => {
    const { state, events, newTurn } = act(start(), [[2, bid(2)]]);
    expect(events).toEqual([{ type: "bid", seat: 2 }]);
    expect(newTurn).toBeUndefined();
    expect(rules.toAct(state)).toEqual([0, 1]);
    expect(rules.publicView(state).players.map((player) => [player.bidIn, player.bid])).toEqual([
      [false, null],
      [false, null],
      [true, null],
    ]);
    expect(rules.seatView(state, 2).bid).toBe(2);
    expect(rules.seatView(state, 0).bid).toBeNull();
    expect(rules.legalIntents(state, 2)).toBeNull();
  });

  it("reveals them together and lets the opener lead, whatever their sum", () => {
    const { state, events } = act(start(), [[2, bid(1)], [0, bid(1)], [1, bid(1)]]);
    expect(events.at(-1)).toEqual({
      type: "bids",
      bids: [0, 1, 2].map((seat) => ({ seat, tricks: 1 })),
    });
    expect(rules.publicView(state).players.map((player) => player.bid)).toEqual([1, 1, 1]);
    expect(rules.toAct(state)).toEqual([0]);
  });

  it("counts every missing bid as zero when the time is up", () => {
    const waiting = act(start(), [[1, bid(3)]]).state;
    const { state, newTurn } = rules.timeout(waiting, 0, ctx);
    expect(state.players.map((player) => player.bid)).toEqual([0, 3, 0]);
    expect(state.phase).toBe("play");
    expect(newTurn).toBeDefined();
  });
});

describe("spoken bids", () => {
  const start = () => position([["3s", "7d", "4c"], ["2h", "Ks", "6d"], ["As", "Qd", "Jc"]]);

  it("never times out into a bid the seat could not make", () => {
    // The last of three may not say 3 after two zeros, and 3 is what the time-out would say.
    const eager = createRules({ bidding: "spoken", timeoutBid: 3 });
    const { state } = act(start(), [[0, bid(0)], [1, bid(0)]], eager);
    expect(eager.timeout(state, 2, ctx).state.players[2]!.bid).toBe(2);
  });

  it("goes in turn, shows each, and forbids the last to close the sum", () => {
    expect(spoken.toAct(start())).toEqual([0]);
    const { state, events } = act(start(), [[0, bid(1)], [1, bid(0)]], spoken);
    expect(events[0]).toEqual({ type: "bid", seat: 0, tricks: 1 });
    expect(spoken.publicView(state).players.map((player) => player.bid)).toEqual([1, 0, null]);
    expect(spoken.legalIntents(state, 2)!.bids).toEqual([0, 1, 3]);
    expect(spoken.apply(state, 2, bid(2), ctx)).toEqual({ ok: false, error: "illegal_move" });
  });

  it("bids one for a late last seat where zero would close the sum", () => {
    const { state } = act(start(), [[0, bid(3)], [1, bid(0)]], spoken);
    expect(spoken.timeout(state, 2, ctx).state.players[2]!.bid).toBe(1);
  });
});

describe("tricks", () => {
  it.each([
    ["a manilha over a three", ["3s", "5d"], 1],
    ["clubs over the other manilhas", ["5c", "5h"], 0],
    ["a three over an ace", ["Ad", "3d"], 1],
  ])("is taken by %s", (_, cards, winner) => {
    const { events } = act(lastTrick(cards), playAll(cards));
    expect(events).toContainEqual({ type: "trick", winner });
  });

  it("goes to nobody when the highest is tied, and the same seat leads", () => {
    const state = position([["3s", "4c"], ["3d", "4h"], ["2d", "4s"]], { phase: "play", leader: 1, turn: 1 }, [
      { bid: 0 },
      { bid: 0 },
      { bid: 0 },
    ]);
    const after = act(state, [[1, play("3d")], [2, play("2d")], [0, play("3s")]]);
    expect(after.events.at(-1)).toEqual({ type: "trick", winner: null });
    expect(after.state.players.map((player) => player.taken)).toEqual([0, 0, 0]);
    expect(rules.toAct(after.state)).toEqual([1]);
  });

  it("takes any card of the hand, and nothing else", () => {
    const state = position([["3s", "4c"], ["2h", "6d"]], { phase: "play" }, [{ bid: 1 }, { bid: 1 }]);
    expect(rules.legalIntents(state, 0)!.play).toEqual(["3s", "4c"]);
    expect(rules.apply(state, 0, play("2h"), ctx)).toEqual({ ok: false, error: "illegal_move" });
    expect(rules.apply(state, 1, play("2h"), ctx)).toEqual({ ok: false, error: "not_your_turn" });
  });

  it("plays the weakest card when the time is up", () => {
    const state = position([["5d", "4c", "3s"], ["2h", "6d", "7d"]], { phase: "play" }, [{ bid: 1 }, { bid: 1 }]);
    expect(rules.timeout(state, 0, ctx).state.trick).toEqual([{ seat: 0, card: "4c" }]);
  });
});

describe("errors", () => {
  it("charges the difference to either side and deals the next hand to the next opener", () => {
    const cards = ["4c", "3s"];
    const { state, events, newTurn } = act(lastTrick(cards, [{ bid: 2 }, { bid: 0 }]), playAll(cards));
    expect(events).toContainEqual({
      type: "hand_end",
      players: [
        { seat: 0, bid: 2, taken: 0, errors: 2 },
        { seat: 1, bid: 0, taken: 1, errors: 1 },
      ],
    });
    expect([state.hand, state.opener, state.phase]).toEqual([2, 1, "bid"]);
    expect(newTurn).toEqual({ delayMs: 4_000 });
  });

  it("puts out whoever reaches the limit, and the last one standing wins with the fewest errors as score", () => {
    const cards = ["4c", "3s"];
    const { state, events } = act(lastTrick(cards, [{ errors: 3, bid: 1 }, { errors: 2, bid: 1 }]), playAll(cards));
    expect(events).toContainEqual({ type: "out", seat: 0 });
    expect(state.result).toEqual({
      reason: "normal",
      seats: [
        { seat: 0, outcome: "loss", score: 4 },
        { seat: 1, outcome: "win", score: 2 },
      ],
    });
    expect(rules.toAct(state)).toEqual([]);
  });

  it.each([
    [[3, 5], "normal", ["win", "loss"]],
    [[3, 3], "draw", ["draw", "draw"]],
  ] as const)("when all go out at once, fewest errors wins: %j", (errors, reason, expected) => {
    const cards = ["4c", "4d"];
    const state = lastTrick(cards, [{ errors: errors[0], bid: 1 }, { errors: errors[1], bid: 1 }]);
    const after = act(state, playAll(cards)).state;
    expect(after.result?.reason).toBe(reason);
    expect(outcomes(after)).toEqual(expected);
  });

  it("takes its limit from the settings", () => {
    const game = createRules({ errorLimit: 1 });
    const cards = ["4c", "3s"];
    const { state } = act(lastTrick(cards, [{ bid: 1 }, { bid: 1 }]), playAll(cards), game);
    expect(outcomes(state)).toEqual(["loss", "win"]);
  });
});

describe("leaving", () => {
  const three = () => [["3s", "7d"], ["2h", "Ks"], ["As", "Qd"]];
  const bids = [{ bid: 1 }, { bid: 1 }, { bid: 1 }];

  it("drops the hand unseen and closes the bidding it was holding up", () => {
    const waiting = act(position(three()), [[0, bid(1)], [2, bid(0)]]).state;
    const { state, events, newTurn } = rules.forfeit(waiting, 1, ctx);
    expect(state.players[1]).toMatchObject({ out: true, cards: [], bid: null });
    expect(events.map((event) => event.type)).toEqual(["out", "bids"]);
    expect(JSON.stringify([events, rules.publicView(state)])).not.toMatch(/2h|Ks/);
    expect(newTurn).toBeDefined();
  });

  it("removes their card from the table and passes the lead on", () => {
    const led = act(position(three(), { phase: "play" }, bids), [[0, play("3s")]]).state;
    const { state } = rules.forfeit(led, 0, ctx);
    expect(state.trick).toEqual([]);
    expect([state.leader, state.turn]).toEqual([1, 1]);
  });

  it("closes a trick that only waited for them", () => {
    const state = act(position(three(), { phase: "play" }, bids), [[0, play("3s")], [1, play("2h")]]).state;
    const after = rules.forfeit(state, 2, ctx);
    expect(after.events.at(-1)).toEqual({ type: "trick", winner: 0 });
    expect(rules.toAct(after.state)).toEqual([0]);
  });

  it("gives the match to the last one, also when several leave together", () => {
    let state = position(three());
    for (const seat of [0, 2]) state = rules.forfeit(state, seat, ctx).state;
    expect(state.result?.reason).toBe("forfeit");
    expect(outcomes(state)).toEqual(["loss", "win", "loss"]);
  });
});

describe("where the turn goes after someone leaves or capotes", () => {
  it("closes the last trick of a hand, charging and dealing only who stayed", () => {
    const state = position([[], [], ["6d"]], {
      phase: "play",
      turn: 2,
      trick: [{ seat: 0, card: "3c" }, { seat: 1, card: "2h" }],
    }, [{ bid: 0 }, { bid: 0 }, { bid: 0 }]);
    const after = rules.forfeit(state, 2, ctx);
    expect(after.events.map((event) => event.type)).toEqual(["out", "trick", "hand_end", "deal"]);
    expect(after.events[2]).toMatchObject({ players: [{ seat: 0, errors: 1 }, { seat: 1, errors: 0 }] });
    expect(after.state.players[2]!.cards).toEqual([]);
    expect(after.newTurn).toEqual({ delayMs: 4_000 });
  });

  it("hands the lead to who had played when the leader leaves, and a tie keeps it there", () => {
    const state = position([["4c"], ["4h"], ["Kc", "7c"]], {
      phase: "play",
      turn: 2,
      trick: [{ seat: 0, card: "3c" }, { seat: 1, card: "Ks" }],
    }, [{ bid: 0 }, { bid: 0 }, { bid: 0 }]);
    const left = rules.forfeit(state, 0, ctx).state;
    expect([left.trick, left.leader, left.turn]).toEqual([[{ seat: 1, card: "Ks" }], 1, 2]);
    const tied = act(freeze(left), [[2, play("Kc")]]);
    expect(tied.events.at(-1)).toEqual({ type: "trick", winner: null });
    expect([tied.state.leader, tied.state.turn]).toEqual([1, 1]);
  });

  it("skips to the next standing seat when who was to play leaves", () => {
    const state = position([["4c"], ["4h"], ["6c"], ["7c"]], { phase: "play", turn: 1, trick: [{ seat: 0, card: "3c" }] });
    expect(rules.forfeit(state, 1, ctx).state.turn).toBe(2);
  });

  it("lets the next seat lead when the opener leaves during the bids", () => {
    const left = rules.forfeit(position([["4c"], ["4h"], ["6c"]]), 0, ctx).state;
    const { state } = act(freeze(left), [[1, bid(0)], [2, bid(0)]]);
    expect([state.leader, state.turn]).toEqual([1, 1]);
  });

  it("draws only those with the fewest errors when all capote together", () => {
    const hand = lastTrick(["3c", "4h", "6c"], [{ bid: 0, errors: 3 }, { bid: 1, errors: 3 }, { bid: 1, errors: 5 }]);
    const { state } = act(hand, playAll(["3c", "4h", "6c"]));
    expect(state.result?.reason).toBe("draw");
    expect(outcomes(state)).toEqual(["draw", "draw", "loss"]);
    expect(state.result?.seats.map((entry) => entry.score)).toEqual([4, 4, 6]);
  });

  it("deals nothing to who capoted, skips them as opener and ignores their leaving", () => {
    const hand = lastTrick(["3c", "4h", "6c"], [{ bid: 1 }, { bid: 1, errors: 3 }, { bid: 0 }]);
    const { state } = act(hand, playAll(["3c", "4h", "6c"]));
    expect([state.opener, rules.toAct(state), state.players[1]!.cards]).toEqual([2, [0, 2], []]);
    expect(rules.forfeit(state, 1, ctx)).toEqual({ state, events: [] });
  });
});

describe("untrusted intents", () => {
  it.each([
    null,
    [],
    "bid",
    { type: "bid" },
    { type: "bid", tricks: 1.5 },
    { type: "bid", tricks: Number.NaN },
    { type: "bid", tricks: "1" },
    { type: "bid", tricks: 1, card: "3s" },
    { type: "play", card: 3 },
    { type: "pass", card: "3s" },
  ])("refuses %j as bad", (raw) => {
    expect(rules.apply(position([["3s"], ["4s"]]), 0, raw, ctx)).toEqual({ ok: false, error: "bad_intent" });
  });

  it.each([-1, 4])("refuses a bid of %i tricks", (tricks) => {
    expect(rules.apply(position([["3s"], ["4s"]]), 0, bid(tricks), ctx)).toEqual({ ok: false, error: "illegal_move" });
  });
});

describe("whole matches", () => {
  it.each([
    [2, "together"],
    [6, "together"],
    [4, "spoken"],
  ] as const)("ends with %i seats bidding %s, never showing a card or a bid too soon", (count, bidding) => {
    const game = createRules({ bidding });
    const random = seeded(count + 11);
    const seats = Array.from({ length: count }, (_, seat) => seat);
    let { state } = game.init({ mode: "capote", seats }, random);
    for (let step = 0; step < 2_000 && !state.result; step++) {
      const seat = game.toAct(state)[0]!;
      const legal = game.legalIntents(state, seat)!;
      const options = [...legal.bids.map(bid), ...legal.play.map(play)];
      const applied = game.apply(state, seat, options[random.randomInt(options.length)], random);
      if (!applied.ok) throw new Error(applied.error);
      state = freeze(applied.state);
      expect(JSON.parse(JSON.stringify(state))).toEqual(state);
      const open = JSON.stringify([game.publicView(state), applied.events]);
      // The last card of a hand is shown in the same transition that deals the next, maybe to someone else.
      const played = applied.events.flatMap((event) => (event.type === "play" ? [event.card] : []));
      for (const player of state.players) for (const card of player.cards) {
        if (!played.includes(card)) expect(open).not.toContain(`"${card}"`);
      }
      if (bidding === "together" && state.phase === "bid") {
        expect(game.publicView(state).players.every((player) => player.bid === null)).toBe(true);
      }
    }
    expect(state.result).not.toBeNull();
  });
});
