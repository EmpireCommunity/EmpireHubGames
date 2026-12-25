import type { RulesContext } from "@empirehub/shared-types";
import { describe, expect, it } from "vitest";

import { PHYSICS, simulate } from "./physics.ts";
import type { Body } from "./physics.ts";
import { rules } from "./rules.ts";
import { BALL_RADIUS, CORNER_JAW, SIDE_MOUTH, TABLE_HEIGHT, TABLE_WIDTH } from "./table.ts";
import type { Ball, PoolEvent, PoolState, Shot } from "./types.ts";

// The tsconfig loads no ambient types; these two are only used to report the measurement below.
declare const performance: { now(): number };
declare const console: { info(message: string): void };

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
const aim = (from: Ball, x: number, y: number): number => Math.atan2(y - from.y, x - from.x);
const shot = (angle: number, power = 0.5, spin = { x: 0, y: 0 }): Shot => ({ angle, power, spin });
const strike = (angle: number, power = 0.5, extra: object = {}) => ({ type: "shot", ...shot(angle, power), ...extra });

const GROUPS: PoolState["groups"] = [
  { seat: 0, group: "solids" },
  { seat: 1, group: "stripes" },
];

/** A hand-made position, seat 0 to shoot after the break. */
function position(balls: Ball[], overrides: Partial<PoolState> = {}): PoolState {
  return freeze({
    mode: "bola-8",
    seats: [0, 1],
    turn: 0,
    balls,
    breaking: false,
    ballInHand: null,
    groups: null,
    result: null,
    ...overrides,
  });
}

function play(state: PoolState, intent: unknown, seat = state.turn) {
  const applied = rules.apply(state, seat, intent, ctx);
  if (!applied.ok) throw new Error(applied.error);
  return applied;
}

const fouls = (events: PoolEvent[]) => events.flatMap((event) => (event.type === "foul" ? [event.code] : []));
const outcomes = (state: PoolState) => rules.result(state)?.seats.map((entry) => entry.outcome);
const find = (state: PoolState, n: number) => state.balls.find((entry) => entry.n === n);

/** A centre closer to a rail than one radius is only possible in a pocket mouth. */
function insideCushions({ x, y }: Ball): boolean {
  const low = BALL_RADIUS - 1e-6;
  if (x >= low && x <= TABLE_WIDTH - low && y >= low && y <= TABLE_HEIGHT - low) return true;
  const nearEnd = Math.min(x, TABLE_WIDTH - x);
  const nearSide = Math.min(y, TABLE_HEIGHT - y);
  const corner = nearEnd < CORNER_JAW + BALL_RADIUS && nearSide < CORNER_JAW + BALL_RADIUS;
  const middle = Math.abs(x - TABLE_WIDTH / 2) < SIDE_MOUTH / 2 && nearSide >= 0;
  return nearEnd >= 0 && nearSide >= 0 && (corner || middle);
}

function expectSoundTable(balls: readonly Ball[]): void {
  for (const [i, a] of balls.entries()) {
    expect(insideCushions(a), `ball ${a.n} at ${a.x}, ${a.y}`).toBe(true);
    for (const b of balls.slice(i + 1)) {
      expect(Math.hypot(a.x - b.x, a.y - b.y)).toBeGreaterThanOrEqual(2 * BALL_RADIUS - 1e-6);
    }
  }
}

