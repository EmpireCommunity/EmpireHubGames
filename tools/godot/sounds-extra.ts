// node tools/godot/sounds-extra.ts godot/shared/sounds.gd sounds-extra build/web
// The takes left out of the pack: each file of the folder is the one the table names, small and short, and only such
// files are copied beside index.pck, with sounds.sha256 (the format of sha256sum) for whoever copies them next.
import { createHash } from "node:crypto";
import { copyFileSync, existsSync, lstatSync, readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

import { names } from "./own-pack.ts";

// Raising a cap is the owner's decision.
export const LIMITS = { bytes: 64 * 1024, seconds: 10, total: 600 * 1024, files: 100 };
const NAME = /^([a-z0-9_]+)-([0-9a-f]{16,64})\.ogg$/;
const LINE = /\[\s*"([^"]*)",\s*"([0-9a-f]{64})",\s*(\d+),\s*-?[\d.]+(?:,\s*\d+)?\s*\]/g;

export type Entry = { name: string; sha256: string; size: number };

/** The files of EXTRA in shared/sounds.gd. Every row must be read: one that cannot refuses the export. */
export function table(source: string): Entry[] {
  const block = /^const EXTRA := \{\n([\s\S]*?)^\}/m.exec(source);
  if (!block) throw new Error("EXTRA not found in sounds.gd");
  const rows = block[1]!.replace(/#.*$/gm, "");
  // What is left once the rows are out may only be the keys and the closing of their lists.
  if (rows.replace(LINE, "").replace(/"[\w.]+":\s*\[|[\s,\]]/g, "")) throw new Error("a row of EXTRA cannot be read");
  return [...rows.matchAll(LINE)].map(([, name, sha256, size]) => ({ name: name!, sha256: sha256!, size: Number(size) }));
}

/** Length of an Ogg Vorbis file of one stream, from the last granule position and the rate. */
export function seconds(ogg: Buffer): number {
  let at = 0;
  let rate = 0;
  let serial: number | undefined;
  let last = 0n;
  while (at < ogg.length) {
    if (ogg.toString("latin1", at, at + 4) !== "OggS") throw new Error("not an Ogg file");
    const segments = ogg.readUInt8(at + 26);
    const body = at + 27 + segments;
    const end = body + ogg.subarray(at + 27, body).reduce((sum, length) => sum + length, 0);
    if (end > ogg.length) throw new Error("cut Ogg page");
    serial ??= ogg.readUInt32LE(at + 14);
    if (ogg.readUInt32LE(at + 14) !== serial) throw new Error("more than one Ogg stream");
    if (at === 0 && ogg.toString("latin1", body, body + 7) === "\x01vorbis") rate = ogg.readUInt32LE(body + 12);
    const granule = ogg.readBigInt64LE(at + 6); // -1: no packet ends here
    if (granule > last) last = granule;
    at = end;
  }
  if (!rate || !last) throw new Error("not an Ogg Vorbis file with sound");
  return Number(last) / rate;
}

const sha256 = (data: Buffer) => createHash("sha256").update(data).digest("hex");

/** Why the folder does not match the table or the caps; empty when it does. Names are checked before they are shown. */
export function refusals(entries: Entry[], folder: string): string[] {
  const problems: string[] = [];
  const listed = new Map(entries.map((entry) => [entry.name, entry]));
  const found = existsSync(folder) ? readdirSync(folder) : [];
  if (listed.size !== entries.length) problems.push("a name is listed twice");
  let total = 0;
  for (const name of found) {
    const hash = NAME.exec(name)?.[2];
    if (!hash) {
      problems.push(`bad file name: ${name.replace(/[^\w.-]/g, "?")}`);
      continue;
    }
    const entry = listed.get(name);
    const path = join(folder, name);
    if (!lstatSync(path).isFile()) problems.push(`not a regular file: ${name}`);
    else if (!entry) problems.push(`not in the table: ${name}`);
    else if (statSync(path).size > LIMITS.bytes) problems.push(`over ${LIMITS.bytes} bytes: ${name}`);
    else {
      const data = readFileSync(path);
      total += data.length;
      if (data.length !== entry.size || sha256(data) !== entry.sha256 || !entry.sha256.startsWith(hash)) {
        problems.push(`size or hash differ: ${name}`);
      } else {
        try {
          if (seconds(data) > LIMITS.seconds) problems.push(`over ${LIMITS.seconds} s: ${name}`);
        } catch (error) {
          problems.push(`${(error as Error).message}: ${name}`);
        }
      }
    }
  }
  for (const name of listed.keys()) {
    if (!NAME.test(name)) problems.push("bad name in the table");
    else if (!found.includes(name)) problems.push(`no file: ${name}`);
  }
  if (total > LIMITS.total) problems.push(`the set is over ${LIMITS.total} bytes`);
  if (found.length > LIMITS.files) problems.push(`more than ${LIMITS.files} files`);
  return problems;
}

/** Takes of the folder that are also inside the pack, where they would be downloaded twice. */
export function packed(entries: Entry[], paths: string[]): string[] {
  return entries
    .filter(({ name }) => {
      const stem = `${NAME.exec(name)?.[1]}.ogg`;
      return paths.some((path) => path.includes(name) || path.includes(`/${stem}`));
    })
    .map(({ name }) => `also in index.pck: ${name}`);
}

/** Copies the checked files into the export and lists them; returns their total size. */
export function add(entries: Entry[], folder: string, web: string): number {
  if (entries.length === 0) return 0;
  for (const { name } of entries) copyFileSync(join(folder, name), join(web, name));
  const listed = [...entries].sort((a, b) => (a.name < b.name ? -1 : 1));
  writeFileSync(join(web, "sounds.sha256"), listed.map((entry) => `${entry.sha256}  ${entry.name}\n`).join(""));
  for (const { name, sha256: expected } of entries) {
    if (sha256(readFileSync(join(web, name))) !== expected) throw new Error(`copy differs: ${name}`);
  }
  return entries.reduce((sum, entry) => sum + entry.size, 0);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [source, folder, web] = process.argv.slice(2).map((path) => resolve(path));
  const entries = table(readFileSync(source!, "utf8"));
  const problems = [...refusals(entries, folder!), ...packed(entries, names(readFileSync(join(web!, "index.pck"))))];
  for (const problem of problems) console.error(problem);
  if (problems.length > 0) process.exit(1);
  const total = add(entries, folder!, web!);
  console.log(`Sounds beside the pack: ${entries.length} files, ${total} bytes (limits ${LIMITS.files} and ${LIMITS.total})`);
}
