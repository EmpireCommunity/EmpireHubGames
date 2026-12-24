import type { RulesContext } from "@empirehub/shared-types";
import { describe, expect, it } from "vitest";

import { legalMoves, playMove, START } from "./board.ts";
import type { BoardMove } from "./board.ts";
import { rules } from "./rules.ts";
import type { CheckersState, Color, Mode } from "./types.ts";

const ctx: RulesContext = { randomInt: () => 0 };

/** Frozen so that any mutation of an input state throws. */
function freeze<T>(value: T): T {
  if (typeof value === "object" && value !== null) Object.values(value).forEach(freeze);
  return Object.freeze(value);
}

const square = (name: string) => (Number(name[1]) - 1) * 8 + name.charCodeAt(0) - "a".charCodeAt(0);
/** "a1 c3 e5" as squares. */
const path = (names: string) => names.split(" ").map(square);
const move = (names: string) => ({ type: "move", path: path(names) });

/** `w`/`b` are men, `W`/`B` kings, each a list of square names. */
type Pieces = Partial<Record<"w" | "W" | "b" | "B", string>>;

function boardOf(pieces: Pieces): string {
  const board = Array<string>(64).fill(".");
  for (const [piece, names] of Object.entries(pieces)) for (const at of path(names)) board[at] = piece;
  return board.join("");
}

/** A hand-made position with seat 0 as white. */
function position(pieces: Pieces, overrides: Partial<CheckersState> = {}): CheckersState {
  const board = boardOf(pieces);
  const turn = overrides.turn ?? "w";
  return freeze({
    mode: "brasileira",
    white: 0,
    black: 1,
    board,
    turn,
    lastMove: null,
    positions: [`${board}${turn}`],
    quietPlies: 0,
    diagonalPlies: 0,
    result: null,
    ...overrides,
  });
}

const paths = (state: CheckersState, seat = 0) => rules.legalIntents(state, seat);
const sorted = (list: number[][] | null) => (list ?? []).map(String).sort();
const expectPaths = (state: CheckersState, ...expected: string[]) =>
  expect(sorted(paths(state))).toEqual(sorted(expected.map(path)));

function applied(state: CheckersState, names: string, seat = 0) {
  const result = rules.apply(state, seat, move(names), ctx);
  if (!result.ok) throw new Error(`${names}: ${result.error}`);
  return result;
}

const outcomes = (state: CheckersState) => rules.result(state)?.seats.map((entry) => entry.outcome);