describe("physics", () => {
  it("never gains energy, and leaves every ball on the table and apart, over many shots", () => {
    const random = seeded(11);
    let balls = rules.init({ mode: "bola-8", seats: [0, 1] }, random).state.balls;
    for (let i = 0; i < 150; i++) {
      if (balls.length < 6 || !balls.some((entry) => entry.n === 0)) {
        balls = rules.init({ mode: "bola-8", seats: [0, 1] }, random).state.balls;
      }
      const spin = { x: random.between(-0.7, 0.7), y: random.between(-0.7, 0.7) };
      const next = shot(random.between(-Math.PI, Math.PI), random.between(0.05, 1), spin);
      let energy = (next.power * PHYSICS.maxSpeed) ** 2;
      let gained = 0;
      const watch = (bodies: readonly Body[]) => {
        const now = bodies.reduce((sum, body) => (body.on ? sum + body.vx ** 2 + body.vy ** 2 : sum), 0);
        gained = Math.max(gained, now - energy);
        energy = now;
      };
      const played = simulate(balls, next, PHYSICS, watch);
      expect(gained).toBeLessThan(1e-3);
      expectSoundTable(played.balls);
      expect(played.balls.length + played.potted.length).toBe(balls.length);
      balls = played.balls;
    }
  });

  it("gives the same tracks for the same input", () => {
    const run = () => {
      const { state } = rules.init({ mode: "bola-8", seats: [0, 1] }, seeded(5));
      return play(freeze(state), strike(0.01, 1)).events;
    };
    expect(run()).toEqual(run());
  });

  it("pots a straight shot", () => {
    // Cue, object and the bottom right pocket in one line.
    const played = simulate([ball(0, 1000, 500), ball(1, 1500, 750)], shot(Math.atan2(1, 2)));
    expect(played.potted).toEqual([{ n: 1, pocket: 5 }]);
  });

  it("lands a bank shot where the rebound says", () => {
    // Off the bottom rail into the top middle pocket. The cushion keeps 0.8 of the speed into it, so the way back is
    // flatter: 600 = slope * (662 down + 962 / 0.8 up).
    const slope = 600 / (662 + 962 / PHYSICS.cushionRestitution);
    const played = simulate([ball(0, 400, 300)], shot(Math.atan2(1, slope)));
    expect(played.potted).toEqual([{ n: 0, pocket: 1 }]);
    const [, x, y] = played.tracks[0]!.keys.find((key) => key[2] === TABLE_HEIGHT - BALL_RADIUS)!;
    expect([x, y]).toEqual([Math.round(400 + 662 * slope), 962]);
  });

  it("pots a cut along the line of centres", () => {
    // Ghost ball: two radii behind the object ball, on the line to the top right pocket.
    const object = ball(1, 1400, 300);
    const length = Math.hypot(600, 300);
    const cue = ball(0, 1150, 700);
    const ghost = { x: 1400 - (600 / length) * 76, y: 300 + (300 / length) * 76 };
    const played = simulate([cue, object], shot(aim(cue, ghost.x, ghost.y)));
    expect(played.potted).toEqual([{ n: 1, pocket: 2 }]);
  });

  it.each([
    ["follows through", 1, 1],
    ["draws back", -1, -1],
  ])("moves the cue ball after contact: it %s", (_name, spin, direction) => {
    const balls = [ball(0, 500, 500), ball(1, 900, 500)];
    const restAt = (y: number) => simulate(balls, shot(0, 0.3, { x: 0, y })).balls.find((entry) => entry.n === 0)!.x;
    expect((restAt(spin) - restAt(0)) * direction).toBeGreaterThan(100);
  });

  it("turns the rebound towards the side that was struck", () => {
    const reboundX = (x: number) => simulate([ball(0, 600, 300)], shot(-Math.PI / 2, 0.3, { x, y: 0 })).balls[0]!.x;
    expect(reboundX(0)).toBeCloseTo(600);
    expect(reboundX(0.8)).toBeGreaterThan(650);
    expect(reboundX(-0.8)).toBeLessThan(550);
  });

  it("stops at 20 s of table time on a table that would never come to rest", () => {
    const endless = { ...PHYSICS, friction: 0, drag: 0, cushionRestitution: 1 };
    const played = simulate([ball(0, 500, 300)], shot(0, 0.1), endless);
    expect(played.durationMs).toBe(20_000);
    expectSoundTable(played.balls);
    expect(played.tracks[0]!.keys.at(-1)![0]).toBe(20_000);
  });

  it.each([
    ["contacts", { maxContacts: 20 }],
    ["track keys", { maxKeys: 60 }],
  ])("stops with a defined result when the budget of %s runs out", (_name, budget) => {
    const { state } = rules.init({ mode: "bola-8", seats: [0, 1] }, seeded(3));
    const config = { ...PHYSICS, ...budget };
    const played = simulate(state.balls, shot(0, 1), config);
    expect(played.durationMs).toBeLessThan(2_000);
    // Past the budget each ball can still add only the key of the step in course and the one where it stops.
    const keys = played.tracks.reduce((sum, track) => sum + track.keys.length, 0);
    expect(keys).toBeLessThanOrEqual(config.maxKeys + 2 * state.balls.length);
    expectSoundTable(played.balls);
  });

  it("keeps a full power break within the track size limit", () => {
    let largest = 0;
    let slowest = 0;
    for (let seed = 1; seed <= 40; seed++) {
      const { state } = rules.init({ mode: "bola-8", seats: [0, 1] }, seeded(seed));
      const before = performance.now();
      const { events } = play(freeze(state), strike((seed % 5) * 0.01 - 0.02, 1));
      slowest = Math.max(slowest, performance.now() - before);
      largest = Math.max(largest, JSON.stringify(events).length);
    }
    // The CPU limit of the contract (50 ms) is reported, not asserted: it depends on the machine.
    console.info(`full power break: at most ${slowest.toFixed(1)} ms and ${largest} bytes over 40 racks`);
    expect(largest).toBeLessThan(45_000);
  });
});

