import { isCard, isWild } from "./cards.ts";
import type { Colour, DiscardIntent } from "./types.ts";

const isColour = (value: unknown): value is Colour => value === 0 || value === 1 || value === 2 || value === 3;

/** Strict parse of untrusted input; null when the shape is wrong. Unknown fields are refused. */
export function parseIntent(raw: unknown): DiscardIntent | null {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return null;
  const { type, card, colour } = raw as Record<string, unknown>;
  const fields = Object.keys(raw).length;
  if (type === "draw" || type === "pass") return fields === 1 ? { type } : null;
  if (type !== "play" || !isCard(card)) return null;
  // A wild names its colour; no other card may.
  if (isWild(card)) return fields === 3 && isColour(colour) ? { type, card, colour } : null;
  return fields === 2 ? { type, card } : null;
}