describe("move generation", () => {
  // Published counts for Brazilian draughts, checked there against pydraughts:
  // https://github.com/czlonkowski/polish-draughts-java (README, "Perft"). A move is its ends and the pieces it takes,
  // so two routes of one capture count once.
  it("matches the perft table from the opening", () => {
    const identity = (m: BoardMove) => `${m.path[0]}>${m.path.at(-1)}x${[...m.captured].sort((a, b) => a - b)}`;
    function perft(board: string, color: Color, depth: number): number {
      const moves = [...new Map(legalMoves(board, color).map((m) => [identity(m), m])).values()];
      if (depth === 1) return moves.length;
      return moves.reduce((sum, m) => sum + perft(playMove(board, m).board, color === "w" ? "b" : "w", depth - 1), 0);
    }
    const counts = [1, 2, 3, 4, 5, 6, 7, 8].map((depth) => perft(START, "w", depth));
    expect(counts).toEqual([7, 49, 302, 1469, 7473, 37628, 187302, 907830]);
  }, 60_000);

  it.each([
    ["two men over one", { b: "b4 d4 f6" }],
    ["two men over one king: kind does not count", { B: "b4", b: "d4 f6" }],
  ])("forces the majority capture: %s", (_name, black) => {
    expectPaths(position({ w: "c3", ...black }), "c3 e5 g7");
  });

  it("lets a man capture backwards", () => {
    expectPaths(position({ w: "c5", b: "b4" }), "c5 a3");
  });

  it("lets a king capture from a distance and pick any landing square", () => {
    expectPaths(position({ W: "a1", b: "c3" }), "a1 d4", "a1 e5", "a1 f6", "a1 g7", "a1 h8");
  });

  it("makes the king land where the capture can go on", () => {
    expectPaths(position({ W: "a1", b: "c3 f4" }), "a1 e5 g3", "a1 e5 h2");
  });

  it("keeps captured pieces on the board until the move ends (Turkish strike)", () => {
    // Were e3 lifted at once, the king would come back through it and take f2 as a fourth piece.
    const state = position({ W: "c1", b: "e3 f6 d6 f2" });
    expectPaths(state, "c1 g5 e7 c5", "c1 g5 e7 b4", "c1 g5 e7 a3");
    const after = applied(state, "c1 g5 e7 a3");
    expect(after.state.board).toBe(boardOf({ W: "a3", b: "f2" }));
    expect(after.events).toEqual([
      { type: "move", seat: 0, path: path("c1 g5 e7 a3"), captured: path("e3 f6 d6"), promoted: false },
    ]);
  });

  it("does not crown a man that only passes through the last row", () => {
    const after = applied(position({ w: "b6", b: "c7 e7 h2" }), "b6 d8 f6");
    expect(after.state.board).toBe(boardOf({ w: "f6", b: "h2" }));
    expect(after.state.lastMove?.promoted).toBe(false);
  });

  it.each([
    ["a capture", { w: "b6", b: "c7 h2" }, "b6 d8"],
    ["a simple move", { w: "c7", b: "h2" }, "c7 d8"],
  ])("crowns a man that stops on the last row after %s", (_name, pieces, names) => {
    const after = applied(position(pieces), names);
    expect(after.state.board[square("d8")]).toBe("W");
    expect(after.state.lastMove?.promoted).toBe(true);
  });

  it("crowns black on the first row", () => {
    const after = applied(position({ w: "a5", b: "c3 d2" }, { turn: "b" }), "d2 e1", 1);
    expect(after.state.board[square("e1")]).toBe("B");
  });
});

describe("illegal intents", () => {
  const state = position({ w: "c3 g1", b: "b4 d4 f6" });

  it.each([
    ["not the seat in turn", 1, move("f6 e5"), "not_your_turn"],
    ["an unknown seat", 5, move("c3 e5 g7"), "not_your_turn"],
    ["a simple move while a capture exists", 0, move("g1 h2"), "illegal_move"],
    ["a smaller capture", 0, move("c3 a5"), "illegal_move"],
    ["half of a capture", 0, move("c3 e5"), "illegal_move"],
    ["a path from an empty square", 0, move("a1 b2"), "illegal_move"],
  ])("rejects %s", (_name, seat, intent, error) => {
    expect(rules.apply(state, seat, intent, ctx)).toEqual({ ok: false, error });
  });

  it.each([
    null,
    undefined,
    "move",
    7,
    [],
    {},
    { type: "jump", path: [18, 36] },
    { type: "move" },
    { type: "move", path: "c3 e5" },
    { type: "move", path: [18] },
    { type: "move", path: new Array(2) },
    { type: "move", path: new Array(1_000).fill(0) },
    { type: "move", path: [18, NaN] },
    { type: "move", path: [18, Infinity] },
    { type: "move", path: [18, 36.5] },
    { type: "move", path: [-1, 36] },
    { type: "move", path: [18, 64] },
    { type: "move", path: ["18", "36"] },
    { type: "move", path: [18, 36, 54], extra: true },
  ])("answers bad_intent to %j without throwing", (intent) => {
    expect(rules.apply(state, 0, intent, ctx)).toEqual({ ok: false, error: "bad_intent" });
  });
});