describe("break", () => {
  it("racks the 8 in the middle, one ball of each group on the back corners and the cue behind the head string", () => {
    for (let seed = 1; seed <= 20; seed++) {
      const { state } = rules.init({ mode: "bola-8", seats: [4, 2] }, seeded(seed));
      expect(state.seats).toEqual([2, 4]);
      expect(rules.toAct(state)).toEqual([2]);
      expect(state.balls.map((entry) => entry.n).sort((a, b) => a - b)).toEqual(Array.from({ length: 16 }, (_, n) => n));
      expectSoundTable(state.balls);
      expect(find(state, 0)!.x).toBeLessThan(500);
      const racked = state.balls.filter((entry) => entry.n !== 0);
      expect(racked[4]!.n).toBe(8);
      expect([racked[10]!.n, racked[14]!.n].map((n) => n < 8).sort()).toEqual([false, true]);
    }
  });

  it("spots the 8 potted on the break and lets the breaker go on", () => {
    // Cue, 8 and the top left pocket in one line.
    const state = position([ball(0, 400, 200), ball(8, 200, 100), ball(1, 1500, 200)], { breaking: true });
    const after = play(state, strike(Math.atan2(-1, -2), 0.3));
    expect(rules.result(after.state)).toBeNull();
    expect(after.state.turn).toBe(0);
    expect(find(after.state, 8)).toMatchObject({ x: 1500, y: 500 });
  });
});

describe("ball in hand", () => {
  // One ball of each group: with a group gone, the open table would ask for a called pocket.
  const balls = [ball(0, 450, 500), ball(1, 1000, 500), ball(9, 1400, 800), ball(8, 1700, 200)];
  const place = (x: number, y: number) => ({ type: "place", x, y });

  it.each([
    ["without ball in hand", null, place(600, 600)],
    ["on top of a ball", "anywhere", place(1040, 500)],
    ["against the rail", "anywhere", place(20, 500)],
    ["past the head string at the break", "kitchen", place(500, 500)],
  ] as const)("refuses to place %s", (_name, ballInHand, intent) => {
    expect(rules.apply(position(balls, { ballInHand }), 0, intent, ctx)).toEqual({ ok: false, error: "illegal_move" });
  });

  it("moves the cue ball as often as wanted, then ends with the shot", () => {
    const state = position(balls, { ballInHand: "anywhere" });
    const moved = play(play(state, place(600, 600)).state, place(700, 500));
    expect(rules.toAct(moved.state)).toEqual([0]);
    expect(find(moved.state, 0)).toEqual(ball(0, 700, 500));
    expect(play(moved.state, strike(0)).state.ballInHand).toBeNull();
  });
});

