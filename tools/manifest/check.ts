// The static check of one game folder. It reads files and never runs any of them.
import { execFileSync } from "node:child_process";
import { existsSync, lstatSync, readdirSync, readFileSync, type Stats } from "node:fs";
import { basename, dirname, join, relative, resolve } from "node:path";
import { gzipSync } from "node:zlib";

import { MAX_BYTES, parseIni, type Ini } from "./ini.ts";
import { checkSchema, FOLDER_SCHEMA_2, GAME_ID, PLATFORMS, playerBounds, SHOT } from "./schema.ts";

/** What a rules package may depend on. A new entry is the owner's call (supply chain). */
const DEPENDENCIES = new Map([
  ["chess.js", "1.4.0"],
  ["@empirehub/rules-truco", "workspace:*"], // capote deals with truco's deck
]);
const DEV_DEPENDENCIES = new Map([["@empirehub/shared-types", "workspace:*"]]);
/** The one tsconfig there is: another could make `tsc` write anywhere. */
const TSCONFIG = `{
  "compilerOptions": {
    "target": "es2023",
    "lib": ["es2023"],
    "module": "nodenext",
    "moduleResolution": "nodenext",
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "noImplicitOverride": true,
    "noFallthroughCasesInSwitch": true,
    "erasableSyntaxOnly": true,
    "verbatimModuleSyntax": true,
    "allowImportingTsExtensions": true,
    "isolatedModules": true,
    "forceConsistentCasingInFileNames": true,
    "skipLibCheck": true,
    "types": [],
    "noEmit": true
  },
  "include": ["src"]
}
`;
/** Everything a game folder may hold, by path. No name starts with a dot. */
const ALLOWED = [
  /^(game\.ini|cover\.webp|README\.md)$/,
  /^shots(\/[a-z0-9-]{1,32}\.webp)?$/,
  /^rules(\/(package\.json|tsconfig\.json|README\.md))?$/,
  /^rules\/src(\/.*)?$/,
  /^(web|godot|dev)(\/.*)?$/,
];

export interface Report {
  /** Ready to print: `<file>:<line>: [<section>.<key>] <problem>. <fix>.` */
  problems: string[];
  ini: Ini | null;
}

/** Nothing from the files reaches a terminal or a CI log as a control character. */
export const printable = (line: string) =>
  line
    .replace(/[\u0000-\u001f\u007f-\u009f\u2028\u2029\p{Cf}\p{Default_Ignorable_Code_Point}]/gu, (c) => `\\u${c.codePointAt(0)!.toString(16).padStart(4, "0")}`)
    .replaceAll("##[", "## ["); // an old command form of the Actions runner

const statOf = (path: string): Stats | null => {
  try {
    return lstatSync(path);
  } catch {
    return null;
  }
};

/** Width and height of a WebP, read from its first chunk; null when it is not one. */
export function webpSize(bytes: Buffer): [number, number] | null {
  if (bytes.length < 30 || bytes.toString("latin1", 0, 4) !== "RIFF" || bytes.toString("latin1", 8, 12) !== "WEBP") return null;
  if (bytes.readUInt32LE(4) + 8 !== bytes.length) return null; // nothing hidden after the image
  switch (bytes.toString("latin1", 12, 16)) {
    case "VP8X":
      return [bytes.readUIntLE(24, 3) + 1, bytes.readUIntLE(27, 3) + 1];
    case "VP8L": {
      const bits = bytes.readUInt32LE(21);
      return bytes[20] === 0x2f ? [(bits & 0x3fff) + 1, ((bits >>> 14) & 0x3fff) + 1] : null;
    }
    case "VP8 ":
      return bytes.readUIntBE(23, 3) === 0x9d012a ? [bytes.readUInt16LE(26) & 0x3fff, bytes.readUInt16LE(28) & 0x3fff] : null;
    default:
      return null;
  }
}

/** Folders tools make on a person's machine: skipped, and git is asked about them apart. */
const LOCAL = ["node_modules", ".godot", "build"];

