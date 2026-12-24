import type { RulesContext, Seat } from "@empirehub/shared-types";
import { describe, expect, it } from "vitest";

import { cellOf, destination, SAFE_CELLS } from "./board.ts";
import { rules } from "./rules.ts";
import type { LudoEvent, LudoIntent, LudoState } from "./types.ts";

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
/** A die that shows these numbers in order. */
function dice(...values: number[]): RulesContext {
  return {
    randomInt: () => {
      const value = values.shift();
      if (value === undefined) throw new Error("no more dice");
      return value - 1;
    },
  };
}

/** Frozen so that any mutation of an input state throws. */
function freeze<T>(value: T): T {
  if (typeof value === "object" && value !== null) Object.values(value).forEach(freeze);
  return Object.freeze(value);
}

/** A hand-made position: the pawns of each seat. Colours as `init` gives them. */
function position(pawns: number[][], patch: Partial<LudoState> = {}): LudoState {
  return freeze({
    mode: "ludo",
    turn: 0,
    phase: "roll",
    die: null,
    sixes: 0,
    players: pawns.map((list, seat) => ({
      seat,
      colour: (pawns.length === 2 ? seat * 2 : seat) as 0 | 1 | 2 | 3,
      pawns: [...list],
      out: false,
    })),
    result: null,
    ...patch,
  } satisfies LudoState);
}

const roll: LudoIntent = { type: "roll" };
const move = (pawn: number): LudoIntent => ({ type: "move", pawn });
const YARD = [-1, -1, -1, -1];

function act(state: LudoState, seat: Seat, intent: LudoIntent, ctx = dice()) {
  const applied = rules.apply(state, seat, intent, ctx);
  if (!applied.ok) throw new Error(applied.error);
  return { ...applied, state: freeze(applied.state) };
}
const refused = (state: LudoState, seat: Seat, intent: unknown) => {
  const applied = rules.apply(state, seat, intent, dice(1));
  return applied.ok ? null : applied.error;
};
const pawnsOf = (state: LudoState, seat: Seat) => state.players.find((player) => player.seat === seat)!.pawns;

describe("board", () => {
  it("counts the track from each colour's start", () => {
    expect([cellOf(0, 0), cellOf(1, 0), cellOf(2, 0), cellOf(3, 0), cellOf(3, 50)]).toEqual([0, 13, 26, 39, 37]);
    expect([cellOf(0, -1), cellOf(0, 51), cellOf(0, 56)]).toEqual([null, null, null]);
    expect(SAFE_CELLS).toEqual([0, 8, 13, 21, 26, 34, 39, 47]);
  });

  it("needs a 6 to leave the yard and the exact number for the centre", () => {
    expect([destination(-1, 5), destination(-1, 6)]).toEqual([null, 0]);
    expect([destination(48, 6), destination(52, 4), destination(52, 5), destination(56, 1)]).toEqual([54, 56, null, null]);
  });
});

describe("init", () => {
  it("puts two players across the board and others in seat order", () => {
    const two = rules.init({ mode: "ludo", seats: [3, 1] }, dice()).state;
    expect(two.players.map((p) => [p.seat, p.colour, p.pawns])).toEqual([
      [1, 0, YARD],
      [3, 2, YARD],
    ]);
    const three = rules.init({ mode: "ludo", seats: [0, 1, 2], first: 2 }, dice()).state;
    expect([three.players.map((p) => p.colour), three.turn]).toEqual([[0, 1, 2], 2]);
  });

  it("starts Rápido with two pawns already out", () => {
    const { state } = rules.init({ mode: "ludo-rapido", seats: [0, 1] }, dice());
    expect(state.players.map((p) => p.pawns)).toEqual([
      [0, 0],
      [0, 0],
    ]);
  });

  it.each([
    [{ mode: "classic", seats: [0, 1] }],
    [{ mode: "ludo", seats: [0] }],
    [{ mode: "ludo", seats: [0, 1, 2, 3, 4] }],
    [{ mode: "ludo", seats: [0, 0] }],
    [{ mode: "ludo", seats: [0, 1], first: 3 }],
  ])("refuses %j", (setup) => {
    expect(() => rules.init(setup, dice())).toThrow("invalid ludo setup");
  });

  it("declares a 30 s turn", () => {
    expect(rules.modes.map((mode) => [mode.id, mode.minSeats, mode.maxSeats, mode.clock])).toEqual([
      ["ludo", 2, 4, { kind: "turn", turnMs: 30_000 }],
      ["ludo-rapido", 2, 4, { kind: "turn", turnMs: 30_000 }],
    ]);
  });
});

