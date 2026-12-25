// node tools/manifest/validate.ts [--with-rules] [games/<id> ...]
import { basename, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

import { checkGame, gameFolders, printable } from "./check.ts";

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

let failed = 0;
for (const folder of folders) {
  const { problems, ini } = checkGame(folder);
  // Rules run only on a game that already passed the static checks.
  if (withRules && ini && problems.length === 0) {
    const { checkAgainstRules } = await import("./rules.ts");
    problems.push(...(await checkAgainstRules(folder, basename(folder), ini)));
  }
  for (const problem of problems) console.error(problem);
  if (problems.length > 0) failed++;
  else console.log(printable(`ok ${basename(folder)}`));
}
process.exit(failed > 0 ? 1 : 0);
