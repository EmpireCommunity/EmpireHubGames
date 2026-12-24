import type { RulesContext } from "@empirehub/shared-types";
import { Chess } from "chess.js";
import { describe, expect, it } from "vitest";

import { legalMoves, rules } from "./rules.ts";
import type { ChessState } from "./types.ts";

const ctx: RulesContext = { randomInt: () => 0 };

/** Frozen so that any mutation of an input state throws. */
function freeze<T>(value: T): T {
  if (typeof value === "object" && value !== null) Object.values(value).forEach(freeze);
  return Object.freeze(value);
}

const start = (mode = "xadrez") => freeze(rules.init({ mode, seats: [0, 1], first: 0 }, ctx).state);

/** A hand-made position with seat 0 as white. */
function position(fen: string): ChessState {
  return freeze({ ...rules.init({ mode: "xadrez", seats: [0, 1], first: 0 }, ctx).state, fen, positions: [fen.split(" ", 4).join(" ")] });
}

function play(state: ChessState, moves: string) {
  let last = { state, events: [] as ReturnType<typeof rules.timeout>["events"] };
  for (const move of moves.split(" ")) {
    const [seat] = rules.toAct(last.state);
    const applied = rules.apply(last.state, seat!, { type: "move", move }, ctx);
    if (!applied.ok) throw new Error(`${move}: ${applied.error}`);
    last = { state: freeze(applied.state), events: applied.events };
  }
  return last;
}

const view = (state: ChessState) => rules.publicView(state);
const outcomes = (state: ChessState) => rules.result(state)?.seats.map((entry) => entry.outcome);

describe("setup", () => {
  it("has the two bank clocks of the contract, the main mode first", () => {
    expect(rules.modes.map((mode) => [mode.id, mode.clock])).toEqual([
      ["xadrez", { kind: "bank", bankMs: 600_000, incrementMs: 0 }],
      ["xadrez-relampago", { kind: "bank", bankMs: 180_000, incrementMs: 2_000 }],
    ]);
  });

  it("gives white to `first`, and draws the colours without it", () => {
    const second = rules.init({ mode: "xadrez", seats: [2, 5], first: 5 }, ctx).state;
    expect([second.white, second.black, rules.toAct(second)]).toEqual([5, 2, [5]]);
    expect(rules.init({ mode: "xadrez", seats: [2, 5] }, { randomInt: () => 1 }).state.white).toBe(5);
    expect(rules.init({ mode: "xadrez", seats: [2, 5] }, ctx).state.white).toBe(2);
  });

  it.each([
    ["an unknown mode", { mode: "blitz", seats: [0, 1] }],
    ["one seat", { mode: "xadrez", seats: [0] }],
    ["the same seat twice", { mode: "xadrez", seats: [1, 1] }],
    ["a `first` that is not seated", { mode: "xadrez", seats: [0, 1], first: 2 }],
  ])("refuses %s", (_name, setup) => {
    expect(() => rules.init(setup, ctx)).toThrow("invalid chess setup");
  });

  it("starts with the board of the contract and twenty moves for white only", () => {
    const state = start();
    expect(view(state)).toEqual({
      mode: "xadrez",
      board: "rnbqkbnrpppppppp................................PPPPPPPPRNBQKBNR",
      white: 0,
      black: 1,
      turn: 0,
      check: null,
      last: null,
      captured: { white: "", black: "" },
      history: [],
      moves: 0,
      end: null,
    });
    expect(rules.legalIntents(state, 0)).toHaveLength(20);
    expect(rules.legalIntents(state, 1)).toBeNull();
    expect(rules.seatView(state, 0)).toBeNull();
  });
});

