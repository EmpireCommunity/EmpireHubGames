// Bola 9 and Regra brasileira. Physics and Bola 8 are covered in rules.test.ts.
import type { RulesContext } from "@empirehub/shared-types";
import { describe, expect, it } from "vitest";

import { D, SPOTS } from "./modes/brasileira.ts";
import { rules } from "./rules.ts";
import { BALL_RADIUS } from "./table.ts";
import type { Ball, ModeId, PoolEvent, PoolState } from "./types.ts";

/** Deterministic context (Park-Miller). */
function seeded(seed: number): RulesContext & { between(low: number, high: number): number } {
  let value = seed;
  const next = () => (value = (value * 48_271) % 2_147_483_647);
  return {
    randomInt: (max) => next() % max,
    between: (low, high) => low + (next() / 2_147_483_647) * (high - low),
  };
}
const ctx = seeded(1);

/** Frozen so that any mutation of an input state throws. */
function freeze<T>(value: T): T {
  if (typeof value === "object" && value !== null) Object.values(value).forEach(freeze);
  return Object.freeze(value);
}

const ball = (n: number, x: number, y: number): Ball => ({ n, x, y });
const angleTo = (from: Ball, x: number, y: number): number => Math.atan2(y - from.y, x - from.x);
const strike = (angle: number, power = 0.25) => ({ type: "shot", angle, power, spin: { x: 0, y: 0 } });
/** Along the line from (1500, 750) through the object balls into the bottom right pocket. */
const toCorner = Math.atan2(1, 2);
const cueInLine = ball(0, 1500, 750);
const inLine = (n: number) => ball(n, 1800, 900);

function position(mode: ModeId, balls: Ball[], overrides: Partial<PoolState> = {}): PoolState {
  const extra: Partial<PoolState> =
    mode === "bola-9"
      ? { fouls: [{ seat: 0, count: 0 }, { seat: 1, count: 0 }] }
      : { points: [{ seat: 0, score: 0 }, { seat: 1, score: 0 }], stage: "start" };
  return freeze({
    mode,
    seats: [0, 1],
    turn: 0,
    balls,
    breaking: false,
    ballInHand: null,
    groups: null,
    result: null,
    ...extra,
    ...overrides,
  });
}

function play(state: PoolState, intent: unknown) {
  const applied = rules.apply(state, state.turn, intent, ctx);
  if (!applied.ok) throw new Error(applied.error);
  return applied;
}

const fouls = (events: PoolEvent[]) => events.flatMap((event) => (event.type === "foul" ? [event.code] : []));
const find = (state: PoolState, n: number) => state.balls.find((entry) => entry.n === n);
const scores = (state: PoolState) => rules.publicView(state).scores.map((entry) => entry.score);
const outcomes = (state: PoolState) => rules.result(state)?.seats.map((entry) => entry.outcome);
const inD = ({ x, y }: Ball) => x <= D.x && Math.hypot(x - D.x, y - D.y) <= D.radius;

describe("a whole match with aimed shots", () => {
  const pockets = [[0, 0], [1000, 0], [2000, 0], [0, 1000], [1000, 1000], [2000, 1000]] as const;

  /** Towards the ghost ball of the straightest pocket, with up to a degree and a half of error. */
  function aimed(state: PoolState, random: ReturnType<typeof seeded>) {
    const cue = find(state, 0)!;
    const object = find(state, rules.legalIntents(state, state.turn)!.targets[0]!)!;
    const ghosts = pockets.map(([px, py]) => {
      const length = Math.hypot(px - object.x, py - object.y);
      const ux = (px - object.x) / length;
      const uy = (py - object.y) / length;
      const x = object.x - ux * 2 * BALL_RADIUS;
      const y = object.y - uy * 2 * BALL_RADIUS;
      return { x, y, straightness: ((x - cue.x) * ux + (y - cue.y) * uy) / Math.hypot(x - cue.x, y - cue.y) };
    });
    const best = ghosts.reduce((a, b) => (b.straightness > a.straightness ? b : a));
    return strike(angleTo(cue, best.x, best.y) + random.between(-0.026, 0.026), random.between(0.25, 0.6));
  }

  it.each(["bola-9", "regra-brasileira"] as const)("reaches a result in %s", (mode) => {
    for (let seed = 1; seed <= 8; seed++) {
      const random = seeded(seed);
      let { state } = rules.init({ mode, seats: [0, 1] }, random);
      for (let shots = 0; !rules.result(state); shots++) {
        expect(shots).toBeLessThan(3_000);
        const applied = rules.apply(freeze(state), state.turn, aimed(state, random), random);
        if (!applied.ok) throw new Error(applied.error);
        state = applied.state;
        expect(find(state, 0)).toBeDefined();
        expect(new Set(state.balls.map((entry) => entry.n)).size).toBe(state.balls.length);
        for (const [i, a] of state.balls.entries()) {
          for (const b of state.balls.slice(i + 1)) {
            expect(Math.hypot(a.x - b.x, a.y - b.y)).toBeGreaterThanOrEqual(2 * BALL_RADIUS - 1e-6);
          }
        }
      }
      expect(rules.result(state)!.seats.map((entry) => entry.outcome).sort()).toEqual(["loss", "win"]);
      expect(rules.toAct(state)).toEqual([]);
    }
  });
});

