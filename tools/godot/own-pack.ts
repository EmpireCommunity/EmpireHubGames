// node tools/godot/own-pack.ts build/web/index.pck
// Our pack holds only our folders (godot/). A new table adds its name here.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

const FOLDERS = new Set([".godot", "art", "bridge", "capote", "checkers", "chess", "discard", "domino", "fonts", "ludo",
  "pool", "shared", "sounds", "truco"]);
const FILES = /^(project\.binary|(main|baked)\.(gd|gd\.remap|gdc|tscn|tscn\.remap))$/;

/** The names inside a pack of format 4 (Godot 4.8). */
export function names(pack: Buffer): string[] {
  if (pack.toString("latin1", 0, 4) !== "GDPC" || pack.readUInt32LE(4) !== 4) throw new Error("formato de pacote desconhecido");
  let at = Number(pack.readBigUInt64LE(32));
  const count = pack.readUInt32LE(at);
  at += 4;
  return Array.from({ length: count }, () => {
    const length = pack.readUInt32LE(at);
    const name = pack.toString("utf8", at + 4, at + 4 + length).replace(/\0+$/, "");
    at += 4 + length + 8 + 8 + 16 + 4; // offset, size, md5, flags
    return name;
  });
}

export function unknown(paths: string[]): string[] {
  return paths.filter((path) => {
    const parts = path.replace("res://", "").split("/");
    return parts.length > 1 ? !FOLDERS.has(parts[0]!) : !FILES.test(parts[0]!);
  });
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const all = names(readFileSync(resolve(process.argv[2]!)));
  const extra = unknown(all);
  for (const path of extra) console.error(`not ours: ${path}`.replace(/[\x00-\x1f\x7f]/g, "?").replace(/::/g, ": :"));
  console.log(`${all.length} files in the pack, ${extra.length} not ours`);
  process.exit(all.length > 0 && extra.length === 0 ? 0 : 1);
}