describe("winning", () => {
  it.each([
    ["brasileira", ["win", "loss"]],
    ["relampago", ["win", "loss"]],
    ["perde-ganha", ["loss", "win"]],
  ] as const)("in %s, taking the last piece", (mode, expected) => {
    const after = applied(position({ w: "c3", b: "d4" }, { mode }), "c3 e5");
    expect(rules.result(after.state)?.reason).toBe("normal");
    expect(outcomes(after.state)).toEqual(expected);
    expect(rules.toAct(after.state)).toEqual([]);
    expect(rules.apply(after.state, 1, move("a1 b2"), ctx)).toEqual({ ok: false, error: "illegal_move" });
  });

  it.each([
    ["brasileira", ["win", "loss"]],
    ["relampago", ["win", "loss"]],
    ["perde-ganha", ["loss", "win"]],
  ] as const)("in %s, leaving the other side without a move", (mode, expected) => {
    const after = applied(position({ w: "a1 g1 g3 f4", b: "h2" }, { mode }), "a1 b2");
    expect(outcomes(after.state)).toEqual(expected);
  });

  it.each([
    ["brasileira", ["win", "loss"]],
    ["perde-ganha", ["loss", "win"]],
  ] as const)("in %s, by the move played at the end of the time", (mode, expected) => {
    expect(outcomes(rules.timeout(position({ w: "c3", b: "d4" }, { mode }), 0, ctx).state)).toEqual(expected);
  });

  it("counts before a draw limit reached on the same move", () => {
    // The fifteenth king-only move also leaves h2 without a move.
    const positions = Array.from({ length: 30 }, (_, i) => `earlier ${i}`);
    const after = applied(position({ W: "a1", w: "g1", b: "h2" }, { positions }), "a1 b2");
    expect(outcomes(after.state)).toEqual(["win", "loss"]);
    expect(after.events).toHaveLength(1);
  });

  it.each(["brasileira", "relampago", "perde-ganha"] as const)("goes to the player who stays in %s", (mode) => {
    const state = position({ w: "c3", b: "f6" }, { mode });
    const left = rules.forfeit(state, 0, ctx);
    expect(rules.result(left.state)?.reason).toBe("forfeit");
    expect(outcomes(left.state)).toEqual(["loss", "win"]);
    expect(rules.forfeit(left.state, 1, ctx)).toEqual({ state: left.state, events: [] });
    expect(rules.forfeit(state, 9, ctx)).toEqual({ state, events: [] });
  });
});

describe("timeout", () => {
  it.each(["brasileira", "perde-ganha"] as const)("plays the first legal move in %s", (mode) => {
    const state = position({ w: "c3", b: "f6" }, { mode });
    const after = rules.timeout(state, 0, ctx);
    expect(after.state.lastMove?.path).toEqual(paths(state)![0]);
    expect(after.state.turn).toBe("b");
  });

  it("loses the match in relampago, with the board untouched", () => {
    const state = position({ w: "c3", b: "f6" }, { mode: "relampago" });
    const after = rules.timeout(state, 0, ctx);
    expect(rules.result(after.state)?.reason).toBe("timeout");
    expect(outcomes(after.state)).toEqual(["loss", "win"]);
    expect(after.state.board).toBe(state.board);
  });

  it("does nothing for the seat that is not in turn", () => {
    const state = position({ w: "c3", b: "f6" }, { mode: "relampago" });
    expect(rules.timeout(state, 1, ctx)).toEqual({ state, events: [] });
  });
});

