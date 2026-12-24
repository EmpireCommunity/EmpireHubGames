import type { CapoteIntent } from "./types.ts";

/** Strict parse of untrusted input; null when the shape is wrong. Extra keys are rejected. */
export function parseIntent(raw: unknown): CapoteIntent | null {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw) || Object.keys(raw).length !== 2) return null;
  const { type, tricks, card } = raw as Record<string, unknown>;
  if (type === "bid") return typeof tricks === "number" && Number.isSafeInteger(tricks) ? { type, tricks } : null;
  return type === "play" && typeof card === "string" ? { type, card } : null;
}
