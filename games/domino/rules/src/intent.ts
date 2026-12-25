import { MAX_PIP } from "./tiles.ts";
import type { DominoIntent } from "./types.ts";

const isPip = (value: unknown): value is number =>
  typeof value === "number" && Number.isInteger(value) && value >= 0 && value <= MAX_PIP;

/** Strict parse of untrusted input; null when the shape is wrong. Extra keys are rejected. */
export function parseIntent(raw: unknown): DominoIntent | null {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return null;
  const { type, tile, end } = raw as Record<string, unknown>;
  const keys = Object.keys(raw).length;
  if (type === "draw" || type === "pass") return keys === 1 ? { type } : null;
  if (type !== "play" || keys !== 3) return null;
  if (end !== "left" && end !== "right") return null;
  if (!Array.isArray(tile) || tile.length !== 2) return null;
  const [a, b] = tile as unknown[];
  return isPip(a) && isPip(b) ? { type, tile: [a, b], end } : null;
}
