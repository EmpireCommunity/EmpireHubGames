// Table physics, independent of any mode: fixed step, with the exact time of every contact inside a step.
import { BALL_RADIUS, CUSHIONS, JAWS, pocketAt } from "./table.ts";
import type { Ball, Shot, Track } from "./types.ts";

export interface PhysicsConfig {
  /** Cue ball speed at full power, units per second. */
  maxSpeed: number;
  /** Deceleration is friction + drag * speed. */
  friction: number;
  drag: number;
  stopSpeed: number;
  stepMs: number;
  /** Table time after which every ball stops where it is. */
  maxMs: number;
  ballRestitution: number;
  cushionRestitution: number;
  follow: number;
  sideSpin: number;
  /** Bounds CPU: after this many contacts every ball stops where it is. */
  maxContacts: number;
  /** Bounds output: after this many track keys every ball stops where it is. */
  maxKeys: number;
}

export const PHYSICS: Readonly<PhysicsConfig> = {
  maxSpeed: 5000,
  friction: 180,
  drag: 0.35,
  stopSpeed: 6,
  stepMs: 5,
  maxMs: 20_000,
  ballRestitution: 0.95,
  cushionRestitution: 0.8,
  follow: 0.25,
  sideSpin: 0.35,
  maxContacts: 1000,
  maxKeys: 2200,
};

const KEY_EVERY_MS = 100;

export interface Body extends Ball {
  vx: number;
  vy: number;
  on: boolean;
}

export interface Simulation {
  /** Balls still on the table, at rest. */
  balls: Ball[];
  tracks: Track[];
  durationMs: number;
  /** First ball the cue ball touched. */
  firstContact: number | null;
  railAfterContact: boolean;
  /** Object balls that touched a cushion. */
  railed: number[];
  potted: { n: number; pocket: number }[];
}

interface Contact {
  time: number;
  body: Body;
  /** Another ball, or the normal of the cushion at the point of contact. */
  other: Body | { nx: number; ny: number };
}

const isMoving = (body: Body): boolean => body.on && (body.vx !== 0 || body.vy !== 0);
const speed = (body: Body): number => Math.hypot(body.vx, body.vy);

/** Time until a point at (dx, dy) moving at (vx, vy) comes within `reach` of the origin; null if it never does. */
function timeToReach(dx: number, dy: number, vx: number, vy: number, reach: number): number | null {
  const approach = dx * vx + dy * vy;
  if (approach >= -1e-9) return null;
  const gap = dx * dx + dy * dy - reach * reach;
  if (gap <= 0) return 0;
  const squared = vx * vx + vy * vy;
  const discriminant = approach * approach - squared * gap;
  return discriminant <= 0 ? null : (-approach - Math.sqrt(discriminant)) / squared;
}

function earliestContact(bodies: readonly Body[], within: number): Contact | null {
  let best: Contact | null = null;
  const offer = (time: number | null, body: Body, other: Contact["other"]) => {
    if (time !== null && time <= within && (!best || time < best.time)) best = { time, body, other };
  };

  for (let i = 0; i < bodies.length; i++) {
    const body = bodies[i]!;
    if (!body.on) continue;
    for (let j = i + 1; j < bodies.length; j++) {
      const other = bodies[j]!;
      if (!other.on || (!isMoving(body) && !isMoving(other))) continue;
      const time = timeToReach(body.x - other.x, body.y - other.y, body.vx - other.vx, body.vy - other.vy, 2 * BALL_RADIUS);
      offer(time, body, other);
    }
    if (!isMoving(body)) continue;
    for (const { axis, at, normal, from, to } of CUSHIONS) {
      const towards = (axis === "x" ? body.vx : body.vy) * -normal;
      if (towards <= 1e-9) continue;
      const gap = ((axis === "x" ? body.x : body.y) - at) * normal - BALL_RADIUS;
      // A ball already past the line is in a pocket mouth, where only the jaws can stop it.
      if (gap < -1e-6) continue;
      const time = Math.max(0, gap) / towards;
      const along = axis === "x" ? body.y + body.vy * time : body.x + body.vx * time;
      if (along >= from && along <= to) offer(time, body, axis === "x" ? { nx: normal, ny: 0 } : { nx: 0, ny: normal });
    }
    for (const jaw of JAWS) {
      const dx = body.x - jaw.x;
      const dy = body.y - jaw.y;
      const time = timeToReach(dx, dy, body.vx, body.vy, BALL_RADIUS);
      if (time === null || time > within) continue;
      const nx = dx + body.vx * time;
      const ny = dy + body.vy * time;
      const length = Math.hypot(nx, ny);
      offer(time, body, { nx: nx / length, ny: ny / length });
    }
  }
  return best;
}

