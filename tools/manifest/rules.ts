// --with-rules: the modes of game.ini against the modes the rules declare. THIS RUNS THE GAME'S CODE.
import { join } from "node:path";
import { pathToFileURL } from "node:url";

import type { Ini } from "./ini.ts";
import { printable } from "./check.ts";

/** A mode as one line, from either side, to compare. */
const line = (id: string, min: unknown, max: unknown, teams: unknown, clock: unknown[]) => [id, min, max, teams, ...clock].join(" ");

export async function checkAgainstRules(folder: string, id: string, ini: Ini): Promise<string[]> {
  const fail = (message: string) => [printable(`games/${id}/rules/src/index.ts:1: [rules.modes] ${message}`)];
  let rules: any;
  try {
    ({ rules } = await import(pathToFileURL(join(folder, "rules/src/index.ts")).href));
    const declared = rules.modes.map((m: any) =>
      line(m.id, m.minSeats, m.maxSeats, m.teams, [m.clock.kind, m.clock.turnMs ?? "", m.clock.bankMs ?? "", m.clock.incrementMs ?? ""]),
    );
    const written = [...ini.sections]
      .filter(([name]) => name.startsWith("mode."))
      .map(([name, { keys }]) => {
        const get = (key: string) => keys.get(key)?.value ?? "";
        return line(name.slice(5), get("min_players"), get("max_players"), get("teams"), [get("clock"), get("turn_ms"), get("bank_ms"), get("increment_ms")]);
      });
    if (rules.id !== id) return fail(`rules.id é "${rules.id}" e a pasta é "${id}".`);
    if (declared.join("\n") === written.join("\n")) return [];
    return fail(
      `Os modos não batem, na ordem (id, mínimo, máximo, times, relógio). game.ini: ${written.join(" | ")}. Regras: ${declared.join(" | ")}. Corrija um dos dois.`,
    );
  } catch (error) {
    return fail(`Não consegui carregar as regras: ${(error as Error).message.split("\n")[0]}. Instale as dependências e confira se index.ts exporta rules.`);
  }
}