describe("intents", () => {
  it.each([
    null,
    "e2e4",
    [],
    {},
    { type: "move" },
    { type: "resign", move: "e2e4" },
    { type: "move", move: 12 },
    { type: "move", move: "e2-e4" },
    { type: "move", move: "E2E4" },
    { type: "move", move: "e7e8k" },
    { type: "move", move: "e2e4", extra: 1 },
  ])("answers bad_intent to %j", (intent) => {
    expect(rules.apply(start(), 0, intent, ctx)).toEqual({ ok: false, error: "bad_intent" });
  });

  it("refuses an illegal move and a move out of turn", () => {
    expect(rules.apply(start(), 0, { type: "move", move: "e2e5" }, ctx)).toEqual({ ok: false, error: "illegal_move" });
    expect(rules.apply(start(), 1, { type: "move", move: "e7e5" }, ctx)).toEqual({ ok: false, error: "not_your_turn" });
  });

  it("does not let a pinned piece leave its king", () => {
    const state = position("4k3/4r3/8/8/8/8/4B3/4K3 w - - 0 1");
    expect(rules.legalIntents(state, 0)!.filter((move) => move.startsWith("e2"))).toEqual([]);
  });
});

describe("move generation", () => {
  // Castling both ways, en passant, promotions with and without capture, pins and checks.
  it.each([
    "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
    "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1",
    "rnbqkbnr/ppp1p1pp/8/3pPp2/8/8/PPPP1PPP/RNBQKBNR w KQkq f6 0 3",
    "4k3/8/8/8/8/8/3p4/R3K2R b - - 0 1",
  ])("lists the moves the public method of chess.js lists, in %s", (fen) => {
    const published = new Chess(fen).moves({ verbose: true }).map((move) => move.lan);
    expect(legalMoves(fen)).toEqual(published);
  });
});

describe("special moves", () => {
  it("moves the rook when castling, on both sides", () => {
    const short = play(position("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1"), "e1g1");
    expect(short.events[0]).toMatchObject({ san: "O-O", castle: { from: "h1", to: "f1" }, piece: "K" });
    const long = play(short.state, "e8c8");
    expect(long.events[0]).toMatchObject({ castle: { from: "a8", to: "d8" }, piece: "k" });
    expect(view(long.state).board.slice(0, 8)).toBe("..kr...r");
  });

  it("forbids castling through an attacked square", () => {
    const state = position("4kr2/8/8/8/8/8/8/R3K2R w KQ - 0 1");
    const moves = rules.legalIntents(state, 0)!;
    expect(moves).toContain("e1c1");
    expect(moves).not.toContain("e1g1");
  });

  it("takes en passant only right after the double step", () => {
    const ready = play(start(), "e2e4 a7a6 e4e5 d7d5").state;
    expect(rules.legalIntents(ready, 0)).toContain("e5d6");
    const taken = play(ready, "e5d6");
    expect(taken.events[0]).toMatchObject({ san: "exd6", capture: { square: "d5", piece: "p" } });
    expect(view(taken.state).captured).toEqual({ white: "", black: "p" });
    expect(rules.legalIntents(play(ready, "h2h3 a6a5").state, 0)).not.toContain("e5d6");
  });

  it("promotes to any of the four pieces", () => {
    const state = position("8/P6k/8/8/8/8/7K/8 w - - 0 1");
    expect(rules.legalIntents(state, 0)!.filter((move) => move.startsWith("a7")).sort()).toEqual(
      ["a7a8b", "a7a8n", "a7a8q", "a7a8r"],
    );
    expect(rules.apply(state, 0, { type: "move", move: "a7a8" }, ctx)).toEqual({ ok: false, error: "illegal_move" });
    const after = play(state, "a7a8n");
    expect(after.events[0]).toMatchObject({ promotion: "n", piece: "P" });
    expect(view(after.state).board[0]).toBe("N");
  });

  it("shows the king in check", () => {
    const after = play(start(), "e2e4 d7d6 f1b5");
    expect(after.events[0]).toMatchObject({ san: "Bb5+", check: true });
    expect(view(after.state).check).toBe("e8");
    expect(rules.result(after.state)).toBeNull();
  });
});

