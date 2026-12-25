// --with-rules: the modes of game.ini against the modes the rules declare. THIS RUNS THE GAME'S CODE, one process per
// game, with no environment: a game cannot end the check of the others.
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

import { printable } from "./check.ts";
import type { Ini } from "./ini.ts";

const CHILD = fileURLToPath(new URL("rules-child.ts", import.meta.url));

export function checkAgainstRules(folder: string, id: string, ini: Ini, timeout = 30_000): string[] {
  const fail = (message: string) => [printable(`games/${id}/rules/src/index.ts:1: [rules.modes] ${message}`)];
  const child = spawnSync(process.execPath, [CHILD, folder], { env: {}, timeout, killSignal: "SIGKILL", stdio: ["ignore", "ignore", "ignore", "pipe"] });
  let answer: { id?: unknown; modes?: unknown; error?: unknown };
  try {
    if (child.status !== 0) throw new Error();
    answer = JSON.parse(String(child.output[3]));
    if (typeof answer !== "object" || answer === null) throw new Error();
  } catch {
    return fail("As regras encerraram o processo ou passaram do tempo, sem responder.");
  }
  if (answer.error !== undefined || !Array.isArray(answer.modes)) {
    return fail(`Não consegui carregar as regras: ${answer.error}. Instale as dependências e confira se index.ts exporta rules.`);
  }
  if (answer.id !== id) return fail(`rules.id é "${answer.id}" e a pasta é "${id}".`);
  const written = [...ini.sections]
    .filter(([name]) => name.startsWith("mode."))
    .map(([name, { keys }]) => {
      const get = (key: string) => keys.get(key)?.value ?? "";
      return [name.slice(5), ...["min_players", "max_players", "teams", "clock", "turn_ms", "bank_ms", "increment_ms"].map(get)].join(" ");
    });
  if (answer.modes.join("\n") === written.join("\n")) return [];
  return fail(
    `Os modos não batem, na ordem (id, mínimo, máximo, times, relógio). game.ini: ${written.join(" | ")}. Regras: ${answer.modes.join(" | ")}. Corrija um dos dois.`,
  );
}
