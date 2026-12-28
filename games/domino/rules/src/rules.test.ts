import type { RulesContext } from "@empirehub/shared-types";
import { describe, expect, it } from "vitest";

import { rules } from "./rules.ts";
import type { DominoEvent, DominoIntent, DominoState, Mode, Tile } from "./types.ts";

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
const ctx = seeded(1);

/** Frozen so that any mutation of an input state throws. */
function freeze<T>(value: T): T {
  if (typeof value === "object" && value !== null) Object.values(value).forEach(freeze);
  return Object.freeze(value);
}

/** A hand-made position: one hand per seat, in seat order. */
function position(setup: { mode?: Mode; hands: Tile[][]; chain?: Tile[]; boneyard?: Tile[]; turn?: number }): DominoState {
  return freeze({
    mode: setup.mode ?? "block",
    scores: setup.hands.map((_, seat) => ({ seat, score: 0 })),
    round: {
      number: 1,
      players: setup.hands.map((hand, seat) => ({ seat, hand, out: false })),
      boneyard: setup.boneyard ?? [],
      chain: setup.chain ?? [],
      turn: setup.turn ?? 0,
    },
    result: null,
  });
}

const play = (tile: Tile, end: "left" | "right" = "left"): DominoIntent => ({ type: "play", tile, end });
const key = ([a, b]: Tile) => `${Math.min(a, b)}-${Math.max(a, b)}`;
const hidden = (state: DominoState): Tile[] => [...state.round.players.flatMap((p) => p.hand), ...state.round.boneyard];

/** Every tile-shaped value in what everyone receives. `ends` is a pair of values and `passed` of seats, not tiles. */
function tilesIn(value: unknown): Tile[] {
  if (Array.isArray(value) && value.length === 2 && value.every((n) => typeof n === "number")) return [value as Tile];
  if (typeof value !== "object" || value === null) return [];
  return Object.entries(value).flatMap(([name, child]) => (name === "ends" || name === "passed" ? [] : tilesIn(child)));
}

function expectNothingHidden(state: DominoState, events: DominoEvent[]): void {
  const secret = new Set(hidden(state).map(key));
  const shared = [rules.publicView(state), events.filter((event) => event.type !== "round_end")];
  expect(tilesIn(shared).map(key).filter((tile) => secret.has(tile))).toEqual([]);
  for (const event of events) {
    if (event.type === "draw") expect(Object.keys(event).sort()).toEqual(["seat", "type"]);
  }
}

describe("a whole seeded match", () => {
  it.each([
    ["draw", 2, 7],
    ["draw", 3, 6],
    ["draw", 4, 6],
    ["block", 2, 7],
    ["block", 4, 7],
  ] as const)("%s with %i seats reaches a result without showing hidden tiles", (mode, players, size) => {
    for (let seed = 1; seed <= 25; seed++) {
      const seats = Array.from({ length: players }, (_, seat) => seat);
      const random = seeded(seed);
      let { state } = rules.init({ mode, seats }, random);
      expect(state.round.players.map((p) => p.hand.length)).toEqual(seats.map(() => size));
      expectNothingHidden(state, []);

      for (let moves = 0; !rules.result(state); moves++) {
        expect(moves).toBeLessThan(200);
        const [seat] = rules.toAct(freeze(state));
        const intent = rules.legalIntents(state, seat!)![0]!;
        const applied = rules.apply(state, seat!, intent, random);
        if (!applied.ok) throw new Error(applied.error);
        state = applied.state;
        expectNothingHidden(state, applied.events);

        const all = [...hidden(state), ...state.round.chain].map(key);
        expect(new Set(all).size).toBe(28);
        expect(all).toHaveLength(28);
        state.round.chain.slice(1).forEach((tile, i) => expect(tile[0]).toBe(state.round.chain[i]![1]));
      }

      expect(rules.toAct(state)).toEqual([]);
      expect(rules.result(state)!.seats.map((s) => s.seat)).toEqual(seats);
      expect(rules.apply(state, 0, { type: "pass" }, random)).toEqual({ ok: false, error: "illegal_move" });
    }
  });

  it("opens with the highest double of the table, which must be played", () => {
    for (let seed = 1; seed <= 25; seed++) {
      const { state } = rules.init({ mode: "block", seats: [0, 1, 2, 3] }, seeded(seed));
      const [seat] = rules.toAct(state);
      // With all 28 tiles dealt, somebody holds the double six.
      expect(rules.seatView(state, seat!).hand).toContainEqual([6, 6]);
      expect(rules.legalIntents(state, seat!)).toEqual([play([6, 6])]);
    }
  });
});

