// node tools/godot/community.ts check|build [games/<id> ...]
// The Godot project of a game that is not one of ours lives in games/<id>/godot/. It is checked, copied clean and
// packed on its own: only the pack comes out, and nothing of it is used to build our tables.
import { execFileSync } from "node:child_process";
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, dirname, extname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
export const MOST_BYTES = 1024 * 1024;
/** Ours, at this path in every project: the author's copy must be the same, and ours is the one packed. */
const BRIDGE = ["bridge/bridge.gd", "bridge/messages.gd"];
/** Everything else is refused: binary scenes and resources, compiled scripts and libraries among them. */
const TYPES = new Set([".gd", ".tscn", ".tres", ".gdshader", ".uid", ".import", ".godot", ".cfg", ".png", ".jpg", ".webp",
  ".svg", ".ogg", ".wav", ".mp3", ".ttf", ".otf", ".woff2", ".json", ".txt", ".md"]);
const FOLDERS = new Set(["addons"]);
const NAMES = new Set(["plugin.cfg", "override.cfg"]);
const WORDS = ["JavaScriptBridge", "JavaScriptObject", "WebRTC\\w*", "WebSocket\\w*", "HTTPRequest", "HTTPClient",
  "StreamPeerTCP", "PacketPeerUDP", "ENet\\w*", "Engine\\.get_singleton", "ClassDB", "Expression", "GDScript\\.new",
  "source_code", "OS\\.shell_open", "load_resource_pack", "FileAccess", "DirAccess"];
const REFUSED = new RegExp(`@tool\\b|\\b(?:${WORDS.join("|")})\\b`, "g");
const PRESET = `[preset.0]

name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter="tests/*"
export_path="game.pck"

[preset.0.options]

variant/extensions_support=false
variant/thread_support=false
`;

/** The files of a project, relative to it. The editor's cache is left behind: it is never packed from. */
function files(folder: string, inside = ""): { path: string; regular: boolean }[] {
  return readdirSync(join(folder, inside), { withFileTypes: true }).flatMap((entry) => {
    const path = inside ? `${inside}/${entry.name}` : entry.name;
    if (path === ".godot") return [];
    if (entry.isDirectory()) return FOLDERS.has(entry.name) ? [{ path, regular: false }] : files(folder, path);
    return [{ path, regular: entry.isFile() }];
  });
}

/** What is wrong with the project in `folder`, one line each; none means it may be packed. */
export function problems(folder: string, ours = join(ROOT, "godot")): string[] {
  const found: string[] = [];
  const all = files(folder);
  if (!all.some((file) => file.path === "project.godot")) found.push("project.godot: falta o projeto");
  for (const { path, regular } of all) {
    const name = basename(path);
    if (!regular) found.push(`${path}: pasta ou atalho não permitido`);
    else if (NAMES.has(name) || !TYPES.has(extname(name))) found.push(`${path}: tipo de arquivo não permitido`);
    else if (BRIDGE.includes(path)) {
      if (!readFileSync(join(folder, path)).equals(readFileSync(join(ours, path)))) found.push(`${path}: é o nosso arquivo, não altere`);
    } else if ([".gd", ".tscn", ".tres", ".godot"].includes(extname(name))) {
      const text = readFileSync(join(folder, path), "utf8");
      for (const word of new Set(text.match(REFUSED) ?? [])) found.push(`${path}: não permitido: ${word}`);
      if (name === "project.godot" && /^\[editor_plugins\]/m.test(text)) found.push(`${path}: plugins do editor não são permitidos`);
    }
  }
  return found;
}

/** A clean copy with our bridge and preset over the author's, imported and packed into `out`. */
function pack(folder: string, out: string, godot: string): number {
  const work = mkdtempSync(join(tmpdir(), "community-"));
  try {
    for (const { path } of files(folder)) {
      mkdirSync(dirname(join(work, path)), { recursive: true });
      copyFileSync(join(folder, path), join(work, path));
    }
    mkdirSync(join(work, "bridge"), { recursive: true });
    for (const path of BRIDGE) copyFileSync(join(ROOT, "godot", path), join(work, path));
    writeFileSync(join(work, "export_presets.cfg"), PRESET);
    mkdirSync(dirname(out), { recursive: true });
    rmSync(out, { force: true });
    for (const args of [["--import"], ["--export-pack", "Web", out]]) {
      const said = execFileSync(godot, ["--headless", "--path", work, ...args], { encoding: "utf8", timeout: 300_000, stdio: ["ignore", "pipe", "pipe"] });
      const failed = said.split("\n").find((line) => /^(SCRIPT )?ERROR:/.test(line));
      if (failed) throw new Error(failed);
    }
    if (!existsSync(out)) throw new Error("o pacote não foi criado");
    return statSync(out).size;
  } finally {
    rmSync(work, { recursive: true, force: true });
  }
}

function projects(): string[] {
  const games = join(ROOT, "games");
  return readdirSync(games).map((id) => join(games, id)).filter((folder) => existsSync(join(folder, "godot")));
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [command, ...named] = process.argv.slice(2);
  if (command !== "check" && command !== "build") {
    console.error("Uso: community.ts check|build [games/<id> ...]");
    process.exit(1);
  }
  let failed = 0;
  for (const folder of named.length > 0 ? named.map((path) => resolve(path)) : projects()) {
    const id = basename(folder);
    const found = /^[a-z0-9_-]+$/.test(id) ? problems(join(folder, "godot")) : ["nome de pasta inválido"];
    if (found.length === 0 && command === "build") {
      try {
        const bytes = pack(join(folder, "godot"), join(ROOT, "build/community", id, `${id}.pck`), process.env.GODOT ?? "godot");
        if (bytes > MOST_BYTES) found.push(`o pacote tem ${bytes} bytes; o limite é ${MOST_BYTES}`);
        else console.log(`${id}: ${bytes} bytes`);
      } catch (error) {
        found.push((error as Error).message.split("\n")[0]!);
      }
    }
    // a path or a word of the author's goes to the log: nothing in it may become a workflow command
    for (const line of found) console.error(`${id}: ${line}`.replace(/[\x00-\x1f\x7f]/g, "?").replace(/::/g, ": :"));
    if (found.length > 0) failed++;
    else if (command === "check") console.log(`ok ${id}`);
  }
  process.exit(failed > 0 ? 1 : 0);
}
