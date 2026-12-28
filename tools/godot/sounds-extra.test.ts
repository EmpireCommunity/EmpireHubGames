import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { existsSync, mkdtempSync, readdirSync, readFileSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";

import { add, LIMITS, packed, refusals, seconds, table, type Entry } from "./sounds-extra.ts";

const root = join(import.meta.dirname, "../..");
const folder = join(root, "sounds-extra");
const real = () => table(readFileSync(join(root, "godot/shared/sounds.gd"), "utf8"));
const temporary = () => mkdtempSync(join(tmpdir(), "sounds-"));
const sha = (data: Buffer) => createHash("sha256").update(data).digest("hex");

/** One page of an Ogg stream. */
function page(granule: number, body: Buffer): Buffer {
  const header = Buffer.alloc(27);
  header.write("OggS");
  header.writeBigInt64LE(BigInt(granule), 6);
  header.writeUInt8(Math.floor(body.length / 255) + 1, 26);
  const lacing = [...Array<number>(Math.floor(body.length / 255)).fill(255), body.length % 255];
  return Buffer.concat([header, Buffer.from(lacing), body]);
}

/** Enough of a Vorbis file for its length and size. */
function ogg(length: number, padding = 0): Buffer {
  const id = Buffer.alloc(30);
  id.write("\x01vorbis", "latin1");
  id.writeUInt32LE(1000, 12);
  const pages = [page(0, id)];
  for (let left = padding; left > 0; left -= 60_000) pages.push(page(0, Buffer.alloc(Math.min(left, 60_000))));
  return Buffer.concat([...pages, page(length * 1000, Buffer.alloc(0))]);
}

function put(directory: string, stem: string, data: Buffer): Entry {
  const name = `${stem}-${sha(data).slice(0, 16)}.ogg`;
  writeFileSync(join(directory, name), data);
  return { name, sha256: sha(data), size: data.length };
}

test("every name in the table has its file and every file its name", () => {
  const entries = real();
  assert.equal(entries.length, readdirSync(folder).length);
  assert.ok(entries.length > 0);
  assert.deepEqual(refusals(entries, folder), []);
});

test("the files and their list go beside the pack", () => {
  const web = temporary();
  const entries = real();
  add(entries, folder, web);
  assert.equal(readdirSync(web).length, entries.length + 1);
  assert.equal(readFileSync(join(web, "sounds.sha256"), "utf8").split("\n").length, entries.length + 1);
});

test("a row that cannot be read refuses, even with no file of its own", () => {
  const good = `["a-0123456789abcdef.ogg", "${"0".repeat(64)}", 1, 0.0],`;
  const source = (row: string) => `const EXTRA := {\n\t"k": [\n\t\t${good}\n\t\t${row}\n\t],\n}\n`;
  assert.equal(table(source("# a comment")).length, 1);
  assert.throws(() => table(source(good.replace("0.0]", "0.0, 1.5]"))), /cannot be read/);
});

test("no files and no table leaves no list", () => {
  const web = temporary();
  assert.equal(add([], folder, web), 0);
  assert.ok(!existsSync(join(web, "sounds.sha256")));
});

test("a wrong hash, a link, a bad name, a missing and an extra file refuse", () => {
  const directory = temporary();
  const good = put(directory, "a", ogg(1));
  assert.deepEqual(refusals([good], directory), []);
  assert.match(String(refusals([{ ...good, sha256: "0".repeat(64) }], directory)), /size or hash differ/);
  assert.match(String(refusals([], directory)), /not in the table/);
  assert.match(String(refusals([good, { ...good, name: "b-0123456789abcdef.ogg" }], directory)), /no file/);

  const linked = temporary();
  symlinkSync(join(directory, good.name), join(linked, good.name));
  assert.match(String(refusals([good], linked)), /not a regular file/);

  writeFileSync(join(directory, "Bad::name.ogg"), "");
  assert.match(String(refusals([good], directory)), /bad file name: Bad\?\?name\.ogg/);
});

test("each cap refuses", () => {
  const long = temporary();
  assert.match(String(refusals([put(long, "a", ogg(LIMITS.seconds + 1))], long)), /over 10 s/);

  const big = temporary();
  assert.match(String(refusals([put(big, "a", ogg(1, LIMITS.bytes))], big)), /over 65536 bytes/);

  const heavy = temporary();
  const full = Array.from({ length: 11 }, (_, i) => put(heavy, `a${i}`, ogg(1, 60_000)));
  assert.match(String(refusals(full, heavy)), /the set is over/);

  const many = temporary();
  const all = Array.from({ length: LIMITS.files + 1 }, (_, i) => put(many, `a${i}`, ogg(1)));
  assert.match(String(refusals(all, many)), /more than 100 files/);
});

test("the length of a file is its last granule over its rate", () => {
  assert.equal(seconds(ogg(3)), 3);
  assert.throws(() => seconds(Buffer.from("<html>")), /not an Ogg file/);
});

test("a take of the folder inside the pack refuses", () => {
  const [entry] = real();
  const stem = entry!.name.replace(/-[0-9a-f]+\.ogg$/, "");
  assert.equal(packed([entry!], [`res://sounds/own/${stem}.ogg.import`]).length, 1);
  assert.equal(packed([entry!], ["res://sounds/own/other.ogg.import"]).length, 0);
});
