import assert from "node:assert/strict";
import { appendFileSync, cpSync, mkdirSync, mkdtempSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { test } from "node:test";

import { problems } from "./community.ts";

const EXAMPLE = resolve(import.meta.dirname, "../../games/velha/godot");

/** The example with `change` made to a copy of it. */
function changed(change: (folder: string) => void): string[] {
  const folder = mkdtempSync(join(tmpdir(), "community-test-"));
  try {
    cpSync(EXAMPLE, folder, { recursive: true });
    change(folder);
    return problems(folder);
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
}
const added = (path: string, text: string) => changed((folder) => {
  mkdirSync(dirname(join(folder, path)), { recursive: true });
  writeFileSync(join(folder, path), text);
});

test("o exemplo passa", () => assert.deepEqual(problems(EXAMPLE), []));

for (const [what, path, text] of [
  ["cena binária", "outra.scn", ""],
  ["script compilado", "a.gdc", ""],
  ["biblioteca", "a.gdextension", ""],
  ["pasta addons", "addons/a/b.gd", "extends Node"],
  ["override do projeto", "override.cfg", ""],
  ["script de editor", "a.gd", "@tool\nextends Node"],
  ["chamada proibida no script", "a.gd", "extends Node\nvar a = HTTPRequest.new()"],
  ["chamada proibida dentro da cena", "a.tscn", 'script/source = "var a = ClassDB"'],
  ["outra ponte", "bridge/bridge.gd", "extends Node"],
]) {
  test(`recusa: ${what}`, () => assert.equal(added(path!, text!).length, 1));
}

test("recusa plugin do editor no projeto", () => {
  assert.equal(changed((folder) => appendFileSync(join(folder, "project.godot"), "\n[editor_plugins]\n")).length, 1);
});

test("recusa atalho", { skip: process.platform === "win32" }, () => {
  assert.equal(changed((folder) => symlinkSync("/etc/hostname", join(folder, "a.txt"))).length, 1);
});
