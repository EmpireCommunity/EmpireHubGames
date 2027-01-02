// Hostile files against the parser, the schema and the folder check. `node --test`, in this folder.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, test } from "node:test";
import { fileURLToPath } from "node:url";

import { checkGame, duplicateIdProblems, printable, webpSize } from "./check.ts";
import { parseIni } from "./ini.ts";
import { checkAgainstRules } from "./rules.ts";

const made: string[] = [];
after(() => made.forEach((folder) => rmSync(folder, { recursive: true, force: true })));

/** A lossy WebP header of the size asked for, padded to `bytes`. */
function webp(width = 640, height = 360, bytes = 64) {
  const data = Buffer.alloc(bytes);
  data.write("RIFF", 0);
  data.writeUInt32LE(bytes - 8, 4);
  data.write("WEBPVP8 ", 8);
  data.writeUIntBE(0x9d012a, 23, 3);
  data.writeUInt16LE(width, 26);
  data.writeUInt16LE(height, 28);
  return data;
}

const INI = `# um jogo
[game]
schema = 1
id = velha
name = Jogo da Velha
version = 1.0.0
active = true
runtime = web
entry = index.js
categories = estrategia, tabuleiro
description = Alinhe três marcas antes do adversário.
cover = cover.webp
author = "Comunidade \\"da\\" velha"
licence = MIT

[how_to_play]
step_1 = Dois jogadores marcam X e O no tabuleiro.

[mode.classico]
name = Clássico
help = Partida rápida 1 contra 1 no tabuleiro 3x3.
min_players = 2
max_players = 2
teams = false
clock = turn
turn_ms = 30000
`;
const PACKAGE = {
  name: "@empirehub/rules-velha",
  version: "0.1.0",
  private: true,
  type: "module",
  exports: "./src/index.ts",
  scripts: { typecheck: "tsc -p tsconfig.json" },
  devDependencies: { "@empirehub/shared-types": "workspace:*" },
};
const RULES = `export const rules = { id: "velha", modes: [{ id: "classico", minSeats: 2, maxSeats: 2, teams: false, clock: { kind: "turn", turnMs: 30000 } }] };\n`;

/** A good game, with `files` written over it (null removes). */
function game(files: Record<string, string | Buffer | null> = {}) {
  const repository = mkdtempSync(join(tmpdir(), "manifest-"));
  made.push(repository);
  const folder = join(repository, "games", "velha");
  const all = {
    "game.ini": INI,
    "cover.webp": webp(),
    "web/index.js": "export {};",
    "rules/package.json": JSON.stringify(PACKAGE),
    "rules/src/index.ts": RULES,
    "rules/tsconfig.json": readFileSync(new URL("../../games/truco/rules/tsconfig.json", import.meta.url), "utf8"),
    ...files,
  };
  for (const [file, content] of Object.entries(all)) {
    if (content === null) continue;
    mkdirSync(join(folder, file, ".."), { recursive: true });
    writeFileSync(join(folder, file), content);
  }
  return folder;
}
const problems = (files?: Parameters<typeof game>[0]) => checkGame(game(files)).problems.join("\n");
const ini = (from: string, to: string) => problems({ "game.ini": INI.replace(from, to) });

test("a good game passes, with CRLF too", () => {
  assert.equal(problems(), "");
  assert.equal(problems({ "game.ini": INI.replaceAll("\n", "\r\n") }), "");
});

test("the message says the file, the line, the key and what to do", () => {
  assert.equal(ini("version = 1.0.0", "version = um"), "games/velha/game.ini:6: [game.version] Valor inválido. Use três números, como 1.0.0.");
});