describe("a turn", () => {
  it("passes without a move", () => {
    const step = act(position([YARD, YARD]), 0, roll, dice(5));
    expect(step.events).toEqual([
      { type: "roll", seat: 0, value: 5 },
      { type: "pass", seat: 0, reason: "no_move" },
    ]);
    expect([step.state.turn, step.state.phase, step.state.die, step.newTurn]).toEqual([1, "roll", null, { delayMs: 900 }]);
  });

  it("passes even with a 6 that nothing can use", () => {
    const step = act(position([[52, 56, 56, 56], YARD]), 0, roll, dice(6));
    expect(step.events.at(-1)).toEqual({ type: "pass", seat: 0, reason: "no_move" });
    expect([step.state.turn, step.state.sixes]).toEqual([1, 0]);
  });

  it("makes the only distinct move itself, pawns together counting once", () => {
    const step = act(position([YARD, YARD]), 0, roll, dice(6));
    expect(step.events[1]).toEqual({ type: "move", seat: 0, pawn: 0, from: -1, to: 0, auto: true });
    expect([step.state.turn, step.state.phase, step.state.sixes, step.newTurn]).toEqual([0, "roll", 1, { delayMs: 1_060 }]);
  });

  it("asks which pawn when two moves differ, and takes 160 ms a cell", () => {
    const rolled = act(position([[3, 10, -1, -1], YARD]), 0, roll, dice(4));
    expect([rolled.state.phase, rolled.state.die, rolled.newTurn]).toEqual(["move", 4, { delayMs: 900 }]);
    expect(rules.legalIntents(rolled.state, 0)).toEqual({ roll: false, pawns: [0, 1] });
    expect(rules.legalIntents(rolled.state, 1)).toBeNull();
    expect(refused(rolled.state, 0, move(2))).toBe("illegal_move");
    expect(refused(rolled.state, 0, roll)).toBe("illegal_move");
    const moved = act(rolled.state, 0, move(1));
    expect(moved.events).toEqual([{ type: "move", seat: 0, pawn: 1, from: 10, to: 14 }]);
    expect([moved.state.turn, moved.state.die, moved.newTurn]).toEqual([1, null, { delayMs: 640 }]);
  });

  it("drops the third 6 in a row", () => {
    const step = act(position([[3, 10, -1, -1], YARD], { sixes: 2 }), 0, roll, dice(6));
    expect(step.events.at(-1)).toEqual({ type: "pass", seat: 0, reason: "three_sixes" });
    expect([pawnsOf(step.state, 0), step.state.turn, step.state.sixes]).toEqual([[3, 10, -1, -1], 1, 0]);
  });

  it("counts the sixes across the moves the player chose", () => {
    let state = position([[3, 10, -1, -1], YARD]);
    for (let six = 0; six < 2; six++) state = act(act(state, 0, roll, dice(6)).state, 0, move(0)).state;
    const third = act(state, 0, roll, dice(6));
    expect(third.events.at(-1)).toEqual({ type: "pass", seat: 0, reason: "three_sixes" });
    expect(third.state.turn).toBe(1);
  });

  it("forgets the sixes at another number", () => {
    const step = act(position([[3, -1, -1, -1], YARD], { sixes: 2 }), 0, roll, dice(2));
    expect(step.state.sixes).toBe(0);
  });
});