describe("illegal intents", () => {
  const state = position({
    mode: "draw",
    hands: [[[3, 4], [1, 1]], [[5, 5]]],
    chain: [[2, 3]],
    boneyard: [[0, 0]],
  });

  it.each([
    ["not the seat in turn", 1, play([5, 5]), "not_your_turn"],
    ["an unknown seat", 7, play([3, 4], "right"), "not_your_turn"],
    ["a tile not in the hand", 0, play([3, 3], "right"), "illegal_move"],
    ["a tile that does not fit", 0, play([1, 1], "right"), "illegal_move"],
    ["the wrong end", 0, play([3, 4], "left"), "illegal_move"],
    ["drawing while able to play", 0, { type: "draw" }, "illegal_move"],
    ["passing while able to play", 0, { type: "pass" }, "illegal_move"],
  ])("rejects %s", (_name, seat, intent, error) => {
    const before = JSON.stringify(state);
    expect(rules.apply(state, seat, intent, ctx)).toEqual({ ok: false, error });
    expect(JSON.stringify(state)).toBe(before);
  });

  it("opens, with no double out, with the higher face of two equal sums", () => {
    const state = position({ hands: [[[5, 4]], [[6, 3]]] });
    expect(rules.legalIntents({ ...state, round: { ...state.round, turn: 1 } }, 1)).toEqual([play([6, 3])]);
    expect(rules.toAct(rules.forfeit(position({ hands: [[[6, 6]], [[5, 4]], [[6, 3]]] }), 0, ctx).state)).toEqual([2]);
  });

  it("rejects anything but the opening tile before the first play", () => {
    const opening = position({ hands: [[[6, 6], [1, 2]], [[3, 3]]] });
    expect(rules.apply(opening, 0, play([1, 2]), ctx)).toEqual({ ok: false, error: "illegal_move" });
  });

  it.each([
    null,
    undefined,
    "pass",
    3,
    [],
    {},
    { type: "cheat" },
    { type: "draw", tile: [1, 1] },
    { type: "play", tile: [3, 4] },
    { type: "play", tile: [3, 4], end: "up" },
    { type: "play", tile: [3, 4], end: "right", extra: 1 },
    { type: "play", tile: [3, NaN], end: "right" },
    { type: "play", tile: [Infinity, 4], end: "right" },
    { type: "play", tile: [3, 4.5], end: "right" },
    { type: "play", tile: [3, 7], end: "right" },
    { type: "play", tile: [-1, 3], end: "right" },
    { type: "play", tile: ["3", "4"], end: "right" },
    { type: "play", tile: [3, 4, 5], end: "right" },
    { type: "play", tile: new Array(2), end: "right" },
  ])("answers bad_intent to %j without throwing", (intent) => {
    expect(rules.apply(state, 0, intent, ctx)).toEqual({ ok: false, error: "bad_intent" });
  });

  it("accepts a tile named in either order and orients it on the chain", () => {
    const applied = rules.apply(state, 0, play([4, 3], "right"), ctx);
    expect(applied.ok && applied.state.round.chain).toEqual([[2, 3], [3, 4]]);
  });
});

describe("drawing and blocking", () => {
  it("draws one tile at a time, keeping the turn and the tile private", () => {
    const state = position({ mode: "draw", hands: [[[0, 0]], [[5, 5]]], chain: [[2, 3]], boneyard: [[1, 1], [6, 6]] });
    const applied = rules.apply(state, 0, { type: "draw" }, ctx);
    if (!applied.ok) throw new Error(applied.error);
    expect(applied.events).toEqual([{ type: "draw", seat: 0 }]);
    expect(rules.toAct(applied.state)).toEqual([0]);
    expect(rules.seatView(applied.state, 0).hand).toEqual([[0, 0], [6, 6]]);
    expectNothingHidden(applied.state, applied.events);
  });

  it("blocks once the last tile is drawn and nobody can play", () => {
    const state = position({ mode: "draw", hands: [[[0, 0]], [[5, 5]]], chain: [[2, 3]], boneyard: [[1, 1]] });
    const applied = rules.apply(state, 0, { type: "draw" }, ctx);
    expect(applied.ok && rules.result(applied.state)?.reason).toBe("blocked");
  });

  it("passes when there is nothing to play in block mode", () => {
    const state = position({ hands: [[[0, 0]], [[3, 5]]], chain: [[2, 3]], boneyard: [[3, 3]] });
    const applied = rules.apply(state, 0, { type: "pass" }, ctx);
    expect(applied.ok && applied.events).toEqual([{ type: "pass", seat: 0 }]);
    expect(applied.ok && rules.toAct(applied.state)).toEqual([1]);
  });

  it.each([
    ["the fewest pips win", [1, 1] as Tile, [3, 3] as Tile, ["win", "loss", "loss"]],
    ["a tie for the fewest is a draw", [0, 4] as Tile, [1, 3] as Tile, ["draw", "draw", "loss"]],
  ])("ends a blocked round: %s", (_name, first, second, outcomes) => {
    // Playing [2,2] leaves 2 and 2 open, which no remaining tile matches.
    const state = position({ hands: [[[2, 2], first], [second], [[5, 6]]], chain: [[2, 2]] });
    const applied = rules.apply(state, 0, play([2, 2]), ctx);
    if (!applied.ok) throw new Error(applied.error);
    const result = rules.result(applied.state)!;
    expect(result.reason).toBe("blocked");
    expect(result.seats.map((s) => s.outcome)).toEqual(outcomes);
    expect(applied.events.at(-1)).toMatchObject({ type: "round_end", reason: "blocked" });
  });
});