test("bytes a second parser could read differently are refused", () => {
  const texts = (bytes: string | Buffer) => parseIni(Buffer.from(bytes)).problems.map((p) => p.text).join(" ");
  assert.match(texts("\ufeff[game]\n"), /BOM/);
  assert.match(texts(Buffer.from([0x5b, 0xff, 0x5d])), /UTF-8/);
  for (const bad of ["a = x\u202ey", "a = x\u0000", "a = x\u2028b = 1", "a = x\ry", "a = \u007f"]) assert.match(texts(`[game]\n${bad}\n`), /proibido/);
  assert.match(texts(`[game]\n${"#".repeat(20_000)}\n`), /bytes/);
  assert.match(texts("#\n".repeat(501)), /linhas/);
  assert.match(texts("[game] # oi\n"), /seção inválido/);
  assert.match(texts("[game]\nname = a\nname = b\n"), /duas vezes/);
  assert.match(texts("[game]\n[game]\n"), /duas vezes/);
  assert.match(texts('[game]\nname = "a\\t"\n'), /Aspas/);
  assert.match(texts('[game]\nname = "a" b\n'), /Aspas/);
  assert.match(texts("[game]\nname = <img src=x>\n"), /HTML/);
  assert.equal(parseIni(Buffer.from("[a]\nk = 1 # not a comment\n")).sections.get("a")!.keys.get("k")!.value, "1 # not a comment");
});

test("__proto__ is only a name, never a prototype", () => {
  assert.match(ini("schema = 1", "schema = 1\n__proto__ = 1\nconstructor = 1"), /game\.__proto__\] Chave desconhecida[\s\S]*game\.constructor/);
  assert.match(problems({ "game.ini": `${INI}[__proto__]\npolluted = 1\n` }), /Seção desconhecida/);
  assert.equal(({} as { polluted?: unknown }).polluted, undefined);
});

test("what the schema refuses", () => {
  const cases: [string, string, RegExp][] = [
    ["id = velha", "id = outro", /igual ao nome da pasta/],
    ["id = velha", "id = shared", /reservado/],
    ["id = velha", "id = ../x", /game\.id/],
    ["licence = MIT", "licence = GPL-3.0", /game\.licence/],
    ["estrategia, tabuleiro", "estrategia, estrategia", /categories/],
    ["author = ", 'author = "a\\nb" #', /game\.author/],
    ["entry = index.js", "entry = ../main.tscn", /game\.entry/],
    ["entry = index.js", "entry = index.html", /game\.entry/],
    ["entry = index.js", "entry = main.js", /game\.entry[\s\S]*use index\.js/],
    ["step_1 =", "step_2 =", /step_1/],
    ["min_players = 2", "min_players = 3", /não pode passar/],
    ["teams = false", "teams = true\nmin_x = 1", /min_x/],
    ["clock = turn", "clock = none", /não usa esta chave/],
    ["turn_ms = 30000", "turn_ms = 1", /turn_ms/],
    ["[mode.classico]", "[mode.A B]", /seção inválido/],
    ["[how_to_play]", "[media]\nshot_turn = shots/../../x.webp\nshot_turn_alt = a\n[how_to_play]", /media\.shot_turn/],
  ];
  for (const [from, to, expected] of cases) assert.match(ini(from, to), expected, to);
});

test("files: links, false images, sizes", () => {
  assert.match(problems({ "cover.webp": "<svg onload=alert(1)>".padEnd(64) }), /não é uma imagem WebP/i);
  assert.match(problems({ "cover.webp": webp(4000, 360) }), /4000×360/);
  assert.match(problems({ "cover.webp": webp(640, 360, 200_000) }), /bytes/);
  assert.match(problems({ "cover.webp": Buffer.concat([webp(), Buffer.from("<script>")]) }), /WebP/);
  assert.equal(webpSize(Buffer.from("RIFF")), null);
  for (const link of ["cover.webp", "rules/src"]) {
    const folder = game({ [link === "cover.webp" ? link : "rules/src/index.ts"]: null });
    rmSync(join(folder, link), { recursive: true, force: true });
    symlinkSync(link === "cover.webp" ? "/etc/passwd" : "/etc", join(folder, link));
    assert.match(checkGame(folder).problems.join("\n"), /symlink/);
  }
});

