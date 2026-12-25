import assert from "node:assert/strict";
import { test } from "node:test";

import { unknown } from "./own-pack.ts";

test("só as nossas pastas entram no nosso pacote", () => {
  const ours = ["res://main.gdc", "project.binary", "pool/pool_table.gdc", ".godot/imported/a.ctex"];
  assert.deepEqual(unknown(ours), []);
  assert.deepEqual(unknown([...ours, "res://velha/velha.gdc", "games/velha/a.gd", "velha.gdc"]).length, 3);
});
