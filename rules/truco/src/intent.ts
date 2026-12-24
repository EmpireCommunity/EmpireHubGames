import type { TrucoIntent } from "./types.ts";

/** Strict parse of untrusted input; null when the shape is wrong. Extra keys are rejected. */
export function parseIntent(raw: unknown): TrucoIntent | null {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return null;
  const { type, index, covered, play } = raw as Record<string, unknown>;
  const keys = Object.keys(raw).length;
  if (type === "raise" || type === "accept" || type === "run") return keys === 1 ? { type } : null;
  if (type === "decide") return keys === 2 && typeof play === "boolean" ? { type, play } : null;
  if (type !== "play" || (index !== 0 && index !== 1 && index !== 2)) return null;
  if (keys === 2) return { type, index };
  return keys === 3 && covered === true ? { type, index, covered } : null;
}