describe("draws", () => {
  it("draws on the third occurrence of a position, with the same player to move", () => {
    let state = position({ W: "c1", B: "f8" });
    const cycle = ["c1 b2", "f8 e7", "b2 c1", "e7 f8"];
    for (let ply = 0; ply < 8; ply++) {
      expect(rules.result(state)).toBeNull();
      state = freeze(applied(state, cycle[ply % 4]!, ply % 2).state);
    }
    expect(rules.result(state)?.reason).toBe("draw");
    expect(outcomes(state)).toEqual(["draw", "draw"]);
  });

  const earlier = (count: number) => Array.from({ length: count }, (_, i) => `earlier ${i}`);
  const mixed = { W: "c1", w: "h2", B: "f8", b: "a7" };

  it("draws after 15 moves each with kings only", () => {
    const at = (count: number) => applied(position(mixed, { positions: earlier(count) }), "c1 d2").state;
    expect(rules.result(at(29))).toBeNull();
    expect(rules.result(at(30))?.reason).toBe("draw");
  });

  it("starts the king and repetition count again after a man moves or a capture", () => {
    const after = applied(position(mixed, { positions: earlier(30) }), "h2 g3").state;
    expect(rules.result(after)).toBeNull();
    expect(after.positions).toHaveLength(1);
  });

  it.each([
    ["two kings against one, 5 moves", { W: "c1 e1", B: "f8" }, 10, 0],
    ["a king and a man against one, 5 moves", { W: "c1", w: "a3", B: "f8" }, 10, 0],
    ["three kings against one, 15 moves", { W: "c1 e1 g1", B: "f8" }, 30, 0],
    ["three kings against one on the long diagonal, 5 moves", { W: "c1 e1 g1", B: "h8" }, 30, 10],
    ["four pieces with kings on both sides, 30 moves", mixed, 60, 0],
    ["five pieces with kings on both sides, 30 moves", { ...mixed, w: "h2 h4" }, 60, 0],
    ["six pieces with kings on both sides, 60 moves", { ...mixed, w: "h2 h4", b: "a7 a5" }, 120, 0],
    ["seven pieces with kings on both sides, 60 moves", { ...mixed, w: "h2 h4", b: "a7 a5 b8" }, 120, 0],
  ])("draws %s", (_name, pieces, limit, diagonal) => {
    // One of the two counters is about to reach its limit; the other stays well short of its own.
    const at = (short: number) =>
      applied(
        position(pieces, {
          quietPlies: diagonal ? 0 : limit - short,
          diagonalPlies: diagonal ? diagonal - short : 0,
        }),
        "c1 d2",
      ).state;
    expect(rules.result(at(2))).toBeNull();
    expect(rules.result(at(1))?.reason).toBe("draw");
  });

  it("does not apply the lone king endings in perde-ganha", () => {
    const state = position({ W: "c1 e1", B: "f8" }, { mode: "perde-ganha", quietPlies: 20 });
    expect(rules.result(applied(state, "c1 d2").state)).toBeNull();
    const three = position({ W: "c1 e1 g1", B: "h8" }, { mode: "perde-ganha", quietPlies: 29, diagonalPlies: 9 });
    expect(rules.result(applied(three, "c1 d2").state)).toBeNull();
  });

  it("counts the long diagonal move by move", () => {
    let state = position({ W: "c1 e1 g1", B: "h8" });
    const moves = ["c1 d2", "h8 g7", "e1 f2", "g7 h8", "g1 h2", "h8 g7", "d2 c1", "g7 h8", "f2 e1", "h8 g7"];
    for (const [ply, names] of moves.entries()) {
      expect(rules.result(state)).toBeNull();
      state = freeze(applied(state, names, ply % 2).state);
    }
    expect(rules.result(state)?.reason).toBe("draw");
  });

  it("starts the long diagonal count again when the lone king leaves it", () => {
    const state = position({ W: "c1 e1 g1", B: "d4" }, { turn: "b", diagonalPlies: 9 });
    const after = applied(state, "d4 c5", 1).state;
    expect(after.diagonalPlies).toBe(0);
    expect(rules.result(after)).toBeNull();
  });

  it("starts the material count again after a capture or a crowning", () => {
    const crowned = applied(position({ W: "a1", w: "c7", B: "h6" }, { quietPlies: 9 }), "c7 d8").state;
    expect(crowned.quietPlies).toBe(0);
    expect(rules.result(crowned)).toBeNull();
  });
});