test("the rules package is the template and nothing more", () => {
  const changed = (change: object) => problems({ "rules/package.json": JSON.stringify({ ...PACKAGE, ...change }) });
  assert.match(changed({ scripts: { postinstall: "node steal.js" } }), /scripts\.postinstall/);
  assert.match(changed({ name: "@empirehub/shared-types" }), /\[name\]/);
  assert.match(changed({ dependencies: { "left-pad": "1.0.0" } }), /dependencies\.left-pad/);
  assert.match(changed({ devDependencies: { "@empirehub/shared-types": "npm:evil@1" } }), /devDependencies/);
  assert.match(changed({ exports: "./evil.js" }), /\[exports\]/);
  assert.match(changed({ bin: { node: "x" } }), /\[bin\]/);
  assert.match(problems({ "rules/package.json": '{"__proto__":{"a":1}}' }), /\[__proto__\]/);
});

test("a web game sends no page of its own", () => {
  for (const file of ["web/index.html", "web/sub/a.HTM", "web/b.xhtml"]) assert.match(problems({ [file]: "<script>" }), /Página não é permitida/, file);
});

test("a tsconfig of its own, or any file outside the list, is refused", () => {
  const writes = '{ "compilerOptions": { "noEmit": false, "outDir": "../../.." }, "include": ["src"] }';
  assert.match(problems({ "rules/tsconfig.json": writes }), /rules\/tsconfig\.json:1:/);
  assert.match(problems({ "rules/tsconfig.json": null }), /rules\/tsconfig\.json/);
  for (const file of [
    ".gitattributes", ".claude/settings.json", "rules/binding.gyp", "rules/.npmrc", "rules/pnpm-workspace.yaml",
    "rules/.pnpmfile.mjs", "web/CLAUDE.md", "godot/AGENTS.md", "dev/sub/gemini.md", "rules/tsconfig.build.json", "rules/src/run.js", "rules/src/.hidden.ts", "i18n/en.ini", "web/.env",
  ]) {
    assert.match(problems({ [file]: "x" }), /fora da lista/, file);
  }
});

test("a tracked node_modules, or a git that does not answer, is a refusal", () => {
  const git = (folder: string, ...args: string[]) => spawnSync("git", ["-C", folder, ...args], { encoding: "utf8" });
  const folder = game({ "rules/node_modules/chess.js/index.js": "x" });
  git(join(folder, "..", ".."), "init", "-q");
  assert.equal(checkGame(folder).problems.join("\n"), "");
  git(folder, "add", "-f", "rules/node_modules");
  assert.match(checkGame(folder).problems.join("\n"), /node_modules/);
  mkdirSync(join(folder, "build/web"), { recursive: true });
  writeFileSync(join(folder, "build/web/index.pck"), "x");
  git(folder, "rm", "-rq", "--cached", "rules/node_modules");
  assert.equal(checkGame(folder).problems.join("\n"), "");
  git(folder, "add", "-f", "build");
  assert.match(checkGame(folder).problems.join("\n"), /node_modules/);
  const broken = game();
  mkdirSync(join(broken, "..", "..", ".git"));
  assert.match(checkGame(broken).problems.join("\n"), /git não respondeu/);
});

test("nothing invisible in a text, and no reserved mode id", () => {
  for (const name of ["\u200b\u200f", "a\u{e0041}", "\u3164", "a\u200d"]) assert.match(ini("name = Jogo da Velha", `name = ${name}`), /invisível/);
  assert.match(ini("name = Jogo da Velha", "name = \u00a0\u00a0"), /vazio/);
  assert.match(ini("[mode.classico]", "[mode.constructor]"), /reservado/);
  assert.equal(printable("a##[error]b\u200b"), "a## [error]b\\u200b");
});

