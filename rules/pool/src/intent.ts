import { TABLE_HEIGHT, TABLE_WIDTH } from "./table.ts";
import type { PoolIntent } from "./types.ts";

const within = (value: unknown, low: number, high: number): value is number =>
  typeof value === "number" && Number.isFinite(value) && value >= low && value <= high;

const isObject = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);

const hasOnly = (value: Record<string, unknown>, keys: readonly string[]): boolean =>
  Object.keys(value).every((key) => keys.includes(key));

/** Strict parse of untrusted input; null when the shape or a range is wrong. */
export function parseIntent(raw: unknown): PoolIntent | null {
  if (!isObject(raw)) return null;
  const { type, angle, power, spin, calledPocket, x, y } = raw;

  if (type === "place") {
    if (!hasOnly(raw, ["type", "x", "y"])) return null;
    return within(x, 0, TABLE_WIDTH) && within(y, 0, TABLE_HEIGHT) ? { type, x, y } : null;
  }

  if (type !== "shot" || !hasOnly(raw, ["type", "angle", "power", "spin", "calledPocket"])) return null;
  if (!within(angle, -2 * Math.PI, 2 * Math.PI) || !within(power, 0, 1) || power === 0) return null;
  if (!isObject(spin) || !hasOnly(spin, ["x", "y"]) || !within(spin.x, -1, 1) || !within(spin.y, -1, 1)) return null;
  if (spin.x ** 2 + spin.y ** 2 > 1 + 1e-9) return null;
  const shot = { type, angle, power, spin: { x: spin.x, y: spin.y } } as const;
  if (calledPocket === undefined) return shot;
  return within(calledPocket, 0, 5) && Number.isInteger(calledPocket) ? { ...shot, calledPocket } : null;
}
