import type { CheckersIntent } from "./types.ts";

/** Twelve captures, the most there can be, plus the starting square. */
const MAX_PATH = 13;

const isSquare = (value: unknown): value is number =>
  typeof value === "number" && Number.isInteger(value) && value >= 0 && value < 64;

/** Strict parse of untrusted input; null when the shape is wrong. Extra keys are rejected. */
export function parseIntent(raw: unknown): CheckersIntent | null {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return null;
  const { type, path } = raw as Record<string, unknown>;
  if (type !== "move" || Object.keys(raw).length !== 2) return null;
  if (!Array.isArray(path) || path.length < 2 || path.length > MAX_PATH) return null;
  // Array.from turns holes into undefined, which `every` would otherwise skip.
  const squares: unknown[] = Array.from(path);
  return squares.every(isSquare) ? { type, path: squares } : null;
}