describe("captures and the centre", () => {
  // Colour 2 starts at cell 26, so its pos 31 is cell 5.
  it("sends every pawn of other colours home and rolls again", () => {
    const step = act(position([[2, -1, -1, -1], [31, 31, -1, -1]]), 0, roll, dice(3));
    expect(step.events.slice(1)).toEqual([
      { type: "move", seat: 0, pawn: 0, from: 2, to: 5, auto: true },
      { type: "capture", seat: 0, victim: 1, pawn: 0 },
      { type: "capture", seat: 0, victim: 1, pawn: 1 },
    ]);
    expect(pawnsOf(step.state, 1)).toEqual(YARD);
    expect([step.state.turn, step.state.phase, step.newTurn]).toEqual([0, "roll", { delayMs: 900 + 480 + 500 }]);
  });

  it.each(SAFE_CELLS.filter((cell) => cell > 0 && cell < 26))("captures nobody on the safe cell %i", (cell) => {
    const theirs = cell + 26;
    const step = act(position([[cell - 1, -1, -1, -1], [theirs, -1, -1, -1]]), 0, roll, dice(1));
    expect(step.events.map((event) => event.type)).toEqual(["roll", "move"]);
    expect(pawnsOf(step.state, 1)[0]).toBe(theirs);
  });

  it("rolls again after reaching the centre", () => {
    const step = act(position([[53, 4, -1, -1], YARD]), 0, roll, dice(3));
    expect(rules.legalIntents(step.state, 0)?.pawns).toEqual([0, 1]);
    const moved = act(step.state, 0, move(0));
    expect([pawnsOf(moved.state, 0)[0], moved.state.turn, moved.state.phase]).toEqual([56, 0, "roll"]);
  });

  it("ends with every pawn in the centre, scored by pawns", () => {
    const step = act(position([[54, 56, 56, 56], [56, 2, -1, -1]]), 0, roll, dice(2));
    expect(rules.result(step.state)).toEqual({
      reason: "normal",
      seats: [
        { seat: 0, outcome: "win", score: 4 },
        { seat: 1, outcome: "loss", score: 1 },
      ],
    });
    expect([step.state.phase, rules.toAct(step.state), rules.legalIntents(step.state, 0)]).toEqual(["over", [], null]);
    expect(refused(step.state, 0, roll)).toBe("illegal_move");
  });
});

describe("leaving", () => {
  it("takes the pawns off and lets the others play on", () => {
    const step = rules.forfeit(position([[3, 56, -1, -1], YARD, [9, -1, -1, -1]]), 0, dice());
    expect(step.events).toEqual([{ type: "eliminated", seat: 0 }]);
    expect(step.state.players[0]).toMatchObject({ out: true, pawns: [-1, 56, -1, -1] });
    expect([step.state.turn, step.state.phase, rules.result(step.state)]).toEqual([1, "roll", null]);
    expect(rules.legalIntents(step.state, 0)).toBeNull();
    expect(rules.forfeit(step.state, 0, dice()).state).toBe(step.state);
    // The turn skips who left.
    expect(act(position([[3, -1, -1, -1], YARD, [9, -1, -1, -1]], { turn: 2 }), 2, roll, dice(1)).state.turn).toBe(0);
    const later = act(freeze({ ...step.state, turn: 2 }), 2, roll, dice(1));
    expect(later.state.turn).toBe(1);
  });

  it("keeps the turn when someone else leaves", () => {
    const state = position([[3, 10, -1, -1], YARD, YARD], { phase: "move", die: 2 });
    const step = rules.forfeit(state, 2, dice());
    expect([step.state.turn, step.state.phase, step.state.die, step.newTurn]).toEqual([0, "move", 2, undefined]);
  });

  it("ends the match, with no extra roll, when the last pawn arrives with a 6", () => {
    const step = act(position([[50, 56, 56, 56], YARD]), 0, roll, dice(6));
    expect(rules.result(step.state)?.reason).toBe("normal");
    expect([step.state.phase, rules.legalIntents(step.state, 0)]).toEqual(["over", null]);
  });

  it("hands on a clean turn when who leaves had still to choose a pawn", () => {
    const state = position([[3, 10, -1, -1], YARD, YARD], { phase: "move", die: 4, sixes: 1 });
    const step = rules.forfeit(state, 0, dice());
    expect(step.state).toMatchObject({ turn: 1, phase: "roll", die: null, sixes: 0 });
    expect(step.newTurn).toEqual({ delayMs: 0 });
  });

  it("goes on while two remain and gives the match to the last of four", () => {
    const two = rules.forfeit(rules.forfeit(position([YARD, YARD, YARD, YARD]), 0, dice()).state, 2, dice()).state;
    expect([rules.result(two), rules.toAct(two)]).toEqual([null, [1]]);
    const one = rules.forfeit(two, 3, dice()).state;
    expect(rules.result(one)).toMatchObject({
      reason: "forfeit",
      seats: [{ outcome: "loss" }, { outcome: "win" }, { outcome: "loss" }, { outcome: "loss" }],
    });
  });

  it("gives the match to the last one", () => {
    const step = rules.forfeit(position([YARD, [56, 4, -1, -1]]), 0, dice());
    expect(rules.result(step.state)).toEqual({
      reason: "forfeit",
      seats: [
        { seat: 0, outcome: "loss", score: 0 },
        { seat: 1, outcome: "win", score: 1 },
      ],
    });
  });
});