test("one game cannot answer for another", () => {
  const dir = fileURLToPath(new URL(".", import.meta.url));
  const quits = game({ "rules/src/index.ts": 'console.log("ok velha");\nprocess.exit(0);\n' });
  const loops = game({ "rules/src/index.ts": "for (;;) {}\n" });
  const out = spawnSync(process.execPath, [join(dir, "validate.ts"), "--with-rules", quits, game()], { encoding: "utf8" });
  assert.equal(out.status, 1);
  assert.match(out.stderr, /sem responder/);
  assert.match(out.stdout, /ok velha/); // the second game, checked after the first gave up
  const { ini: read } = checkGame(loops);
  assert.match(checkAgainstRules(loops, "velha", read!, 1_000).join("\n"), /sem responder/);
  const deaf = game({ "rules/src/index.ts": 'process.on("SIGTERM", () => {});\nfor (;;) {}\n' });
  assert.match(checkAgainstRules(deaf, "velha", read!, 1_000).join("\n"), /sem responder/);
  const nothing = game({ "rules/src/index.ts": 'import { writeSync } from "node:fs";\nwriteSync(3, "null");\nprocess.exit(0);\n' });
  assert.match(checkAgainstRules(nothing, "velha", read!).join("\n"), /sem responder/);
});

test("the command: exit code, no game code without --with-rules, the modes with it", () => {
  const run = (...args: string[]) =>
    spawnSync(process.execPath, [fileURLToPath(new URL("validate.ts", import.meta.url)), ...args], { encoding: "utf8" });
  const trap = game();
  const mark = join(trap, "..", "ran");
  writeFileSync(join(trap, "rules/src/index.ts"), `import { writeFileSync } from "node:fs";\nwriteFileSync(${JSON.stringify(mark)}, "");\n${RULES}`);
  assert.equal(run(trap).status, 0);
  assert.equal(existsSync(mark), false);
  assert.equal(run("--with-rules", trap).status, 0);
  assert.equal(existsSync(mark), true);
  const wrong = run("--with-rules", game({ "game.ini": INI.replace("turn_ms = 30000", "turn_ms = 31000") }));
  assert.equal(wrong.status, 1);
  assert.match(wrong.stderr, /Os modos não batem/);
  assert.equal(run(game({ "game.ini": null })).status, 1);
  assert.equal(run("--yes").status, 1);
});

const INI_V2 = `[game]
schema = 2
id = pong
name_en = Paddle Ball
name_pt_br = Pingue-Pongue
description_en = Hit the ball back and make the other player miss.
description_pt_br = Rebata a bola e faça o adversário errar.
version =
active = true
status = example
runtime =
entry =
platform = arcade
genre = action
recommended_players =
cover =
author = Empire Community
licence =
creator_discord_id = 100000000000000001
access_discord_ids =

[mode.main]
min_players = 2
max_players = 2
`;

function gameV2(folderName = "game-arcade-pong-2-2", content = INI_V2, extra: Record<string, string | Buffer> = {}) {
  const repository = mkdtempSync(join(tmpdir(), "manifest-v2-"));
  made.push(repository);
  const folder = join(repository, "games", folderName);
  mkdirSync(folder, { recursive: true });
  writeFileSync(join(folder, "game.ini"), content);
  for (const [file, data] of Object.entries(extra)) {
    mkdirSync(join(folder, file, ".."), { recursive: true });
    writeFileSync(join(folder, file), data);
  }
  return folder;
}

test("schema 2 example passes with only game.ini, and with optional velha-like files", () => {
  assert.equal(checkGame(gameV2()).problems.join("\n"), "");
  const withExtras = `${INI_V2.replace("recommended_players =", "recommended_players = 2").replace("cover =", "cover = cover.webp").replace("runtime =", "runtime = web").replace("entry =", "entry = index.js")}\n[how_to_play]\nstep_1 = Rebata a bola.\n`;
  assert.equal(
    checkGame(
      gameV2("game-arcade-pong-2-2", withExtras, {
        "cover.webp": webp(),
        "web/index.js": "export {};",
        "rules/package.json": JSON.stringify({ ...PACKAGE, name: "@empirehub/rules-pong" }),
        "rules/src/index.ts": RULES.replace("velha", "pong"),
        "rules/tsconfig.json": readFileSync(new URL("../../games/truco/rules/tsconfig.json", import.meta.url), "utf8"),
      }),
    ).problems.join("\n"),
    "",
  );
  assert.equal(checkGame(gameV2("game-arcade-pong-2-2", INI_V2.replace("access_discord_ids =", "access_discord_ids = 100000000000000001, 100000000000000002"))).problems.join("\n"), "");
});