describe("preview of a move", () => {
  const balls = [ball(0, 450, 500), ball(1, 1000, 500), ball(9, 1400, 800), ball(8, 1700, 200)];
  const aiming = { angle: 1.2, power: 0, spin: { x: 0.3, y: -0.4 } };
  const inHand = position(balls, { ballInHand: "anywhere" });

  it("lets the aim and a free spot for the cue ball through, rebuilt and without touching the state", () => {
    const raw = { ...aiming, cue: { x: 600, y: 600 } };
    const shown = rules.preview!(inHand, 0, raw);
    expect(shown).toEqual(raw);
    expect(shown).not.toBe(raw);
    expect(rules.preview!(position(balls), 0, aiming)).toEqual(aiming);
  });

  it("shows the called pocket", () => {
    expect(rules.preview!(inHand, 0, { ...aiming, calledPocket: 5 })).toEqual({ ...aiming, calledPocket: 5 });
  });

  it.each([
    ["is not an object", "aim"],
    ["carries another key", { ...aiming, type: "shot" }],
    ["has an angle that is not a number", { ...aiming, angle: "1.2" }],
    ["has a power above 1", { ...aiming, power: 1.01 }],
    ["has spin outside the circle", { ...aiming, spin: { x: 1, y: 1 } }],
    ["has an extra key in the spin", { ...aiming, spin: { x: 0, y: 0, z: 0 } }],
    ["puts the cue ball on another ball", { ...aiming, cue: { x: 1010, y: 500 } }],
    ["puts the cue ball off the table", { ...aiming, cue: { x: -5, y: 500 } }],
    ["calls a pocket that does not exist", { ...aiming, calledPocket: 6 }],
    ["calls a pocket that is not whole", { ...aiming, calledPocket: 1.5 }],
  ])("drops one that %s", (_name, raw) => {
    expect(rules.preview!(inHand, 0, raw)).toBeNull();
  });

  it("drops one from the other seat, one after the match and a placement without ball in hand", () => {
    expect(rules.preview!(inHand, 1, aiming)).toBeNull();
    expect(rules.preview!(rules.forfeit(inHand, 1, ctx).state, 0, aiming)).toBeNull();
    expect(rules.preview!(position(balls), 0, { ...aiming, cue: { x: 600, y: 600 } })).toBeNull();
  });
});

describe("the clock of a turn", () => {
  const balls = [ball(0, 1500, 750), ball(1, 1800, 900), ball(2, 300, 300), ball(10, 300, 700), ball(8, 1000, 200)];

  it.each([
    ["keeps the table", strike(Math.atan2(1, 2), 0.25), 0, 0],
    ["passes the turn on a miss, and a ball leaves", strike(Math.PI, 0.1), 1, 1_300],
  ])("starts again after the balls of a shot that %s", (_name, intent, turn, leaving) => {
    const after = play(position(balls, { groups: GROUPS }), intent);
    expect(after.state.turn).toBe(turn);
    const [shown] = after.events;
    expect(shown?.type === "shot" && shown.durationMs).toBeGreaterThan(0);
    expect(after.newTurn).toEqual({ delayMs: shown?.type === "shot" && shown.durationMs + leaving });
  });

  it("does not start again when the cue ball is only placed", () => {
    const moved = play(position(balls, { ballInHand: "anywhere" }), { type: "place", x: 600, y: 600 });
    expect(moved.newTurn).toBeUndefined();
  });

  it("starts at once after a timeout", () => {
    expect(rules.timeout(position(balls), 0, ctx).newTurn).toEqual({ delayMs: 0 });
  });
});

const removals = (events: PoolEvent[]) => events.flatMap((event) => (event.type === "removed" ? [event] : []));