describe("who has passed", () => {
  const passed = (state: DominoState) => rules.publicView(state).passed;
  const act = (state: DominoState, seat: number, intent: DominoIntent) => {
    const applied = rules.apply(state, seat, intent, ctx);
    if (!applied.ok) throw new Error(applied.error);
    return applied.state;
  };

  it("is public in Bloqueio from the pass until that seat plays", () => {
    // Seat 1 has nothing for 2 or 3; seat 0 then opens a value they hold.
    let state = position({ hands: [[[4, 6], [2, 2]], [[6, 6], [0, 0]], [[3, 4], [1, 1]]], chain: [[2, 3]], turn: 1 });
    expect(passed(state)).toEqual([]);
    state = act(state, 1, { type: "pass" });
    expect(passed(state)).toEqual([1]);
    state = act(state, 2, play([3, 4], "right"));
    expect(passed(state)).toEqual([1]);
    state = act(state, 0, play([2, 2]));
    state = act(state, 1, { type: "pass" });
    expect(passed(state)).toEqual([1]);
  });

  it("forgets a seat that plays and everyone when the hand ends", () => {
    let state = position({ hands: [[[4, 5], [0, 1]], [[3, 4], [6, 6]]], chain: [[2, 3]] });
    state = freeze({ ...state, round: { ...state.round, passed: [0, 1], turn: 1 } });
    state = act(state, 1, play([3, 4], "right"));
    expect(passed(state)).toEqual([0]);
    const last = position({ hands: [[[3, 3]], [[0, 0]]], chain: [[2, 3]] });
    const over = act(freeze({ ...last, round: { ...last.round, passed: [1] } }), 0, play([3, 3], "right"));
    expect(rules.result(over)).not.toBeNull();
    expect(passed(over)).toEqual([]);
  });

  it("forgets who leaves while the others play on", () => {
    const state = position({ hands: [[[1, 1]], [[4, 4]], [[3, 6]]], chain: [[2, 3]], turn: 2 });
    const left = rules.forfeit(freeze({ ...state, round: { ...state.round, passed: [0, 1] } }), 0, ctx);
    expect(passed(left.state)).toEqual([1]);
  });

  it("forgets everyone when a forfeit ends the match", () => {
    const state = position({ hands: [[[1, 2]], [[3, 4]]], chain: [[2, 3]] });
    const left = rules.forfeit(freeze({ ...state, round: { ...state.round, passed: [1] } }), 0, ctx);
    expect(passed(left.state)).toEqual([]);
  });

  it.each(["draw", "duplas"] as const)("is public in %s too", (mode) => {
    // Nothing for 2 or 3 and no boneyard, so seat 1 passes.
    const state = position({ mode, hands: [[[2, 2]], [[6, 6]], [[3, 4]], [[1, 1]]], chain: [[2, 3]], turn: 1 });
    expect(passed(act(state, 1, { type: "pass" }))).toEqual([1]);
  });
});