describe("why a match was drawn", () => {
  const drawEvents = (state: CheckersState) => applied(state, "c1 d2").events.slice(1);
  const current = `${boardOf({ W: "d2", B: "f8" })}b`;
  const kingsOnly = Array.from({ length: 30 }, (_, i) => `earlier ${i}`);

  it.each([
    ["repetition", position({ W: "c1", B: "f8" }, { positions: [current, current] })],
    ["king_moves", position({ W: "c1", w: "h2", B: "f8", b: "a7" }, { positions: kingsOnly })],
    ["material", position({ W: "c1", w: "h2", B: "f8", b: "a7" }, { quietPlies: 59 })],
    ["endgame", position({ W: "c1 e1", B: "f8" }, { quietPlies: 9 })],
  ])("says %s after the last move", (reason, state) => {
    expect(drawEvents(state)).toEqual([{ type: "draw", reason }]);
  });

  it.each([
    ["repetition", { positions: [current, current] }],
    ["king_moves", { positions: kingsOnly }],
    ["material", { quietPlies: 59 }],
  ])("keeps the %s draw in perde-ganha", (reason, counters) => {
    const pieces: Pieces = reason === "repetition" ? { W: "c1", B: "f8" } : { W: "c1", w: "h2", B: "f8", b: "a7" };
    expect(drawEvents(position(pieces, { mode: "perde-ganha", ...counters }))).toEqual([{ type: "draw", reason }]);
  });

  it("says nothing on a move that draws nothing, and also speaks after a timeout", () => {
    expect(drawEvents(position({ W: "c1", B: "f8" }))).toEqual([]);
    const state = position({ W: "c1", B: "f8" }, { quietPlies: 9 });
    expect(rules.timeout(state, 0, ctx).events.map((event) => event.type)).toEqual(["move", "draw"]);
  });
});

describe("a whole match", () => {
  /** Deterministic choice (Park-Miller). */
  function chooser(seed: number) {
    let value = seed;
    return (length: number) => {
      value = (value * 48_271) % 2_147_483_647;
      return value % length;
    };
  }

  it.each(["brasileira", "relampago", "perde-ganha"] satisfies Mode[])("is playable to the end in %s", (mode) => {
    for (let seed = 1; seed <= 30; seed++) {
      const pick = chooser(seed);
      let { state } = rules.init({ mode, seats: [3, 1] }, ctx);
      expect([state.white, state.black]).toEqual([1, 3]);
      for (let ply = 0; !rules.result(state); ply++) {
        expect(ply).toBeLessThan(1_000);
        const [seat] = rules.toAct(freeze(state));
        const options = paths(state, seat)!;
        const result = rules.apply(state, seat!, { type: "move", path: options[pick(options.length)] }, ctx);
        if (!result.ok) throw new Error(result.error);
        state = result.state;
        expect(rules.publicView(state).board).toBe(state.board);
      }
      expect(rules.legalIntents(state, 1)).toBeNull();
    }
  });
});

describe("who opens", () => {
  it.each(["brasileira", "relampago", "perde-ganha"] as const)("gives white to `first` in %s", (mode) => {
    const { state } = rules.init({ mode, seats: [3, 1], first: 3 }, ctx);
    expect(rules.publicView(state)).toMatchObject({ white: 3, black: 1 });
    expect(rules.toAct(state)).toEqual([3]);
  });

  it("is the lowest chair without `first`", () => {
    const { state } = rules.init({ mode: "brasileira", seats: [3, 1] }, ctx);
    expect(rules.publicView(state)).toMatchObject({ white: 1, black: 3 });
  });

  it("refuses a `first` that is not seated", () => {
    expect(() => rules.init({ mode: "brasileira", seats: [0, 1], first: 2 }, ctx)).toThrow("invalid checkers setup");
  });
});