// The Brazilian bar rule of Bola 8: a foul takes the lowest ball of the opponent off the table and passes the turn.
// The numbers are the owner's rules 1 to 3; the letters, the choices made where the owner said nothing (README).
describe("the bar rule for fouls in bola 8", () => {
  // Seat 0 has the solids and shoots; 9 is the lowest of the opponent.
  const spread = [ball(0, 900, 500), ball(1, 1000, 500), ball(11, 900, 800), ball(9, 300, 800), ball(8, 1700, 200)];
  const cue = spread[0]!;
  const grouped = (balls: Ball[] = spread, overrides: Partial<PoolState> = {}) => position(balls, { groups: GROUPS, ...overrides });
  const miss = strike(Math.PI, 0.1);
  const opponentFirst = strike(aim(cue, 900, 800), 0.4);
  // Each object ball sits on the line from the cue ball to the bottom right pocket.
  const toCorner = strike(Math.atan2(1, 2), 0.5);
  const pushIn = [ball(0, 1300, 650), ball(1, 1600, 800), ball(9, 1800, 900), ball(8, 1000, 200)];

  it.each([
    ["no_contact", miss],
    ["wrong_ball_first", opponentFirst],
  ])("takes the opponent's lowest ball off on %s and passes the turn", (code, intent) => {
    const after = play(grouped(), intent);
    expect(fouls(after.events)).toEqual([code]);
    expect(after.events.map((event) => event.type)).toEqual(["shot", "foul", "removed"]);
    expect(removals(after.events)).toEqual([{ type: "removed", seat: 1, n: 9, x: 300, y: 800 }]);
    expect(find(after.state, 9)).toBeUndefined();
    expect(after.state.turn).toBe(1);
    expect(rules.publicView(after.state).scores[1]!.score).toBe(6);
    expectSoundTable(after.state.balls);
  });

  it("1: is no foul to hit an own ball first and pot nothing, rail or no rail (e)", () => {
    const after = play(grouped(), strike(0, 0.1));
    expect(fouls(after.events)).toEqual([]);
    expect(removals(after.events)).toEqual([]);
    expect(after.state).toMatchObject({ turn: 1, ballInHand: null });
    expect(after.state.balls).toHaveLength(spread.length);
  });

  it("2: leaves the cue ball where it stopped, or in the kitchen when it was potted", () => {
    const stopped = play(grouped(), opponentFirst);
    const track = stopped.events.find((event) => event.type === "shot")!.tracks.find((entry) => entry.n === 0)!;
    const [, x, y] = track.keys.at(-1)!;
    expect(stopped.state.ballInHand).toBeNull();
    expect(Math.hypot(find(stopped.state, 0)!.x - x, find(stopped.state, 0)!.y - y)).toBeLessThan(1);
    const scratch = play(grouped([ball(0, 1500, 750), ball(1, 300, 300), ball(9, 300, 700), ball(8, 1700, 200)]),
      strike(Math.atan2(1, 2), 0.3));
    expect(fouls(scratch.events)).toEqual(["scratch"]);
    expect(removals(scratch.events).map((event) => event.n)).toEqual([9]);
    expect(scratch.state.ballInHand).toBe("kitchen");
    expect(find(scratch.state, 0)!.x).toBeLessThan(500);
  });

  it("3: keeps the 8 of an opponent with nothing else, who gets the cue ball in hand", () => {
    const after = play(grouped([ball(0, 900, 500), ball(1, 1000, 500), ball(8, 1700, 200)]), miss);
    expect(fouls(after.events)).toEqual(["no_contact"]);
    expect(removals(after.events)).toEqual([]);
    expect(find(after.state, 8)).toBeDefined();
    expect(after.state).toMatchObject({ turn: 1, ballInHand: "anywhere" });
  });

  it.each([
    ["a scratch", [ball(0, 1500, 750), ball(1, 300, 300), ball(9, 300, 700), ball(8, 1700, 200)], toCorner],
    ["no contact", spread, miss],
  ])("a: takes nothing off an open table on %s, and gives the cue ball in hand", (_name, balls, intent) => {
    const after = play(position([...balls]), intent);
    expect(fouls(after.events)).toHaveLength(1);
    expect(removals(after.events)).toEqual([]);
    expect(after.state).toMatchObject({ turn: 1, ballInHand: "anywhere" });
  });

  it("a: is no foul to touch the 8 first while the table is open", () => {
    const state = position([cue, ball(1, 1000, 500), ball(9, 900, 800), ball(8, 700, 300)]);
    expect(fouls(play(state, strike(aim(cue, 700, 300), 0.3)).events)).toEqual([]);
  });

  it("b: judges a foul on the break as on an open table, and asks for no rails", () => {
    const breaking = { breaking: true, ballInHand: "kitchen" } as const;
    const missed = play(position(spread, breaking), miss);
    expect(fouls(missed.events)).toEqual(["no_contact"]);
    expect(removals(missed.events)).toEqual([]);
    expect(missed.state).toMatchObject({ turn: 1, ballInHand: "anywhere" });
    const soft = play(position(spread, breaking), strike(0, 0.1));
    expect(fouls(soft.events)).toEqual([]);
    expect(soft.state).toMatchObject({ turn: 1, ballInHand: null, breaking: false });
  });

  it("c: punishes the 8 touched first while own balls remain", () => {
    const balls = [...spread.filter((entry) => entry.n !== 8), ball(8, 700, 300)];
    const after = play(grouped(balls), strike(aim(cue, 700, 300), 0.3));
    expect(fouls(after.events)).toEqual(["wrong_ball_first"]);
    expect(removals(after.events).map((event) => event.n)).toEqual([9]);
  });

  it("d: leaves a potted ball of the opponent down and takes the lowest of the rest too", () => {
    const after = play(grouped([...pushIn, ball(11, 300, 300), ball(13, 300, 700)]), toCorner);
    expect(fouls(after.events)).toEqual(["wrong_ball_potted"]);
    expect(removals(after.events).map((event) => event.n)).toEqual([11]);
    expect(after.state.balls.map((entry) => entry.n).sort((a, b) => a - b)).toEqual([0, 1, 8, 13]);
    expect(after.state).toMatchObject({ turn: 1, ballInHand: null });
  });

  it("d: gives the cue ball in hand when the potted ball was the opponent's last", () => {
    const after = play(grouped(pushIn), toCorner);
    expect(fouls(after.events)).toEqual(["wrong_ball_potted"]);
    expect(removals(after.events)).toEqual([]);
    expect(after.state).toMatchObject({ turn: 1, ballInHand: "anywhere" });
  });

  it("f: punishes a timeout the same way, with the table as it was", () => {
    const after = rules.timeout(grouped(), 0, ctx);
    expect(fouls(after.events)).toEqual(["timeout"]);
    expect(removals(after.events).map((event) => event.n)).toEqual([9]);
    expect(after.state).toMatchObject({ turn: 1, ballInHand: null });
    expect(after.state.balls).toEqual(spread.filter((entry) => entry.n !== 9));
    expect(rules.timeout(grouped(), 1, ctx).events).toEqual([]);
    const open = rules.timeout(position(spread), 0, ctx);
    expect(removals(open.events)).toEqual([]);
    expect(open.state).toMatchObject({ turn: 1, ballInHand: "anywhere" });
    const atBreak = rules.timeout(position(spread, { breaking: true, ballInHand: "kitchen" }), 0, ctx).state;
    expect(atBreak).toMatchObject({ turn: 1, breaking: true, ballInHand: "kitchen" });
    expect(find(atBreak, 0)!.x).toBeLessThan(500);
  });

  it("gives the next player the time the ball takes to leave", () => {
    const shot = play(grouped(), miss);
    const rolled = shot.events.find((event) => event.type === "shot")!.durationMs;
    expect(shot.newTurn).toEqual({ delayMs: rolled + 1_300 });
    expect(rules.timeout(grouped(), 0, ctx).newTurn).toEqual({ delayMs: 1_300 });
    expect(rules.timeout(position(spread), 0, ctx).newTurn).toEqual({ delayMs: 0 });
  });

  it("g: keeps both down when an own ball and the opponent's drop together, and passes the turn", () => {
    const balls = [ball(0, 1500, 750), ball(1, 1800, 900), ball(9, 1885, 942), ball(11, 300, 300), ball(8, 1000, 200)];
    const after = play(grouped(balls), strike(Math.atan2(1, 2), 0.4, { spin: { x: 0, y: 0.5 } }));
    expect(fouls(after.events)).toEqual(["wrong_ball_potted"]);
    expect(find(after.state, 1)).toBeUndefined();
    expect(find(after.state, 9)).toBeUndefined();
    expect(removals(after.events).map((event) => event.n)).toEqual([11]);
    expect(after.state.turn).toBe(1);
  });
});