/** Every file under `folder`, without following links. */
function walk(folder: string, found: { path: string; stats: Stats }[] = []) {
  for (const name of readdirSync(folder)) {
    if (LOCAL.includes(name)) continue;
    const path = join(folder, name);
    const stats = lstatSync(path);
    found.push({ path, stats });
    if (stats.isDirectory() && found.length < 2_000) walk(path, found);
  }
  return found;
}

/** True unless git says, without failing, that it tracks nothing under a node_modules of the game. */
function trackedModules(folder: string): boolean {
  let at = folder;
  while (!existsSync(join(at, ".git"))) {
    if (dirname(at) === at) return false; // no repository at all
    at = dirname(at);
  }
  try {
    const args = ["ls-files", "-z", "--", ...LOCAL.flatMap((name) => [`:(glob)**/${name}`, `:(glob)**/${name}/**`])];
    return execFileSync("git", args, { cwd: folder, stdio: ["ignore", "pipe", "ignore"] }).length > 0;
  } catch {
    return true; // git failed, or listed more than fits: a refusal, not a pass
  }
}

/** `folder` is `<repository>/games/<id>`. */
export function checkGame(folder: string): Report {
  const root = resolve(folder);
  const id = basename(root);
  const problems: string[] = [];
  const fail = (file: string, message: string, line = 1, where = "arquivo") =>
    void problems.push(printable(`${join("games", id, file)}:${line}: [${where}] ${message}`));
  const done = (ini: Ini | null = null): Report => ({ problems, ini });

  if (!statOf(root)?.isDirectory()) {
    fail(".", "Não é uma pasta de jogo (atalhos não valem).");
    return done();
  }
  const entries = walk(root);
  if (entries.length >= 2_000) fail(".", "Arquivos demais na pasta do jogo.");
  for (const { path, stats } of entries) {
    if (!stats.isFile() && !stats.isDirectory()) fail(relative(root, path), "Atalho (symlink) ou arquivo especial não é permitido. Coloque o arquivo de verdade.");
  }
  if (trackedModules(root)) fail(".", "node_modules, .godot ou build está no git, ou o git não respondeu. Apague do repositório (git rm -r --cached).");
  for (const { path, stats } of entries) {
    const file = relative(root, path);
    const agent = /^(CLAUDE|AGENTS|GEMINI)\.md$/i.test(basename(file)); // an agent would take them as orders
    const source = file.startsWith("rules/src/") && stats.isFile() && !file.endsWith(".ts");
    if (agent || source || file.split("/").some((part) => part.startsWith(".")) || !ALLOWED.some((pattern) => pattern.test(file))) {
      fail(file, "Arquivo fora da lista do que um jogo pode ter (veja o README). Apague.");
    }
  }

  const refuse = (file: string, message: string) => {
    fail(file, message);
    return null;
  };
  /** The bytes of a regular file of the game, at most `max`; null after saying why. */
  const read = (file: string, max: number): Buffer | null => {
    const path = join(root, file);
    // Every step of the way, so that no folder on the path is a link.
    const parts = file.split("/");
    for (let i = 1; i < parts.length; i++) {
      if (!statOf(join(root, ...parts.slice(0, i)))?.isDirectory()) return refuse(file, "Arquivo não encontrado. Crie o arquivo.");
    }
    const stats = statOf(path);
    if (!stats?.isFile()) return refuse(file, "Arquivo não encontrado. Crie o arquivo.");
    if (stats.size > max) return refuse(file, `O arquivo passa de ${max} bytes. Diminua.`);
    return readFileSync(path);
  };

  const image = (file: string, bytes: number, width: number, height: number) => {
    const data = read(file, bytes);
    if (!data) return;
    const size = webpSize(data);
    if (!size) fail(file, "Não é uma imagem WebP válida. Exporte como .webp (renomear não basta).");
    else if (size[0] > width || size[1] > height) fail(file, `A imagem tem ${size[0]}×${size[1]}; o máximo é ${width}×${height}.`);
  };

  let ini: Ini | null = null;
  const bytes = read("game.ini", MAX_BYTES);
  if (bytes) {
    ini = parseIni(bytes);
    for (const p of [...ini.problems, ...checkSchema(ini)].sort((a, b) => a.line - b.line)) fail("game.ini", p.text, p.line, p.where);
  }
  const game = ini?.sections.get("game")?.keys;
  const declared = game?.get("id");
  const isV2 = game?.get("schema")?.value === "2";
  const isExample = isV2 && game?.get("status")?.value === "example";
  const gameId = isV2 && declared && GAME_ID.test(declared.value) ? declared.value : id;

  if (isV2) {
    const match = FOLDER_SCHEMA_2.exec(id);
    if (!match) fail(".", "Use game-<platform>-<name>-<min>-<max>, com <name> em letras minúsculas, números e _.");
    else if (isExample) {
      const platform = game?.get("platform")?.value;
      if (platform && PLATFORMS.includes(platform) && match[1] !== platform) {
        fail(".", "A plataforma na pasta não bate com game.platform.");
      }
      const bounds = ini ? playerBounds(ini) : null;
      if (bounds && (Number(match[3]) !== bounds[0] || Number(match[4]) !== bounds[1])) {
        fail(".", `Os números na pasta precisam ser ${bounds[0]}-${bounds[1]} (menor mínimo e maior máximo dos modos).`);
      }
    }
  } else {
    if (!GAME_ID.test(id)) fail(".", "O nome da pasta é o id do jogo: 2 a 32 letras minúsculas, números e -.");
    else if (declared && declared.value !== id) fail("game.ini", `O id precisa ser igual ao nome da pasta (${id}).`, declared.line, "game.id");
  }

  const hasCover = statOf(join(root, "cover.webp")) !== null;
  if (!isExample || hasCover || game?.get("cover")?.value === "cover.webp") {
    image("cover.webp", 100 * 1024, 1280, 720);
  }
  for (const key of ["shot_turn", "shot_watch"]) {
    const file = ini?.sections.get("media")?.keys.get(key)?.value;
    if (file && SHOT.test(file)) image(file, 150 * 1024, 1920, 1080);
  }

  if (!isExample || statOf(join(root, "rules")) !== null) {
    checkRules(gameId, read, fail);
  }

  // The Hub writes the only page of a game: a page of the author's would run without its guard.
  for (const { path } of entries) {
    const file = relative(root, path);
    if (file.startsWith("web/") && /\.(x?html?|xht|shtml)$/i.test(file)) fail(file, "Página não é permitida: o Hub gera a do jogo. Mande só scripts, estilos e mídia.");
  }

  const entry = game?.get("entry");
  if (game?.get("runtime")?.value === "web") {
    const files = entries.filter((e) => e.stats.isFile() && relative(root, e.path).startsWith("web/"));
    if (entry && /^[a-z0-9_-]+\.js$/.test(entry.value) && !files.some((e) => relative(root, e.path) === `web/${entry.value}`)) {
      fail(`web/${entry.value}`, "Arquivo não encontrado. É o script que começa o jogo.");
    }
    const raw = files.reduce((sum, e) => sum + e.stats.size, 0);
    if (files.length > 50 || raw > 2 * 1024 * 1024) fail("web", "A pasta web/ passa de 50 arquivos ou de 2 MiB.");
    else if (files.reduce((sum, e) => sum + gzipSync(readFileSync(e.path)).length, 0) > 1024 * 1024) fail("web", "A pasta web/ passa de 1 MiB compactada.");
  } else if (entry && /^[a-z0-9_-]+\.tscn$/.test(entry.value)) {
    // Ours live in the one project of the repository; a community game brings its own.
    const scenes = [join(root, "godot", entry.value), join(dirname(dirname(root)), "godot", gameId, entry.value)];
    if (!scenes.some((path) => statOf(path)?.isFile())) fail("game.ini", "A cena não existe, nem em godot/ do jogo nem em godot/<id>/.", entry.line, "game.entry");
  }
  return done(ini);
}