describe("the end", () => {
  it("is mate: the mover wins and nobody moves again", () => {
    const after = play(start(), "f2f3 e7e5 g2g4 d8h4");
    expect(after.state.end).toBe("mate");
    expect(rules.result(after.state)?.reason).toBe("normal");
    expect(outcomes(after.state)).toEqual(["loss", "win"]);
    expect(rules.toAct(after.state)).toEqual([]);
    expect(rules.legalIntents(after.state, 0)).toBeNull();
    expect(rules.apply(after.state, 0, { type: "move", move: "a2a3" }, ctx)).toEqual({ ok: false, error: "illegal_move" });
    // A late timer or a leave must not rewrite it.
    expect(rules.timeout(after.state, 0, ctx)).toEqual({ state: after.state, events: [] });
    expect(rules.forfeit(after.state, 1, ctx)).toEqual({ state: after.state, events: [] });
  });

  it.each([
    ["stalemate", "7k/8/5QK1/8/8/8/8/8 w - - 0 1", "f6f7"],
    ["material", "7k/8/8/8/8/8/1r6/K7 w - - 0 1", "a1b2"],
    ["fifty", "7k/8/8/8/8/8/R7/K7 w - - 99 80", "a2b2"],
  ])("is a draw by %s", (end, fen, move) => {
    const after = play(position(fen), move);
    expect(after.state.end).toBe(end);
    expect(rules.result(after.state)?.reason).toBe("draw");
    expect(outcomes(after.state)).toEqual(["draw", "draw"]);
  });

  it("counts mate before the fifty moves", () => {
    expect(play(position("7k/8/6K1/8/8/8/8/R7 w - - 99 80"), "a1a8").state.end).toBe("mate");
  });

  it("is a draw at the third time a position comes, not the second", () => {
    const shuffle = "g1f3 g8f6 f3g1 f6g8";
    const twice = play(start(), shuffle).state;
    expect(rules.result(twice)).toBeNull();
    const thrice = play(twice, shuffle).state;
    expect(thrice.end).toBe("repetition");
    expect(rules.result(thrice)?.reason).toBe("draw");
  });

  it("counts a position right after a double step that nobody can take en passant", () => {
    const shuffle = "g1f3 g8f6 f3g1 f6g8";
    expect(play(start(), `e2e4 e7e5 ${shuffle} ${shuffle}`).state.end).toBe("repetition");
  });

  it("starts the fifty moves again on a capture at the last moment", () => {
    expect(play(position("7k/8/8/8/8/8/R5r1/K7 w - - 99 80"), "a2g2").state.end).toBeNull();
  });

  it("forgets the positions after a capture or a pawn move", () => {
    const after = play(start(), "g1f3 g8f6 e2e4");
    expect(after.state.positions).toHaveLength(1);
  });

  it("does not take positions with different castling rights for the same one", () => {
    // The kings walk out and back twice: the first position had the right to castle, the later ones do not.
    const walk = "e1d1 e8d8 d1e1 d8e8";
    const after = play(position("4k2r/8/8/8/8/8/8/4K2R w Kk - 0 1"), `${walk} ${walk}`);
    expect(rules.result(after.state)).toBeNull();
  });
});