describe("groups and turns", () => {
  // Each object ball sits on the line from the cue ball to the bottom right pocket.
  const inLine = (n: number) => [ball(0, 1500, 750), ball(n, 1800, 900), ball(2, 300, 300), ball(10, 300, 700)];
  const toCorner = strike(Math.atan2(1, 2), 0.25, {});

  it.each([
    ["solids", 3],
    ["stripes", 11],
  ] as const)("gives %s to whoever first pots one on an open table, and keeps the turn", (group, n) => {
    const after = play(position([...inLine(n), ball(8, 1000, 200)]), toCorner);
    expect(after.state.groups?.[0]).toEqual({ seat: 0, group });
    expect(after.state.turn).toBe(0);
    expect(rules.publicView(after.state).scores[0]!.score).toBeGreaterThan(0);
  });

});

describe("the 8 ball", () => {
  // Cue, 8 and the bottom right pocket (5) in one line; seat 0 has no solid left.
  const last = [ball(0, 1500, 750), ball(8, 1800, 900), ball(9, 300, 300)];
  const toCorner = Math.atan2(1, 2);
  const ready = () => position(last, { groups: GROUPS });

  it("asks for a called pocket once the group is gone", () => {
    expect(rules.legalIntents(ready(), 0)).toMatchObject({ targets: [8], mustCallPocket: true });
    expect(rules.apply(ready(), 0, strike(toCorner, 0.25), ctx)).toEqual({ ok: false, error: "illegal_move" });
  });

  it.each([
    ["wins in the called pocket", 5, ["win", "loss"], "cleared"],
    ["loses in another pocket", 0, ["loss", "win"], "eight_wrong_pocket"],
  ])("%s", (_name, calledPocket, expected, ended) => {
    const after = play(ready(), strike(toCorner, 0.25, { calledPocket }));
    expect(rules.publicView(after.state).ended).toBe(ended);
    expect(after.events[0]).toMatchObject({ type: "shot", calledPocket });
    expect(rules.result(after.state)?.reason).toBe("normal");
    expect(outcomes(after.state)).toEqual(expected);
    expect(rules.toAct(after.state)).toEqual([]);
    expect(rules.apply(after.state, 0, strike(0), ctx)).toEqual({ ok: false, error: "illegal_move" });
  });

  it("loses when the cue ball drops after it", () => {
    const follow = { calledPocket: 5, spin: { x: 0, y: 1 } };
    const after = play(ready(), strike(toCorner, 0.8, follow));
    expect(fouls(after.events)).toEqual(["scratch"]);
    expect(outcomes(after.state)).toEqual(["loss", "win"]);
    expect(rules.publicView(after.state).ended).toBe("eight_with_foul");
  });

  it("loses when potted before the group is gone", () => {
    const state = position([...last, ball(1, 300, 700)], { groups: GROUPS });
    const after = play(state, strike(toCorner, 0.25, { calledPocket: 5 }));
    expect(outcomes(after.state)).toEqual(["loss", "win"]);
    expect(rules.publicView(after.state).ended).toBe("eight_early");
  });

  it("loses when it drops with the last ball of the group", () => {
    const state = position([ball(0, 1500, 750), ball(1, 1800, 900), ball(8, 1885, 942), ball(9, 300, 300)], { groups: GROUPS });
    const after = play(state, strike(toCorner, 0.4, { spin: { x: 0, y: 0.5 } }));
    expect(after.state.balls.map((entry) => entry.n)).toEqual([0, 9]);
    expect(fouls(after.events)).toEqual([]);
    expect(outcomes(after.state)).toEqual(["loss", "win"]);
    expect(rules.publicView(after.state).ended).toBe("eight_early");
  });

  it("goes to the player who stays", () => {
    const state = ready();
    const left = rules.forfeit(state, 0, ctx);
    expect(rules.result(left.state)?.reason).toBe("forfeit");
    expect(outcomes(left.state)).toEqual(["loss", "win"]);
    expect(rules.publicView(left.state)).not.toHaveProperty("ended");
    expect(rules.forfeit(left.state, 1, ctx)).toEqual({ state: left.state, events: [] });
    expect(rules.forfeit(state, 9, ctx)).toEqual({ state, events: [] });
  });
});