describe("a seat that leaves", () => {
  it("gives the match to the other player with 2, without revealing hands", () => {
    const state = position({ hands: [[[1, 2]], [[3, 4]]], chain: [[2, 3]] });
    const left = rules.forfeit(state, 0, ctx);
    expect(left.events).toEqual([{ type: "eliminated", seat: 0 }]);
    expect(rules.result(left.state)).toEqual({
      reason: "forfeit",
      seats: [
        { seat: 0, outcome: "loss", score: 0 },
        { seat: 1, outcome: "win", score: 0 },
      ],
    });
    expectNothingHidden(left.state, left.events);
  });

  it("is eliminated with 4 and the rest play on without their tiles", () => {
    const state = position({
      mode: "draw",
      hands: [[[3, 3]], [[0, 0]], [[3, 5]], [[1, 1]]],
      chain: [[2, 3]],
      boneyard: [[6, 6]],
    });
    const left = rules.forfeit(state, 0, ctx);
    expect(rules.result(left.state)).toBeNull();
    expect(rules.toAct(left.state)).toEqual([1]);
    expect(rules.legalIntents(left.state, 0)).toBeNull();
    expect(rules.seatView(left.state, 0).hand).toEqual([]);
    expect(left.state.round.boneyard).toEqual([[6, 6]]);
    expect(rules.publicView(left.state).players[0]).toEqual({ seat: 0, tiles: 1, out: true });
    expectNothingHidden(left.state, left.events);
    // Leaving twice changes nothing.
    expect(rules.forfeit(left.state, 0, ctx)).toEqual({ state: left.state, events: [] });
  });

  it("hands the opening to the next best tile when the opener leaves before playing", () => {
    // No double remains: [5,6] is the highest tile.
    const state = position({ hands: [[[6, 6]], [[4, 6]], [[5, 6]]] });
    const left = rules.forfeit(state, 0, ctx);
    expect(rules.toAct(left.state)).toEqual([2]);
    expect(rules.legalIntents(left.state, 2)).toEqual([play([5, 6])]);
  });

  it("leaves the turn where it was when the seat that leaves is not in turn", () => {
    const state = position({ hands: [[[3, 4], [0, 0]], [[4, 5], [1, 1]], [[6, 6]], [[5, 5]]], chain: [[2, 3]] });
    const left = rules.forfeit(state, 2, ctx);
    expect(rules.toAct(left.state)).toEqual([0]);
    const played = rules.apply(left.state, 0, play([3, 4], "right"), ctx);
    if (!played.ok) throw new Error(played.error);
    const passed = rules.apply(played.state, 1, play([4, 5], "right"), ctx);
    if (!passed.ok) throw new Error(passed.error);
    expect(rules.toAct(passed.state)).toEqual([3]);
  });

  it("gives the match to the last one standing, with every leaver a loss and no hand revealed", () => {
    const state = position({ hands: [[[1, 2]], [[3, 4]], [[5, 6]]], chain: [[2, 3]] });
    const left = rules.forfeit(rules.forfeit(state, 0, ctx).state, 1, ctx);
    expect(rules.result(left.state)).toMatchObject({
      reason: "forfeit",
      seats: [{ outcome: "loss" }, { outcome: "loss" }, { outcome: "win" }],
    });
    expect(left.events).toEqual([{ type: "eliminated", seat: 1 }]);
  });

  it("counts a block without the leaver, however few pips they held", () => {
    const state = position({ hands: [[[0, 0]], [[1, 1]], [[4, 4]]], chain: [[2, 3]] });
    const left = rules.forfeit(state, 0, ctx);
    expect(rules.result(left.state)?.seats.map((entry) => entry.outcome)).toEqual(["loss", "win", "loss"]);
    const end = left.events.find((event) => event.type === "round_end");
    expect(end?.hands.map((entry) => entry.seat)).toEqual([1, 2]);
  });

  it("blocks the round when only the leaver could still play", () => {
    const state = position({ hands: [[[3, 3]], [[0, 0]], [[1, 1]]], chain: [[2, 3]] });
    const left = rules.forfeit(state, 0, ctx);
    expect(rules.result(left.state)).toMatchObject({
      reason: "blocked",
      seats: [{ outcome: "loss" }, { outcome: "win" }, { outcome: "loss" }],
    });
  });
});

describe("timeout", () => {
  it.each([
    ["plays the first legal tile", { hands: [[[3, 4], [1, 3]], [[5, 5]]] as Tile[][] }, "play"],
    ["draws when nothing fits", { hands: [[[0, 0]], [[5, 5]]] as Tile[][], boneyard: [[1, 1], [4, 4]] as Tile[] }, "draw"],
    ["passes when nothing fits and there is nothing to draw", { hands: [[[0, 0]], [[3, 5]]] as Tile[][] }, "pass"],
  ])("%s", (_name, setup, type) => {
    const state = position({ mode: "draw", chain: [[2, 3]], ...setup });
    const after = rules.timeout(state, 0, ctx);
    expect(after.events[0]).toMatchObject({ type, seat: 0 });
    expectNothingHidden(after.state, after.events);
  });

  it("does nothing for a seat that is not in turn", () => {
    const state = position({ hands: [[[3, 4]], [[3, 5]]], chain: [[2, 3]] });
    expect(rules.timeout(state, 1, ctx)).toEqual({ state, events: [] });
  });
});

describe("`first` of a series", () => {
  it("changes nothing: the tiles decide who opens", () => {
    for (const first of [0, 1]) {
      const plain = rules.init({ mode: "block", seats: [0, 1] }, seeded(11));
      expect(rules.init({ mode: "block", seats: [0, 1], first }, seeded(11))).toEqual(plain);
    }
  });

  it("is refused when not seated", () => {
    expect(() => rules.init({ mode: "block", seats: [0, 1], first: 2 }, seeded(11))).toThrow("invalid domino setup");
  });
});