describe("timeout", () => {
  it("rolls", () => {
    const step = rules.timeout(position([YARD, YARD]), 0, dice(2));
    expect(step.events[0]).toEqual({ type: "roll", seat: 0, value: 2 });
  });

  it("moves the pawn furthest ahead", () => {
    const step = rules.timeout(position([[3, 20, 7, -1], YARD], { phase: "move", die: 2 }), 0, dice());
    expect(step.events[0]).toEqual({ type: "move", seat: 0, pawn: 1, from: 20, to: 22 });
  });

  it("does nothing for who is not to act", () => {
    const state = position([YARD, YARD]);
    expect(rules.timeout(state, 1, dice())).toEqual({ state, events: [] });
  });
});

describe("intents", () => {
  it.each([
    null,
    "roll",
    [],
    {},
    { type: "roll", value: 6 },
    { type: "move" },
    { type: "move", pawn: -1 },
    { type: "move", pawn: 4 },
    { type: "move", pawn: 1.5 },
    { type: "move", pawn: Number.NaN },
    { type: "move", pawn: "1" },
    { type: "move", pawn: 0, to: 56 },
    { type: "skip" },
  ])("refuses %j as bad", (intent) => {
    expect(refused(position([YARD, YARD]), 0, intent)).toBe("bad_intent");
  });

  it("refuses a move before the roll and anyone out of turn", () => {
    const state = position([[0, 0], [0, 0]], { mode: "ludo-rapido" });
    expect(refused(state, 0, move(0))).toBe("illegal_move");
    expect(refused(state, 1, roll)).toBe("not_your_turn");
  });
});

describe("whole seeded matches", () => {
  it.each([
    ["ludo", 2],
    ["ludo", 3],
    ["ludo", 4],
    ["ludo-rapido", 2],
    ["ludo-rapido", 4],
  ] as const)("%s with %i seats ends and keeps every pawn", (mode, players) => {
    for (let seed = 1; seed <= 80; seed++) {
      const random = seeded(seed);
      const choose = seeded(seed * 31 + 1);
      const seats = Array.from({ length: players }, (_, seat) => seat);
      let { state } = rules.init({ mode, seats }, random);
      const centre = seats.map(() => 0);

      for (let moves = 0; !rules.result(state); moves++) {
        // Plain checks: an `expect` for each of some 100,000 moves is what makes such a test slow.
        const check = (ok: boolean, what: string) => {
          if (!ok) throw new Error(`${what}: seed ${seed}, move ${moves}`);
        };
        check(moves < 5_000, "no end");
        freeze(state);
        const [seat] = rules.toAct(state);
        const legal = rules.legalIntents(state, seat!)!;
        const options = legal.roll ? [roll] : legal.pawns.map(move);
        check(options.length > 0, "nothing to do");
        check(options.every((option) => rules.apply(state, seat!, option, dice(1)).ok), "a legal intent was refused");

        const leaves = players > 2 && choose.randomInt(400) === 0;
        const step = leaves
          ? rules.forfeit(state, seat!, random)
          : choose.randomInt(10) === 0
            ? rules.timeout(state, seat!, random)
            : rules.apply(state, seat!, options[choose.randomInt(options.length)]!, random);
        if ("error" in step) throw new Error(step.error);
        state = step.state;
        const events: LudoEvent[] = step.events;
        check(events.every((event) => event.type !== "roll" || [1, 2, 3, 4, 5, 6].includes(event.value)), "bad die");

        // No two colours share a track cell outside the safe ones.
        const owners = new Map<number, number>();
        rules.publicView(state).players.forEach((player, index) => {
          check(player.pawns.length === (mode === "ludo" ? 4 : 2), "pawns lost");
          check(player.pawns.every((pos) => Number.isInteger(pos) && pos >= -1 && pos <= 56), "bad position");
          const home = player.pawns.filter((pos) => pos === 56).length;
          check(home >= centre[index]!, "a pawn left the centre");
          centre[index] = home;
          for (const pos of player.pawns) {
            const cell = cellOf(player.colour, pos);
            if (cell === null || SAFE_CELLS.includes(cell)) continue;
            check((owners.get(cell) ?? player.seat) === player.seat, "two colours on a cell");
            owners.set(cell, player.seat);
          }
        });
      }
      expect(rules.seatView(state, 0)).toBeNull();
      expect(rules.result(state)!.seats.filter((entry) => entry.outcome === "win")).toHaveLength(1);
    }
  }, 60_000);
});