describe("illegal intents", () => {
  const state = position([ball(0, 450, 500), ball(1, 1000, 500), ball(8, 1700, 200)], { ballInHand: "anywhere" });
  const spin = { x: 0, y: 0 };

  it("refuses the seat that is not in turn", () => {
    expect(rules.apply(state, 1, strike(0), ctx)).toEqual({ ok: false, error: "not_your_turn" });
  });

  it.each([
    null,
    undefined,
    "shot",
    7,
    [],
    {},
    { type: "cheat" },
    { type: "shot", angle: 0, power: 0.5 },
    { type: "shot", angle: NaN, power: 0.5, spin },
    { type: "shot", angle: 1e308, power: 0.5, spin },
    { type: "shot", angle: 0, power: Infinity, spin },
    { type: "shot", angle: 0, power: 1.01, spin },
    { type: "shot", angle: 0, power: 0, spin },
    { type: "shot", angle: 0, power: -1, spin },
    { type: "shot", angle: "0", power: 0.5, spin },
    { type: "shot", angle: 0, power: 0.5, spin: { x: 0.8, y: 0.8 } },
    { type: "shot", angle: 0, power: 0.5, spin: { x: NaN, y: 0 } },
    { type: "shot", angle: 0, power: 0.5, spin: { x: 0, y: 0, z: 1 } },
    { type: "shot", angle: 0, power: 0.5, spin, calledPocket: 6 },
    { type: "shot", angle: 0, power: 0.5, spin, calledPocket: 1.5 },
    { type: "shot", angle: 0, power: 0.5, spin, extra: true },
    { type: "place", x: NaN, y: 500 },
    { type: "place", x: 500, y: Infinity },
    { type: "place", x: -1e308, y: 500 },
    { type: "place", x: 500 },
    { type: "place", x: 500, y: 500, extra: 1 },
  ])("answers bad_intent to %j without throwing", (intent) => {
    expect(rules.apply(state, 0, intent, ctx)).toEqual({ ok: false, error: "bad_intent" });
  });
});