/** The package of the rules is a fixed shape: no script, no surprise dependency, no borrowed name. */
function checkRules(id: string, read: (file: string, max: number) => Buffer | null, fail: (file: string, message: string, line?: number, where?: string) => void) {
  const config = read("rules/tsconfig.json", MAX_BYTES);
  if (config && config.toString("utf8").replaceAll("\r\n", "\n") !== TSCONFIG) {
    fail("rules/tsconfig.json", "Copie o modelo do README, sem mudar nada.");
  }
  read("rules/src/index.ts", 1024 * 1024);
  const bytes = read("rules/package.json", MAX_BYTES);
  if (!bytes) return;
  const bad = (where: string, message: string) => fail("rules/package.json", message, 1, where);
  let parsed: unknown;
  try {
    parsed = JSON.parse(bytes.toString("utf8"));
  } catch {
    return bad("json", "Não é JSON válido. Copie o modelo do README.");
  }
  if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) return bad("json", "Copie o modelo do README.");
  const pkg = new Map(Object.entries(parsed));
  const exactly = (key: string, value: unknown) => {
    if (pkg.get(key) !== value) bad(key, `Precisa ser ${JSON.stringify(value)}.`);
  };
  exactly("name", `@empirehub/rules-${id}`);
  exactly("private", true);
  exactly("type", "module");
  exactly("exports", "./src/index.ts");
  if (!/^\d+\.\d+\.\d+$/.test(String(pkg.get("version")))) bad("version", "Use três números, como 0.1.0.");
  const entriesOf = (key: string) => {
    const value = pkg.get(key);
    if (value === undefined) return [];
    if (typeof value !== "object" || value === null || Array.isArray(value)) {
      bad(key, "Precisa ser um objeto.");
      return [];
    }
    return Object.entries(value);
  };
  for (const [name, command] of entriesOf("scripts")) {
    if (name !== "typecheck" || command !== "tsc -p tsconfig.json") bad(`scripts.${name}`, 'Só vale "typecheck": "tsc -p tsconfig.json".');
  }
  for (const [key, allowed] of [["dependencies", DEPENDENCIES], ["devDependencies", DEV_DEPENDENCIES]] as const) {
    for (const [name, version] of entriesOf(key)) {
      if (name === `@empirehub/rules-${id}` || allowed.get(name) !== version) {
        bad(`${key}.${name}`, `Dependência fora da lista. Valem: ${[...allowed].map(([n, v]) => `${n}@${v}`).join(", ")}.`);
      }
    }
  }
  const known = ["name", "version", "private", "type", "exports", "scripts", "dependencies", "devDependencies"];
  for (const key of pkg.keys()) if (!known.includes(key)) bad(key, "Campo fora do modelo. Apague.");
}

/** Flags valid game ids that appear in more than one folder across both schemas. */
export function duplicateIdProblems(folders: { name: string; ini: Ini | null }[]): Map<string, string[]> {
  const seen = new Map<string, string>();
  const problems = new Map<string, string[]>();
  for (const { name, ini } of folders) {
    const id = ini?.sections.get("game")?.keys.get("id");
    if (!id || !GAME_ID.test(id.value)) continue;
    const first = seen.get(id.value);
    if (first) {
      const where = GAME_ID.test(first) || FOLDER_SCHEMA_2.test(first) ? ` (${first})` : "";
      const list = problems.get(name) ?? [];
      list.push(printable(`${join("games", name, "game.ini")}:${id.line}: [game.id] O id "${id.value}" já está em outra pasta${where}.`));
      problems.set(name, list);
    } else {
      seen.set(id.value, name);
    }
  }
  return problems;
}

/** A folder of `games/` by its path, or every one of the repository. */
export function gameFolders(repository: string): string[] {
  const games = join(repository, "games");
  if (!statOf(games)?.isDirectory()) return [];
  return readdirSync(games)
    .sort()
    .map((name) => join(games, name))
    .filter((path) => !statOf(path)?.isFile());
}

