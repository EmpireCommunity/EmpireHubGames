// node tools/manifest/validate.ts [--with-rules] [games/<id> ...]
import { existsSync } from "node:fs";
import { basename, dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

import { checkGame, duplicateIdProblems, gameFolders, printable } from "./check.ts";

const args = process.argv.slice(2);
const withRules = args.includes("--with-rules");
const unknown = args.filter((a) => a.startsWith("--") && a !== "--with-rules");
if (unknown.length > 0) {
  console.error(printable(`opção desconhecida: ${unknown.join(" ")}. Uso: validate.ts [--with-rules] [games/<id> ...]`));
  process.exit(1);
}
const named = args.filter((a) => !a.startsWith("--")).map((a) => resolve(a));
const folders = named.length > 0 ? named : gameFolders(resolve(dirname(fileURLToPath(import.meta.url)), "../.."));
if (folders.length === 0) {
  console.error("Nenhum jogo encontrado em games/.");
  process.exit(1);
}

const results = folders.map((folder) => ({ folder, ...checkGame(folder) }));
// Unique id check applies across folders of the same games/ directory (both schemas).
const byParent = new Map<string, { folder: string; name: string; ini: (typeof results)[number]["ini"] }[]>();
for (const r of results) {
  const parent = dirname(r.folder);
  const group = byParent.get(parent) ?? [];
  group.push({ folder: r.folder, name: basename(r.folder), ini: r.ini });
  byParent.set(parent, group);
}
const duplicates = new Map<string, string[]>();
for (const group of byParent.values()) {
  const found = duplicateIdProblems(group.map(({ name, ini }) => ({ name, ini })));
  for (const { folder, name } of group) {
    const list = found.get(name);
    if (list) duplicates.set(folder, list);
  }
}

let failed = 0;
for (const { folder, problems, ini } of results) {
  const name = basename(folder);
  problems.push(...(duplicates.get(folder) ?? []));
  const game = ini?.sections.get("game")?.keys;
  const gameId = game?.get("id")?.value ?? name;
  const hasRules = existsSync(join(folder, "rules/src/index.ts"));
  // Rules run only on a game that already passed the static checks and has rules (schema 2 example may omit them).
  if (withRules && ini && problems.length === 0 && (game?.get("schema")?.value !== "2" || hasRules)) {
    const { checkAgainstRules } = await import("./rules.ts");
    problems.push(...checkAgainstRules(folder, gameId, ini));
  }
  for (const problem of problems) console.error(problem);
  if (problems.length > 0) failed++;
  else console.log(printable(`ok ${name}`));
}
process.exit(failed > 0 ? 1 : 0);