test("what schema 2 refuses", () => {
  const cases: [string, string, string, RegExp][] = [
    ["status other than example", "game-arcade-pong-2-2", INI_V2.replace("status = example", "status = beta"), /ainda não aceito/],
    ["adult true outside example", "game-arcade-pong-2-2", INI_V2.replace("status = example", "status = beta\nadult = true"), /game\.adult/],
    ["folder format", "pong", INI_V2, /game-<platform>-<name>-<min>-<max>/],
    ["folder platform mismatch", "game-board-pong-2-2", INI_V2, /plataforma/],
    ["folder player bounds mismatch", "game-arcade-pong-2-4", INI_V2, /2-2/],
    ["id format", "game-arcade-pong-2-2", INI_V2.replace("id = pong", "id = Pong"), /game\.id/],
    ["name_en too long", "game-arcade-pong-2-2", INI_V2.replace("name_en = Paddle Ball", `name_en = ${"a".repeat(41)}`), /game\.name_en/],
    ["name_pt_br empty", "game-arcade-pong-2-2", INI_V2.replace("name_pt_br = Pingue-Pongue", "name_pt_br ="), /game\.name_pt_br/],
    ["description_en too short", "game-arcade-pong-2-2", INI_V2.replace("description_en = Hit the ball back and make the other player miss.", "description_en = Short."), /game\.description_en/],
    ["description_pt_br too long", "game-arcade-pong-2-2", INI_V2.replace("description_pt_br = Rebata a bola e faça o adversário errar.", `description_pt_br = ${"a".repeat(161)}`), /game\.description_pt_br/],
    ["platform unknown", "game-arcade-pong-2-2", INI_V2.replace("platform = arcade", "platform = vr"), /game\.platform/],
    ["genre repeated", "game-arcade-pong-2-2", INI_V2.replace("genre = action", "genre = action, action"), /game\.genre/],
    ["genre too many", "game-arcade-pong-2-2", INI_V2.replace("genre = action", "genre = action, bar, luck, word"), /game\.genre/],
    ["adult invalid", "game-arcade-pong-2-2", INI_V2.replace("status = example", "status = example\nadult = yes"), /game\.adult/],
    ["creator_discord_id short", "game-arcade-pong-2-2", INI_V2.replace("100000000000000001", "123456"), /game\.creator_discord_id/],
    ["access_discord_ids too many", "game-arcade-pong-2-2", INI_V2.replace("access_discord_ids =", `access_discord_ids = ${Array(51).fill("100000000000000001").join(", ")}`), /game\.access_discord_ids/],
    ["recommended_players outside modes", "game-arcade-pong-2-2", INI_V2.replace("recommended_players =", "recommended_players = 5"), /recommended_players/],
    ["players above 20", "game-arcade-pong-2-21", INI_V2.replace("max_players = 2", "max_players = 21"), /max_players/],
    ["unknown key", "game-arcade-pong-2-2", INI_V2.replace("status = example", "status = example\nunknown_key = 1"), /Chave desconhecida/],
  ];
  for (const [label, folderName, content, expected] of cases) {
    assert.match(checkGame(gameV2(folderName, content)).problems.join("\n"), expected, label);
  }
  const raw = "BAD\u001bRAWVAL";
  const out = checkGame(gameV2("game-arcade-pong-2-2", INI_V2.replace("status = example", `status = ${raw}`))).problems.join("\n");
  assert.doesNotMatch(out, /BAD|RAWVAL/);
});

test("duplicate id across schemas is refused", () => {
  const v1 = checkGame(game()).ini;
  const v2 = checkGame(gameV2("game-tabletop-tic_tac_toe-2-2", INI_V2.replace("id = pong", "id = velha"))).ini;
  const dups = duplicateIdProblems([
    { name: "velha", ini: v1 },
    { name: "game-tabletop-tic_tac_toe-2-2", ini: v2 },
  ]);
  assert.match((dups.get("game-tabletop-tic_tac_toe-2-2") ?? []).join("\n"), /já está em outra pasta/);
});
