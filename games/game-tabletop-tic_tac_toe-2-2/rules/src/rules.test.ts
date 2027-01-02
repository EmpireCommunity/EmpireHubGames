// O CI usa o Vitest; no seu computador, o Node basta. Os nomes vêm de variáveis para o tsc não pedir os tipos do Node.
declare const process: { env: Record<string, string | undefined> };
const runner: string = process.env.VITEST ? "vitest" : "node:test";
const checks: string = "node:assert/strict";
const { test } = await import(runner);
const { default: assert } = await import(checks);
import { rules } from "./index.ts";

const ctx = {
  randomInt() {
    throw new Error("Este jogo não sorteia nada.");
  },
};

test("init valida lugares e respeita first", () => {
  const { state } = rules.init({ mode: "classico", seats: [0, 1], first: 1 }, ctx);
  assert.deepEqual(rules.toAct(state), [1]);
  assert.equal(state.marks["1"], "X");
  assert.equal(state.marks["0"], "O");
  assert.throws(() => rules.init({ mode: "classico", seats: [0, 1], first: 2 }, ctx));
  assert.throws(() => rules.init({ mode: "outro", seats: [0, 1] }, ctx));
});

test("rejeita intenções inválidas sem mutar o estado", () => {
  const { state } = rules.init({ mode: "classico", seats: [0, 1] }, ctx);
  const snapshot = JSON.parse(JSON.stringify(state));
  const badIntents: unknown[] = [
    null,
    [],
    { type: "play", cell: -1 },
    { type: "play", cell: 9 },
    { type: "play", cell: 1.5 },
    { type: "play", cell: Number.NaN },
    { type: "play", cell: Number.POSITIVE_INFINITY },
    { type: "play", cell: "0" },
    { type: "play", cell: 0, extra: true },
    { type: "pass", cell: 0 },
  ];
  for (const intent of badIntents) {
    assert.deepEqual(rules.apply(state, 0, intent, ctx), { ok: false, error: "bad_intent" });
  }
  assert.deepEqual(rules.apply(state, 1, { type: "play", cell: 0 }, ctx), { ok: false, error: "not_your_turn" });
  assert.deepEqual(state, snapshot);
});

test("vitória por linha encerra a partida e recusa novas jogadas", () => {
  let { state } = rules.init({ mode: "classico", seats: [0, 1] }, ctx);
  for (const [seat, cell] of [
    [0, 0],
    [1, 3],
    [0, 1],
    [1, 4],
    [0, 2],
  ] as const) {
    const applied = rules.apply(state, seat, { type: "play", cell }, ctx);
    if (!applied.ok) throw new Error(applied.error);
    state = applied.state;
  }
  assert.deepEqual(rules.result(state), {
    reason: "normal",
    seats: [
      { seat: 0, outcome: "win", score: 1 },
      { seat: 1, outcome: "loss", score: 0 },
    ],
  });
  assert.deepEqual(rules.publicView(state).winLine, [0, 1, 2]);
  assert.deepEqual(rules.toAct(state), []);
  assert.equal(rules.legalIntents(state, 1), null);
  assert.deepEqual(rules.apply(state, 1, { type: "play", cell: 5 }, ctx), { ok: false, error: "illegal_move" });
});

test("empate, timeout e forfeit funcionam como esperado", () => {
  // Empate: X O X / X O O / O X X
  let { state } = rules.init({ mode: "classico", seats: [0, 1] }, ctx);
  for (const [seat, cell] of [
    [0, 0], [1, 1], [0, 2],
    [1, 4], [0, 3], [1, 5],
    [0, 7], [1, 6], [0, 8],
  ] as const) {
    const applied = rules.apply(state, seat, { type: "play", cell }, ctx);
    if (!applied.ok) throw new Error(applied.error);
    state = applied.state;
  }
  assert.equal(rules.result(state)?.reason, "draw");

  const start = rules.init({ mode: "classico", seats: [0, 1] }, ctx).state;
  const timed = rules.timeout(start, 0, ctx);
  assert.equal(timed.state.board[0], 0);
  assert.deepEqual(rules.toAct(timed.state), [1]);

  const forfeited = rules.forfeit(start, 0, ctx);
  assert.deepEqual(rules.result(forfeited.state), {
    reason: "forfeit",
    seats: [
      { seat: 0, outcome: "loss", score: 0 },
      { seat: 1, outcome: "win", score: 1 },
    ],
  });
});

test("casa ocupada retorna illegal_move", () => {
  const { state } = rules.init({ mode: "classico", seats: [0, 1] }, ctx);
  const first = rules.apply(state, 0, { type: "play", cell: 4 }, ctx);
  if (!first.ok) throw new Error(first.error);
  assert.deepEqual(rules.apply(first.state, 1, { type: "play", cell: 4 }, ctx), { ok: false, error: "illegal_move" });
});
