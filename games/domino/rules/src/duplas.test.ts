// Duplas. The individual modes are covered in rules.test.ts.
import type { RulesContext } from "@empirehub/shared-types";
import { describe, expect, it } from "vitest";

import { rules } from "./rules.ts";
import type { DominoEvent, DominoIntent, DominoState, Tile } from "./types.ts";

/** Deterministic context (Park-Miller). */
function seeded(seed: number): RulesContext {
  let value = seed;
  return { randomInt: (max) => (value = (value * 48_271) % 2_147_483_647) % max };
}
const ctx = seeded(1);

/** Frozen so that any mutation of an input state throws. */
function freeze<T>(value: T): T {
  if (typeof value === "object" && value !== null) Object.values(value).forEach(freeze);
  return Object.freeze(value);
}

type Setup = { hands: Tile[][]; chain?: Tile[]; turn?: number; points?: [number, number]; last?: (number | null)[] };

function position({ hands, chain = [], turn = 0, points = [0, 0], last = [null, null] }: Setup): DominoState {
  return freeze({
    mode: "duplas",
    scores: hands.map((_, seat) => ({ seat, score: points[seat % 2]! })),
    round: {
      number: 1,
      players: hands.map((hand, seat) => ({ seat, hand, out: false })),
      boneyard: [],
      chain,
      turn,
      last,
    },
    result: null,
  });
}

const play = (tile: Tile, end: "left" | "right" = "left"): DominoIntent => ({ type: "play", tile, end });

function apply(state: DominoState, intent: DominoIntent, random = ctx) {
  const applied = rules.apply(state, state.round.turn, intent, random);
  if (!applied.ok) throw new Error(applied.error);
  return applied;
}

const roundEnd = (events: DominoEvent[]) => events.find((event) => event.type === "round_end");
const teamScores = (state: DominoState) => rules.publicView(state).teams?.map((team) => team.score);
const outcomes = (state: DominoState) => rules.result(state)?.seats.map((entry) => entry.outcome);
const others: Tile[][] = [[[1, 1]], [[2, 2]], [[3, 3]]];

/** Every tile-shaped value in what everyone receives. `ends` is a pair of values, not a tile. */
function tilesIn(value: unknown): string[] {
  if (Array.isArray(value) && value.length === 2 && value.every((n) => typeof n === "number")) {
    return [[...value].sort().join("-")];
  }
  if (typeof value !== "object" || value === null) return [];
  return Object.entries(value).flatMap(([name, child]) => (name === "ends" || name === "seats" || name === "passed" ? [] : tilesIn(child)));
}

describe("a whole seeded match of Duplas", () => {
  it.each([
    ["moves", false],
    ["timeouts only", true],
  ])("reaches six points by %s without showing hidden tiles", (_name, idle) => {
    for (let seed = 1; seed <= 25; seed++) {
      const random = seeded(seed);
      let { state } = rules.init({ mode: "duplas", seats: [0, 1, 2, 3] }, random);
      let hands = 1;

      for (let moves = 0; !rules.result(state); moves++) {
        expect(moves).toBeLessThan(2_000);
        const [seat] = rules.toAct(freeze(state));
        const legal = rules.legalIntents(state, seat!)!;
        const intent = legal[random.randomInt(legal.length)]!;
        const step = idle ? rules.timeout(state, seat!, random) : apply(state, intent, random);
        const ended = roundEnd(step.events) !== undefined;
        state = step.state;

        const secret = state.round.players.flatMap((player) => tilesIn({ hand: player.hand }));
        const view = tilesIn(rules.publicView(state));
        // A hand that just ended was revealed by round_end; what is shared after it must hide the hands now held.
        if (!rules.result(state)) expect(view.filter((tile) => secret.includes(tile))).toEqual([]);
        if (!ended) expect(tilesIn(step.events).filter((tile) => secret.includes(tile))).toEqual([]);
        else {
          expect(step.events.at(-1)?.type).toBe("round_end");
          if (!rules.result(state)) {
            hands++;
            expect(state.round).toMatchObject({ number: hands, chain: [] });
            expect(state.round.players.map((player) => player.hand.length)).toEqual([7, 7, 7, 7]);
          }
        }
      }

      const { seats } = rules.result(state)!;
      expect(seats.map((entry) => entry.outcome)).toEqual(seats[0]!.outcome === "win" ? ["win", "loss", "win", "loss"] : ["loss", "win", "loss", "win"]);
      expect(Math.max(...seats.map((entry) => entry.score!))).toBeGreaterThanOrEqual(6);
      expect([seats[0]!.score, seats[1]!.score]).toEqual([seats[2]!.score, seats[3]!.score]);
    }
  });
});

