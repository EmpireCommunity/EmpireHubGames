import type { LudoIntent } from "./types.ts";

/** Strict parse of untrusted input; null when the shape is wrong. Extra keys are rejected. */
export function parseIntent(raw: unknown): LudoIntent | null {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return null;
  const { type, pawn } = raw as Record<string, unknown>;
  const keys = Object.keys(raw).length;
  if (type === "roll") return keys === 1 ? { type } : null;
  if (type !== "move" || keys !== 2) return null;
  return typeof pawn === "number" && Number.isInteger(pawn) && pawn >= 0 && pawn < 4 ? { type, pawn } : null;
}
