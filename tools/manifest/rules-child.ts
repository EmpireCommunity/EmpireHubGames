// Loads one game's rules in a process of its own and says, on descriptor 3, what they declare. RUNS GAME CODE.
import { writeSync } from "node:fs";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const answer = (value: unknown) => writeSync(3, JSON.stringify(value));
try {
  const { rules } = await import(pathToFileURL(join(process.argv[2]!, "rules/src/index.ts")).href);
  answer({
    id: rules.id,
    modes: rules.modes.map((m: any) => [m.id, m.minSeats, m.maxSeats, m.teams, m.clock.kind, m.clock.turnMs ?? "", m.clock.bankMs ?? "", m.clock.incrementMs ?? ""].join(" ")),
  });
} catch (error) {
  answer({ error: String((error as Error).message).split("\n")[0] });
}
process.exit(0);