describe("Duplas", () => {
  it("takes exactly four seats, two of each team", () => {
    expect(() => rules.init({ mode: "duplas", seats: [0, 1, 2] }, ctx)).toThrow();
    expect(() => rules.init({ mode: "duplas", seats: [0, 2, 4, 5] }, ctx)).toThrow();
  });

  it.each([
    // The chain is one tile, so its values are the two ends.
    ["simples", [4, 5], "right", [3, 5], 1],
    ["carroca", [5, 5], "right", [3, 5], 2],
    ["la_e_lo", [3, 5], "right", [3, 5], 3],
    ["la_e_lo", [3, 5], "left", [3, 5], 3],
    ["simples", [5, 6], "right", [5, 5], 1],
    ["cruzada", [5, 5], "left", [5, 5], 4],
  ] as const)("scores %s with %j", (knock, tile, end, chain, points) => {
    const state = position({ hands: [[[...tile]], ...others], chain: [[...chain]] });
    const after = apply(state, play([...tile], end));
    expect(roundEnd(after.events)).toMatchObject({ reason: "out", knock, points, winners: [0, 2] });
    expect(teamScores(after.state)).toEqual([points, 0]);
    expect(rules.result(after.state)).toBeNull();
  });

  it.each([
    ["going out", position({ hands: [[[4, 5]], ...others], chain: [[3, 5]] }), play([4, 5], "right")],
    // Nobody holds a 1 or a 2, so the pass blocks, and the closer's team opens: `toAct` stays the same.
    ["a block", position({ hands: [[[3, 4]], [[5, 6]], [[3, 3]], [[6, 6]]], chain: [[1, 2]] }), { type: "pass" } as const],
  ])("gives the opener of the next hand a fresh clock after %s, played or timed out", (_name, state, intent) => {
    expect(apply(state, intent).newTurn).toEqual({ delayMs: 5000 });
    expect(rules.timeout(state, 0, ctx).newTurn).toEqual({ delayMs: 5000 });
  });

  it("starts no new turn on the move that ends the match, nor within a hand", () => {
    const last = position({ hands: [[[4, 5]], ...others], chain: [[3, 5]], points: [5, 3] });
    expect(apply(last, play([4, 5], "right"))).not.toHaveProperty("newTurn");
    const open = position({ hands: [[[4, 5], [0, 0]], ...others], chain: [[3, 5]] });
    expect(apply(open, play([4, 5], "right"))).not.toHaveProperty("newTurn");
  });

  it("lets whoever went out open the next hand with any tile", () => {
    const state = position({ hands: [[[0, 1]], [[4, 5]], [[6, 6]], [[1, 1]]], chain: [[1, 2]], turn: 3 });
    const after = apply(state, play([1, 1]));
    expect(after.state.round).toMatchObject({ number: 2, turn: 3, chain: [] });
    expect(teamScores(after.state)).toEqual([0, 2]);
    expect(rules.legalIntents(after.state, 3)).toHaveLength(7);
    const last = after.state.round.players[3]!.hand[6]!;
    expect(apply(after.state, play(last)).state.round.chain).toHaveLength(1);
  });

  // Nobody holds a 1 or a 2, the ends of the chain once the first tile is down.
  const blocked = (hands: Tile[][]): Setup => ({ hands, chain: [[1, 2]], turn: 0, last: [2, 3] });

  it("gives one point to the team with fewer pips between the two when blocked", () => {
    // Seat 1 holds the fewest of the table, but the team of seats 0 and 2 holds less in total.
    const state = position(blocked([[[3, 4]], [[0, 3]], [[3, 3]], [[6, 6]]]));
    const after = apply(state, { type: "pass" });
    expect(roundEnd(after.events)).toMatchObject({ reason: "blocked", points: 1, winners: [0, 2] });
    expect(roundEnd(after.events)).not.toHaveProperty("knock");
    expect(teamScores(after.state)).toEqual([1, 0]);
    // The last of the winners to have played opens, with any tile.
    expect(after.state.round).toMatchObject({ number: 2, turn: 2, free: true });
  });

  it("counts a last tile that also closes the table as going out", () => {
    // Nobody left holds a 1 or a 4, the ends after the play.
    const state = position({ hands: [[[2, 4]], [[3, 3]], [[5, 5]], [[6, 6]]], chain: [[1, 2]] });
    const after = apply(state, play([2, 4], "right"));
    expect(roundEnd(after.events)).toMatchObject({ reason: "out", knock: "simples", winners: [0, 2] });
  });

  it("opens with the winners' first seat when neither of them had played", () => {
    const state = position({ ...blocked([[[0, 3]], [[5, 6]], [[3, 3]], [[6, 6]]]), last: [null, 3] });
    const after = apply(state, { type: "pass" });
    expect(after.state.round).toMatchObject({ number: 2, turn: 0, free: true });
  });

  it("scores nobody on a tied block, and the double six opens the next hand", () => {
    const after = apply(position(blocked([[[3, 4]], [[0, 3]], [[0, 0]], [[0, 4]]])), { type: "pass" });
    expect(roundEnd(after.events)).toMatchObject({ reason: "blocked", points: 0, winners: [] });
    expect(teamScores(after.state)).toEqual([0, 0]);
    const starter = after.state.round.players.find((player) => player.hand.some(([a, b]) => a === 6 && b === 6))!;
    expect(after.state.round.turn).toBe(starter.seat);
    expect(rules.legalIntents(after.state, starter.seat)).toEqual([play([6, 6])]);
  });

  it.each([
    ["going out", position({ hands: [[[4, 5]], ...others], chain: [[3, 5]], points: [5, 3] }), play([4, 5], "right"), "normal"],
    ["a block", position({ ...blocked([[[3, 4]], [[5, 6]], [[3, 3]], [[6, 6]]]), points: [5, 3] }), { type: "pass" } as const, "blocked"],
  ])("ends the match at six points by %s", (_name, state, intent, reason) => {
    const after = apply(state, intent);
    expect(rules.result(after.state)?.reason).toBe(reason);
    expect(outcomes(after.state)).toEqual(["win", "loss", "win", "loss"]);
    expect(rules.result(after.state)!.seats.map((entry) => entry.score)).toEqual([6, 3, 6, 3]);
    expect(rules.toAct(after.state)).toEqual([]);
  });

  it("loses the match for the team of a player who leaves, whatever the score and without showing hands", () => {
    const state = position({ hands: [[[4, 5]], ...others], chain: [[3, 5]], points: [5, 0] });
    for (const leaver of [0, 2]) {
      const left = rules.forfeit(state, leaver, ctx);
      expect(left.events).toEqual([{ type: "eliminated", seat: leaver }]);
      expect(rules.result(left.state)?.reason).toBe("forfeit");
      expect(outcomes(left.state)).toEqual(["loss", "win", "loss", "win"]);
    }
  });

  it("plays one step on timeout, dealing the next hand when it ends one", () => {
    const state = position({ hands: [[[4, 5]], ...others], chain: [[3, 5]] });
    const after = rules.timeout(state, 0, ctx);
    expect(after.events.map((event) => event.type)).toEqual(["play", "round_end"]);
    expect(after.state.round).toMatchObject({ number: 2, turn: 0 });
  });
});