describe("flag, leaving", () => {
  it.each([
    ["has a pawn", "7k/8/8/8/8/8/P7/K7 b - - 0 1", true],
    ["has only the king", "7k/7p/8/8/8/8/8/K7 b - - 0 1", false],
    ["has a lone knight against a bare king", "7k/8/8/8/8/8/8/KN6 b - - 0 1", false],
    ["has a lone knight against a queen", "6qk/8/8/8/8/8/8/KN6 b - - 0 1", false],
    ["has a lone knight against a pawn", "7k/7p/8/8/8/8/8/KN6 b - - 0 1", true],
    ["has a lone bishop against a rook", "6rk/8/8/8/8/8/8/KB6 b - - 0 1", false],
    ["has a lone bishop against a pawn", "7k/7p/8/8/8/8/8/KB6 b - - 0 1", true],
    ["has two knights", "7k/8/8/8/8/8/8/KNN5 b - - 0 1", true],
    ["has both bishops", "7k/8/8/8/8/8/8/KBB5 b - - 0 1", true],
    ["has a lone bishop against one of the other colour", "5b1k/8/8/8/8/8/8/KB6 b - - 0 1", true],
    ["has a lone bishop against one of its own colour", "6bk/8/8/8/8/8/8/KB6 b - - 0 1", false],
  ])("black's time runs out and white %s", (_name, fen, wins) => {
    const state = position(fen);
    const after = rules.timeout(state, 1, ctx).state;
    expect(rules.result(after)?.reason).toBe("timeout");
    expect(outcomes(after)).toEqual(wins ? ["win", "loss"] : ["draw", "draw"]);
  });

  it("gives black with a lone knight the win over a white pawn when white's time runs out", () => {
    const after = rules.timeout(position("7K/7P/8/8/8/8/8/kn6 w - - 0 1"), 0, ctx).state;
    expect(outcomes(after)).toEqual(["loss", "win"]);
  });

  it("gives the game to a bare king when the other side leaves", () => {
    expect(outcomes(rules.forfeit(position("7k/8/8/8/8/8/8/KQ6 w - - 0 1"), 0, ctx).state)).toEqual(["loss", "win"]);
  });

  it("ignores the time of the seat that is not to move", () => {
    const state = start();
    expect(rules.timeout(state, 1, ctx)).toEqual({ state, events: [] });
  });

  it("takes leaving as resigning, once", () => {
    const left = rules.forfeit(start(), 0, ctx).state;
    expect(rules.result(left)?.reason).toBe("forfeit");
    expect(outcomes(left)).toEqual(["loss", "win"]);
    expect(rules.forfeit(left, 1, ctx)).toEqual({ state: left, events: [] });
    const state = start();
    expect(rules.forfeit(state, 9, ctx)).toEqual({ state, events: [] });
  });
});

/** A small seeded generator (mulberry32), so that a failing match can be replayed. */
function seeded(seed: number): RulesContext {
  let value = seed >>> 0;
  return {
    randomInt(maxExclusive) {
      value = (value + 0x6d2b79f5) >>> 0;
      let mixed = Math.imul(value ^ (value >>> 15), 1 | value);
      mixed ^= mixed + Math.imul(mixed ^ (mixed >>> 7), 61 | mixed);
      return (((mixed ^ (mixed >>> 14)) >>> 0) % maxExclusive);
    },
  };
}

describe("seeded matches", () => {
  // Seeds picked for being the short ones that reach each way a match ends on the board; about 1000 plies in all.
  it("end by the rules, list the moves chess.js lists and keep the state plain JSON", () => {
    const ends = [144, 23, 13, 41, 34].map((seed) => {
      const random = seeded(seed);
      let { state } = rules.init({ mode: "xadrez", seats: [0, 1] }, random);
      while (!rules.result(state)) {
        const [seat] = rules.toAct(state);
        const legal = rules.legalIntents(state, seat!)!;
        if (state.moves % 10 === 0) {
          expect(legal).toEqual(new Chess(state.fen).moves({ verbose: true }).map((move) => move.lan));
        }
        const applied = rules.apply(state, seat!, { type: "move", move: legal[random.randomInt(legal.length)] }, random);
        if (!applied.ok) throw new Error(`seed ${seed}: ${applied.error}`);
        state = applied.state;
        expect(state.moves).toBeLessThan(2000);
      }
      expect(JSON.parse(JSON.stringify(state))).toEqual(state);
      return state.end;
    });
    expect(ends).toEqual(["mate", "fifty", "stalemate", "material", "repetition"]);
  }, 60_000);
});