describe("a whole match", () => {
  it("reaches a result with random legal shots", () => {
    for (let seed = 1; seed <= 8; seed++) {
      const random = seeded(seed);
      let { state } = rules.init({ mode: "bola-8", seats: [0, 1] }, random);
      for (let shots = 0; !rules.result(state); shots++) {
        expect(shots).toBeLessThan(2_000);
        const [seat] = rules.toAct(freeze(state));
        const legal = rules.legalIntents(state, seat!)!;
        const intent = strike(random.between(-Math.PI, Math.PI), random.between(0.2, 1), {
          ...(legal.mustCallPocket ? { calledPocket: random.randomInt(6) } : {}),
        });
        state = play(state, intent, seat).state;
        expectSoundTable(state.balls);
        expect(rules.publicView(state).balls).toHaveLength(state.balls.length);
      }
      expect(rules.legalIntents(state, 0)).toBeNull();
    }
  });
});

describe("who breaks", () => {
  it.each(["bola-8", "bola-9", "regra-brasileira"] as const)("gives `first` the break in %s", (mode) => {
    const { state } = rules.init({ mode, seats: [4, 2], first: 4 }, seeded(3));
    expect(rules.toAct(state)).toEqual([4]);
    expect(rules.legalIntents(state, 4)).not.toBeNull();
    expect(rules.legalIntents(state, 2)).toBeNull();
    expect(state.seats).toEqual([2, 4]);
  });

  it.each(["bola-8", "bola-9", "regra-brasileira"] as const)("is the lowest chair without `first` in %s", (mode) => {
    const { state } = rules.init({ mode, seats: [4, 2] }, seeded(3));
    expect(rules.toAct(state)).toEqual([2]);
  });

  it("refuses a `first` that is not seated", () => {
    expect(() => rules.init({ mode: "bola-8", seats: [0, 1], first: 2 }, seeded(3))).toThrow("invalid pool setup");
  });
});
