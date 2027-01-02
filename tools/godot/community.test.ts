import assert from "node:assert/strict";
import { appendFileSync, chmodSync, cpSync, mkdirSync, mkdtempSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { test } from "node:test";

import { pack, problems } from "./community.ts";

const EXAMPLE = resolve(import.meta.dirname, "../../games/game-tabletop-tic_tac_toe-2-2/godot");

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
  ["script dentro da cena", "a.tscn", 'script/source = "extends Node"'],
  ["recurso de script", "a.tres", '[gd_resource type="GDScript"]'],
  ["caractere escapado na cena", "a.tscn", 'text = "\\u0040"'],
  ["outra ponte", "bridge/bridge.gd", "extends Node"],
]) {
  test(`recusa: ${what}`, () => assert.equal(added(path!, text!).length, 1));
}

test("recusa plugin do editor no projeto", () => {
  assert.equal(changed((folder) => appendFileSync(join(folder, "project.godot"), '\neditor_plugins/enabled=PackedStringArray("res://a.cfg")\n')).length, 1);
});

test("recusa atalho", { skip: process.platform === "win32" }, () => {
  assert.equal(changed((folder) => symlinkSync("/etc/hostname", join(folder, "a.txt"))).length, 1);
});

// A stand-in for Godot: what matters is that its errors, on stderr, and its exit are read.
for (const [what, script] of [["um erro no stderr", "echo 'SCRIPT ERROR: a' >&2"], ["saída com falha", "exit 3"]]) {
  test(`não empacota com ${what}`, { skip: process.platform === "win32" }, () => {
    const folder = mkdtempSync(join(tmpdir(), "community-godot-"));
    try {
      const godot = join(folder, "godot");
      writeFileSync(godot, `#!/bin/sh\n${script}\n`);
      chmodSync(godot, 0o755);
      assert.throws(() => pack(EXAMPLE, join(folder, "a.pck"), godot), /ERROR: a|terminou com 3/);
    } finally {
      rmSync(folder, { recursive: true, force: true });
    }
  });
}