describe("bola 9", () => {
  const other = ball(2, 300, 300);

  it("racks a diamond with the 1 at the apex and the 9 on the foot spot", () => {
    for (let seed = 1; seed <= 10; seed++) {
      const { state } = rules.init({ mode: "bola-9", seats: [0, 1] }, seeded(seed));
      expect(state.balls.map((entry) => entry.n).sort()).toEqual([0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
      expect(Math.min(...state.balls.filter((entry) => entry.n !== 0).map((entry) => entry.x))).toBe(find(state, 1)!.x);
      expect(find(state, 9)!.x).toBeCloseTo(1500, 0);
      expect(find(state, 9)!.y).toBeCloseTo(500, 0);
      expect(rules.legalIntents(state, 0)).toMatchObject({ targets: [1], mustCallPocket: false });
    }
  });

  it("keeps the shooter after a legal pot and passes the turn after a miss", () => {
    const potted = play(position("bola-9", [cueInLine, inLine(1), other, ball(9, 300, 700)]), strike(toCorner));
    expect(potted.state.turn).toBe(0);
    expect(rules.publicView(potted.state).ballOn).toBe(2);
    const balls = [ball(0, 1800, 500), ball(1, 1900, 500), ball(9, 300, 700)];
    const missed = play(position("bola-9", balls), strike(0, 0.2));
    expect(fouls(missed.events)).toEqual([]);
    expect(missed.state).toMatchObject({ turn: 1, ballInHand: null });
  });

  it("wins with a combination that drops the 9", () => {
    // Cue, 1 and 9 in one line into the corner.
    const state = position("bola-9", [ball(0, 1400, 700), ball(1, 1600, 800), inLine(9)]);
    const after = play(state, strike(toCorner, 0.5));
    expect(rules.result(after.state)?.reason).toBe("normal");
    expect(outcomes(after.state)).toEqual(["win", "loss"]);
    expect(rules.publicView(after.state).ended).toBe("cleared");
  });

  it("loses on a third foul that also drops the 9, which is spotted", () => {
    const twice = { fouls: [{ seat: 0, count: 2 }, { seat: 1, count: 0 }] };
    const after = play(position("bola-9", [cueInLine, inLine(9), ball(1, 300, 300)], twice), strike(toCorner));
    expect(outcomes(after.state)).toEqual(["loss", "win"]);
    expect(find(after.state, 9)).toMatchObject({ x: 1500, y: 500 });
    expect(rules.publicView(after.state).ended).toBe("third_foul");
  });

  it("spots the 9 potted on a foul, with the ball in hand for the opponent", () => {
    const after = play(position("bola-9", [cueInLine, inLine(9), ball(1, 300, 300)]), strike(toCorner));
    expect(fouls(after.events)).toEqual(["wrong_ball_first"]);
    expect(rules.result(after.state)).toBeNull();
    expect(after.state).toMatchObject({ turn: 1, ballInHand: "anywhere" });
    expect(find(after.state, 9)).toMatchObject({ x: 1500, y: 500 });
  });

  it("calls an illegal break", () => {
    const state = position("bola-9", [ball(0, 450, 500), ball(1, 1000, 500), ball(9, 1500, 200)], { breaking: true });
    expect(fouls(play(state, strike(0, 0.3)).events)).toEqual(["illegal_break"]);
  });

  it("loses on the third consecutive foul, and a legal shot clears the count", () => {
    const twice = { fouls: [{ seat: 0, count: 2 }, { seat: 1, count: 0 }] };
    const balls = [cueInLine, inLine(1), other, ball(9, 300, 700)];
    const third = play(position("bola-9", balls, twice), strike(Math.PI, 0.05));
    expect(fouls(third.events)).toEqual(["no_contact"]);
    expect(outcomes(third.state)).toEqual(["loss", "win"]);
    const legal = play(position("bola-9", balls, twice), strike(toCorner));
    expect(rules.publicView(legal.state).fouls?.[0]).toEqual({ seat: 0, count: 0 });
  });

  it("counts a timeout as a foul", () => {
    const balls = [cueInLine, inLine(1), ball(9, 300, 700)];
    const once = rules.timeout(position("bola-9", balls), 0, ctx).state;
    expect(once).toMatchObject({ turn: 1, ballInHand: "anywhere" });
    expect(once.fouls?.[0]).toEqual({ seat: 0, count: 1 });
    const state = position("bola-9", balls, { fouls: [{ seat: 0, count: 2 }, { seat: 1, count: 0 }] });
    const out = rules.timeout(state, 0, ctx).state;
    expect(rules.result(out)?.reason).toBe("timeout");
    expect(rules.publicView(out)).not.toHaveProperty("ended");
  });
});

describe("regra brasileira", () => {
  // Out of the way of the line into the corner, and off every spot.
  const far = (n: number) => ball(n, 200 + n * 150, 200);
  const colours = [far(5), far(6), far(7)];
  const points = (first: number, second: number) => [{ seat: 0, score: first }, { seat: 1, score: second }];

  it("sets the seven balls on their spots with the cue ball in the D, to be broken on the 1", () => {
    const { state } = rules.init({ mode: "regra-brasileira", seats: [0, 1] }, ctx);
    for (let n = 1; n <= 7; n++) expect(find(state, n)).toEqual({ n, ...SPOTS[n] });
    expect(inD(find(state, 0)!)).toBe(true);
    expect(rules.legalIntents(state, 0)).toMatchObject({ targets: [1], punished: [], place: true });
    expect(rules.apply(state, 0, { type: "place", x: 600, y: 500 }, ctx)).toEqual({ ok: false, error: "illegal_move" });
  });

  it.each([
    ["a foul", Math.PI, 0.1],
    ["the 1 potted", toCorner, 0.25],
  ])("takes the break again after %s, without penalty", (_name, angle, power) => {
    const state = position("regra-brasileira", [cueInLine, inLine(1), ...colours], { breaking: true, ballInHand: "d" });
    const after = play(state, strike(angle, power));
    expect(fouls(after.events)).toEqual(["rebreak"]);
    expect(after.state).toMatchObject({ turn: 0, breaking: true, ballInHand: "d" });
    expect(find(after.state, 1)).toEqual(inLine(1));
    expect(inD(find(after.state, 0)!)).toBe(true);
    expect(scores(after.state)).toEqual([0, 0]);
  });

  it("breaks from the default spot and hands the turn over", () => {
    const { state } = rules.init({ mode: "regra-brasileira", seats: [0, 1] }, ctx);
    const cue = find(state, 0)!;
    const after = play(state, strike(angleTo(cue, SPOTS[1]!.x, SPOTS[1]!.y), 0.2));
    expect(fouls(after.events)).toEqual([]);
    expect(after.state).toMatchObject({ turn: 1, breaking: false, ballInHand: null });
  });

  it("gives the break to the other player after three retakes in a row", () => {
    let state = position("regra-brasileira", [cueInLine, inLine(1), ...colours], { breaking: true, ballInHand: "d" });
    for (const turn of [0, 0, 1]) {
      state = play(state, strike(Math.PI, 0.1)).state;
      expect(state).toMatchObject({ turn, breaking: true });
    }
    expect(scores(state)).toEqual([0, 0]);
  });

  it("scores the ball on, keeps it off the table and frees a colour", () => {
    const state = position("regra-brasileira", [cueInLine, inLine(2), far(4), ...colours]);
    const after = play(state, strike(toCorner));
    expect(scores(after.state)).toEqual([2, 0]);
    expect(find(after.state, 2)).toBeUndefined();
    expect(after.state).toMatchObject({ turn: 0, stage: "free_colour" });
    expect(rules.legalIntents(after.state, 0)).toMatchObject({ targets: [4, 5, 6, 7], punished: [] });
  });

  it("scores a colour, returns it to its spot and then asks for the ball on", () => {
    const state = position("regra-brasileira", [cueInLine, inLine(5), far(1), far(6)]);
    const after = play(state, strike(toCorner));
    expect(scores(after.state)).toEqual([5, 0]);
    expect(find(after.state, 5)).toEqual({ n: 5, ...SPOTS[5] });
    expect(rules.legalIntents(after.state, 0)).toMatchObject({ targets: [1], punished: [] });
  });

  it("counts the next ball up as a colour right after the ball on", () => {
    const state = position("regra-brasileira", [cueInLine, inLine(2), ...colours], { stage: "free_colour" });
    const after = play(state, strike(toCorner));
    expect(scores(after.state)).toEqual([2, 0]);
    expect(find(after.state, 2)).toEqual({ n: 2, ...SPOTS[2] });
    expect(after.state.stage).toBe("second_colour");
    expect(rules.legalIntents(after.state, 0)).toMatchObject({ targets: [2, 5, 6, 7], punished: [5, 6, 7] });
  });

  it("returns a ball whose spot is taken to the spot of a higher one", () => {
    // Something sits on the blue spot, and the pink one is free.
    const state = position("regra-brasileira", [cueInLine, inLine(5), far(1), ball(7, 1000, 500)]);
    const after = play(state, strike(toCorner));
    expect(find(after.state, 5)).toEqual({ n: 5, ...SPOTS[6] });
  });

  // A soft touch on a ball straight ahead, which drops nothing.
  const touch = (n: number) => [ball(0, 900, 500), ball(n, 1000, 500), ...[1, 6].filter((m) => m !== n).map(far)];

  it.each([
    ["the ball on", 1, "start"],
    ["a free colour", 5, "free_colour"],
  ] as const)("does not penalise missing %s", (_name, n, stage) => {
    const after = play(position("regra-brasileira", touch(n), { stage }), strike(0, 0.1));
    expect(fouls(after.events)).toEqual([]);
    expect(scores(after.state)).toEqual([0, 0]);
    expect(after.state).toMatchObject({ turn: 1, stage: "start" });
  });

  it.each([
    ["colour_missed", touch(5), "start", 0, 0.1],
    ["wrong_ball_first", touch(5), "ball_on", 0, 0.1],
    ["no_contact", touch(5), "start", Math.PI, 0.1],
    ["scratch", [cueInLine, far(1), far(6)], "start", toCorner, 0.25],
    ["wrong_ball_potted", [ball(0, 1400, 700), ball(3, 1600, 800), inLine(1), far(6)], "start", toCorner, 0.5],
  ] as const)("gives 7 points to the opponent for %s", (code, balls, stage, angle, power) => {
    const after = play(position("regra-brasileira", [...balls], { stage }), strike(angle, power));
    expect(fouls(after.events)).toEqual([code]);
    expect(scores(after.state)).toEqual([0, 7]);
    expect(after.state.turn).toBe(1);
    expect(after.state.ballInHand).toBe(code === "scratch" ? "d" : null);
    // Nothing potted on a foul stays down.
    expect(after.state.balls).toHaveLength(balls.length);
  });

  const black = [cueInLine, inLine(7)];

  it.each([
    ["wins with the black when ahead", points(10, 9), ["win", "loss"]],
    ["loses with the black when still behind", points(0, 10), ["loss", "win"]],
  ])("%s", (_name, before, expected) => {
    const after = play(position("regra-brasileira", black, { points: before }), strike(toCorner));
    expect(outcomes(after.state)).toEqual(expected);
    expect(rules.publicView(after.state).ended).toBe("cleared");
  });

  it("goes to the black alone on a tie, drawn by lot", () => {
    const after = play(position("regra-brasileira", black, { points: points(3, 10) }), strike(toCorner));
    expect(rules.result(after.state)).toBeNull();
    expect(after.state).toMatchObject({ breaking: false, decider: true, ballInHand: "d", stage: "start" });
    expect(after.events.at(-1)).toEqual({ type: "tiebreak", seat: after.state.turn });
    expect(rules.publicView(after.state)).not.toHaveProperty("ended");
    expect(after.state.balls.map((entry) => entry.n).sort()).toEqual([0, 7]);
    expect(find(after.state, 7)).toEqual({ n: 7, ...SPOTS[7] });
    expect(inD(find(after.state, 0)!)).toBe(true);
    expect([0, 1]).toContain(after.state.turn);
  });

  // Regression: the decider was judged as a break, so potting the black was undone as a "rebreak".
  it("ends the decider on the first legal pot of the black", () => {
    const tie = play(position("regra-brasileira", black, { points: points(3, 10) }), strike(toCorner));
    const after = play({ ...tie.state, balls: black }, strike(toCorner));
    expect(fouls(after.events)).toEqual([]);
    expect(rules.result(after.state)?.seats.map((entry) => entry.score).sort()).toEqual([10, 17]);
    expect(outcomes(after.state)![tie.state.turn]).toBe("win");
    expect(rules.publicView(after.state).ended).toBe("cleared");
  });

  const decider = (balls: Ball[]) => position("regra-brasileira", balls, { decider: true, points: points(10, 10) });

  it.each([
    ["no contact", "no_contact", Math.PI, 0.1, 0],
    // Follow takes the cue ball in after the black.
    ["a scratch with the black down", "scratch", toCorner, 0.8, 1],
  ] as const)("gives the decider to the opponent on a foul: %s", (_name, code, angle, power, follow) => {
    const after = play(decider(black), { ...strike(angle, power), spin: { x: 0, y: follow } });
    expect(fouls(after.events)).toEqual([code]);
    expect(scores(after.state)).toEqual([10, 17]);
    expect(outcomes(after.state)).toEqual(["loss", "win"]);
  });

  it("passes the turn in the decider on a plain miss", () => {
    const after = play(decider([ball(0, 900, 500), ball(7, 1000, 500)]), strike(0, 0.1));
    expect(fouls(after.events)).toEqual([]);
    expect(after.events.map((event) => event.type)).toEqual(["shot"]);
    expect(rules.result(after.state)).toBeNull();
    expect(after.state).toMatchObject({ turn: 1, decider: true });
  });

  it.each([
    [7, [7], 7],
    [6, [6, 7], 27],
    [5, [5, 6, 7], 46],
  ])("goes on while the lead with the %s on is exactly the limit", (_on, numbers, limit) => {
    // The one behind fouls with 3 points, and the 7 points leave the lead at the limit.
    const balls = [ball(0, 900, 500), ...numbers.map(far)];
    const state = position("regra-brasileira", balls, { turn: 1, points: points(3 + limit - 7, 3) });
    const after = play(state, strike(Math.PI, 0.05));
    expect(scores(after.state)).toEqual([3 + limit, 3]);
    expect(rules.result(after.state)).toBeNull();
  });

  it("gives the other player a fresh break on timeout after retakes", () => {
    const state = position("regra-brasileira", black, { breaking: true, ballInHand: "d", retakes: 2 });
    expect(rules.timeout(state, 0, ctx).state).toMatchObject({ turn: 1, breaking: true, ballInHand: "d", retakes: 0 });
  });

  it.each([
    [7, [7], 10, 3],
    [6, [6, 7], 30, 3],
    [5, [5, 6, 7], 50, 4],
  ])("ends the match once the lead with the %s on cannot be caught", (_on, numbers, ahead, behind) => {
    // The one behind fouls, and the 7 points take the lead past the limit.
    const balls = [ball(0, 900, 500), ...numbers.map(far)];
    const state = position("regra-brasileira", balls, { turn: 1, points: points(ahead, behind) });
    const after = play(state, strike(Math.PI, 0.05));
    expect(outcomes(after.state)).toEqual(["win", "loss"]);
    expect(rules.result(after.state)!.seats.map((entry) => entry.score)).toEqual([ahead + 7, behind]);
    expect(rules.publicView(after.state).ended).toBe("points");
  });

  it("passes the turn with the cue ball in the D on timeout", () => {
    const after = rules.timeout(position("regra-brasileira", black), 0, ctx);
    expect(after.state).toMatchObject({ turn: 1, ballInHand: "d" });
    expect(inD(find(after.state, 0)!)).toBe(true);
  });

  it("gives the match to the player who stays, whatever the score", () => {
    const state = position("regra-brasileira", black, { points: points(40, 0) });
    const left = rules.forfeit(state, 0, ctx);
    expect(rules.result(left.state)?.reason).toBe("forfeit");
    expect(outcomes(left.state)).toEqual(["loss", "win"]);
  });
});

describe("the view after the last ball", () => {
  it.each([
    ["bola-9", 9, {}],
    ["regra-brasileira", 7, { points: [{ seat: 0, score: 10 }, { seat: 1, score: 0 }] }],
  ] as const)("is the same after a JSON round trip in %s", (mode, last, extra) => {
    const after = play(position(mode, [cueInLine, inLine(last)], extra as Partial<PoolState>), strike(toCorner));
    expect(rules.result(after.state)).not.toBeNull();
    const view = rules.publicView(after.state);
    expect(JSON.parse(JSON.stringify(view))).toStrictEqual(view);
  });
});
