// pnpm run typecheck [games/<id> ...]: the rules of each game, as strictly as the Hub checks them.
import { spawnSync } from "node:child_process";
import { existsSync, readdirSync } from "node:fs";
import { createRequire } from "node:module";
import { join } from "node:path";

const root = join(import.meta.dirname, "..");
const tsc = createRequire(import.meta.url).resolve("typescript/bin/tsc");
const named = process.argv.slice(2);
// A planned game has only its game.ini; which games may go without rules is for tools/manifest to say.
const folders = named.length > 0
  ? named
  : readdirSync(join(root, "games")).map((id) => `games/${id}`).filter((folder) => existsSync(join(root, folder, "rules")));

const failed = folders.filter((folder) => {
  const config = join(root, folder, "rules/tsconfig.json");
  if (!existsSync(config)) return true;
  return spawnSync(process.execPath, [tsc, "-p", config], { cwd: root, stdio: "inherit" }).status !== 0;
});
if (failed.length > 0) {
  console.error(`\nErros de tipo em: ${failed.join(", ")}. O Hub recusa o jogo assim. Na sua máquina, na raiz do repositório:\n  pnpm install --ignore-scripts\n  pnpm run typecheck ${failed.join(" ")}`);
  process.exit(1);
}
console.log(`tipos ok: ${folders.length} jogo(s)`);
