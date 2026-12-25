import { TABLE_HEIGHT, TABLE_WIDTH } from "./table.ts";
import type { PoolIntent, PoolPreview, Shot } from "./types.ts";

const within = (value: unknown, low: number, high: number): value is number =>
  typeof value === "number" && Number.isFinite(value) && value >= low && value <= high;

const isObject = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);

const hasOnly = (value: Record<string, unknown>, keys: readonly string[]): boolean =>
  Object.keys(value).every((key) => keys.includes(key));

/** One of the six pockets. */
const isPocket = (value: unknown): value is number => within(value, 0, 5) && Number.isInteger(value);

const onTable = (x: unknown, y: unknown): boolean => within(x, 0, TABLE_WIDTH) && within(y, 0, TABLE_HEIGHT);

/** Angle, power and spin rebuilt from untrusted values; null when a range is wrong. Power may be 0 here. */
function parseAim(angle: unknown, power: unknown, spin: unknown): Shot | null {
  if (!within(angle, -2 * Math.PI, 2 * Math.PI) || !within(power, 0, 1)) return null;
  if (!isObject(spin) || !hasOnly(spin, ["x", "y"]) || !within(spin.x, -1, 1) || !within(spin.y, -1, 1)) return null;
  if (spin.x ** 2 + spin.y ** 2 > 1 + 1e-9) return null;
  return { angle, power, spin: { x: spin.x, y: spin.y } };
}

/** Strict parse of an untrusted preview, shape and ranges only; where the cue ball may go depends on the state. */
export function parsePreview(raw: unknown): PoolPreview | null {
  if (!isObject(raw) || !hasOnly(raw, ["angle", "power", "spin", "calledPocket", "cue"])) return null;
  const parsed = parseAim(raw.angle, raw.power, raw.spin);
  const { calledPocket, cue } = raw;
  if (!parsed || (calledPocket !== undefined && !isPocket(calledPocket))) return null;
  const aim = calledPocket === undefined ? parsed : { ...parsed, calledPocket };
  if (cue === undefined) return aim;
  if (!isObject(cue) || !hasOnly(cue, ["x", "y"]) || !onTable(cue.x, cue.y)) return null;
  return { ...aim, cue: { x: cue.x as number, y: cue.y as number } };
}

/** Strict parse of untrusted input; null when the shape or a range is wrong. */
export function parseIntent(raw: unknown): PoolIntent | null {
  if (!isObject(raw)) return null;
  const { type, angle, power, spin, calledPocket, x, y } = raw;

  if (type === "place") {
    if (!hasOnly(raw, ["type", "x", "y"])) return null;
    return onTable(x, y) ? { type, x: x as number, y: y as number } : null;
  }

  if (type !== "shot" || !hasOnly(raw, ["type", "angle", "power", "spin", "calledPocket"])) return null;
  const aim = parseAim(angle, power, spin);
  if (!aim || aim.power === 0) return null;
  const shot = { type, ...aim } as const;
  if (calledPocket === undefined) return shot;
  return isPocket(calledPocket) ? { ...shot, calledPocket } : null;
}