export function simulate(
  start: readonly Ball[],
  shot: Shot,
  config: Readonly<PhysicsConfig> = PHYSICS,
  observe?: (bodies: readonly Body[]) => void,
): Simulation {
  const bodies: Body[] = start.map((ball) => ({ n: ball.n, x: ball.x, y: ball.y, vx: 0, vy: 0, on: true }));
  const cue = bodies.find((body) => body.n === 0)!;
  cue.vx = Math.cos(shot.angle) * shot.power * config.maxSpeed;
  cue.vy = Math.sin(shot.angle) * shot.power * config.maxSpeed;
  let sideSpin = shot.spin.x;
  const follow = shot.spin.y;

  const tracks = new Map<number, Track>();
  let keys = 0;
  let durationMs = 0;
  const record = (body: Body, ms: number) => {
    const track = tracks.get(body.n) ?? { n: body.n, keys: [] };
    tracks.set(body.n, track);
    const key: [number, number, number] = [ms, Math.round(body.x), Math.round(body.y)];
    if (track.keys.at(-1)?.[0] === ms) track.keys[track.keys.length - 1] = key;
    else {
      track.keys.push(key);
      keys++;
    }
    durationMs = Math.max(durationMs, ms);
    return track;
  };
  record(cue, 0);

  let firstContact: number | null = null;
  let railAfterContact = false;
  const railed = new Set<number>();
  const potted: Simulation["potted"] = [];
  let contacts = 0;

  const sink = (ms: number) => {
    for (const body of bodies) {
      if (!body.on) continue;
      const pocket = pocketAt(body.x, body.y);
      if (pocket < 0) continue;
      record(body, ms).pocket = pocket;
      body.on = false;
      potted.push({ n: body.n, pocket });
    }
  };

  const bounce = (body: Body, nx: number, ny: number) => {
    const before = speed(body);
    const into = body.vx * nx + body.vy * ny;
    body.vx -= (1 + config.cushionRestitution) * into * nx;
    body.vy -= (1 + config.cushionRestitution) * into * ny;
    if (body.n === 0) {
      // Side spin pushes along the cushion, to the shooter's side of the spin; never beyond the incoming speed.
      const push = sideSpin * config.sideSpin * Math.abs(into);
      body.vx += push * ny;
      body.vy -= push * nx;
      sideSpin /= 2;
      const after = speed(body);
      if (after > before) {
        body.vx *= before / after;
        body.vy *= before / after;
      }
    } else railed.add(body.n);
    if (firstContact !== null) railAfterContact = true;
  };

  const collide = (a: Body, b: Body) => {
    const distance = Math.hypot(b.x - a.x, b.y - a.y);
    const nx = (b.x - a.x) / distance;
    const ny = (b.y - a.y) / distance;
    const struck = firstContact === null && (a.n === 0 || b.n === 0);
    const before = { vx: cue.vx, vy: cue.vy };
    const energy = a.vx ** 2 + a.vy ** 2 + b.vx ** 2 + b.vy ** 2;
    const change = ((1 + config.ballRestitution) / 2) * ((b.vx - a.vx) * nx + (b.vy - a.vy) * ny);
    a.vx += change * nx;
    a.vy += change * ny;
    b.vx -= change * nx;
    b.vy -= change * ny;
    if (!struck) return;

    const object = a.n === 0 ? b : a;
    firstContact = object.n;
    // Follow and draw act once, on this contact, limited to the energy the collision left unused.
    const bx = before.vx * follow * config.follow;
    const by = before.vy * follow * config.follow;
    const squared = bx * bx + by * by;
    if (squared === 0) return;
    const budget = energy - (object.vx ** 2 + object.vy ** 2);
    const dot = cue.vx * bx + cue.vy * by;
    const excess = cue.vx ** 2 + cue.vy ** 2 - budget;
    const share = Math.min(1, (-dot + Math.sqrt(Math.max(0, dot * dot - squared * excess))) / squared);
    cue.vx += bx * share;
    cue.vy += by * share;
  };

  const stepSeconds = config.stepMs / 1000;
  const steps = Math.ceil(config.maxMs / config.stepMs);
  let now = 0;

  table: for (let step = 0; step < steps && bodies.some(isMoving); step++) {
    let left = stepSeconds;
    while (left > 0) {
      const contact = earliestContact(bodies, left);
      const time = contact ? contact.time : left;
      for (const body of bodies) {
        if (!isMoving(body)) continue;
        body.x += body.vx * time;
        body.y += body.vy * time;
      }
      left -= time;
      now = Math.round((step + 1) * config.stepMs - left * 1000);
      sink(now);
      if (!contact) break;

      const { body, other } = contact;
      if (!body.on) continue;
      if ("n" in other) {
        if (!other.on) continue;
        collide(body, other);
        record(body, now);
        record(other, now);
      } else {
        bounce(body, other.nx, other.ny);
        record(body, now);
      }
      observe?.(bodies);
      if (++contacts >= config.maxContacts || keys >= config.maxKeys) break table;
    }

    now = (step + 1) * config.stepMs;
    for (const body of bodies) {
      if (!isMoving(body)) continue;
      const before = speed(body);
      const after = before - (config.friction + config.drag * before) * stepSeconds;
      if (after <= config.stopSpeed) {
        body.vx = 0;
        body.vy = 0;
        record(body, now);
      } else {
        body.vx *= after / before;
        body.vy *= after / before;
        if (now % KEY_EVERY_MS === 0) record(body, now);
      }
    }
    observe?.(bodies);
    if (keys >= config.maxKeys) break;
  }

  // Out of table time or budget: whatever still moves stops here.
  for (const body of bodies) {
    if (!isMoving(body)) continue;
    record(body, now);
    body.vx = 0;
    body.vy = 0;
  }

  return {
    balls: bodies.filter((body) => body.on).map(({ n, x, y }) => ({ n, x, y })),
    tracks: [...tracks.values()],
    durationMs,
    firstContact,
    railAfterContact,
    railed: [...railed],
    potted,
  };
}
