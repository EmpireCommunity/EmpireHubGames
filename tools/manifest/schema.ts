// What each section of game.ini may say (T-222, section 1). Only fields that something reads.
import * as z from "zod";

import type { Ini, Problem, Section } from "./ini.ts";

export const CATEGORIES = ["estrategia", "tabuleiro", "bar", "precisao"];
export const PLATFORMS = ["tabletop", "board", "card", "arcade", "party"];
export const GENRES = ["strategy", "luck", "bar", "precision", "memory", "word", "puzzle", "action"];
export const LICENCES = ["MIT", "Apache-2.0", "BSD-2-Clause", "BSD-3-Clause", "ISC", "CC0-1.0"];
export const FOLDER_SCHEMA_2 = /^game-([a-z]+)-([a-z0-9_]+)-([0-9]+)-([0-9]+)$/;
const DISCORD_ID = /^[0-9]{17,20}$/;
// Folders of the Godot project and of this repository, and names that mean something to JavaScript.
const RESERVED = new Set(
  (
    "shared fonts sounds bridge tests dev art wood godot games tools rules docs build node_modules " +
    "constructor prototype proto break case catch class const continue debugger default delete do else enum export extends " +
    "false finally for function if import in instanceof new null return super switch this throw true try typeof var void " +
    "while with yield let static await async"
  ).split(" "),
);

/** Characters as people count them. */
const text = (min: number, max: number, lines = false) =>
  z
    .string()
    .refine((v) => [...v].length >= min && [...v].length <= max, `Use de ${min} a ${max} caracteres.`)
    .refine((v) => /\S/.test(v), "O texto está vazio.")
    .refine((v) => lines || !v.includes("\n"), "Este texto não aceita quebra de linha (\\n).");
const like = (pattern: RegExp, fix: string) => z.string().regex(pattern, fix);
const oneOf = (...values: string[]) => z.string().refine((v) => values.includes(v), `Use um destes: ${values.join(", ")}.`);
const bool = oneOf("true", "false");
const int = (min: number, max: number) =>
  z.string().refine((v) => /^[0-9]+$/.test(v) && Number(v) >= min && Number(v) <= max, `Use um número inteiro de ${min} a ${max}.`);

export const GAME_ID = /^[a-z][a-z0-9-]{1,31}$/;
export const SHOT = /^shots\/[a-z0-9-]{1,32}\.webp$/;

type Fields = Map<string, { type: z.ZodType; optional?: boolean }>;
const fields = (required: Record<string, z.ZodType>, optional: Record<string, z.ZodType> = {}): Fields =>
  new Map([
    ...Object.entries(required).map(([key, type]) => [key, { type }] as const),
    ...Object.entries(optional).map(([key, type]) => [key, { type, optional: true }] as const),
  ]);

const blankOr = (type: z.ZodType) => z.union([z.literal(""), type]);
const listOf = (allowed: string[], min: number, max: number) =>
  z.string().refine((v) => {
    const list = v.split(",").map((c) => c.trim());
    return list.length >= min && list.length <= max && new Set(list).size === list.length && list.every((c) => allowed.includes(c));
  }, `Use de ${min} a ${max}, separadas por vírgula, sem repetir: ${allowed.join(", ")}.`);

const gameIdField = z
  .string()
  .regex(GAME_ID, "Use 2 a 32 letras minúsculas, números e -, começando por letra.")
  .refine((v) => !RESERVED.has(v), "Este nome é reservado. Escolha outro.");
const versionField = like(/^\d+\.\d+\.\d+$/, "Use três números, como 1.0.0.");
const entryField = like(/^[a-z0-9_-]+\.(tscn|js)$/, "Use o nome do arquivo de entrada: algo.tscn (godot) ou index.js (web).");
const runtimeField = oneOf("godot", "web");
const coverField = oneOf("cover.webp");
const authorField = text(1, 60);
const licenceField = oneOf(...LICENCES);
const statusExampleField = z
  .string()
  .refine((v) => v === "example", "Valor ainda não aceito. Com schema = 2, por enquanto só vale status = example.");
const discordIdsField = z.string().refine((v) => {
  if (v === "") return true;
  const list = v.split(",").map((item) => item.trim());
  return list.length <= 50 && list.every((item) => DISCORD_ID.test(item));
}, "Use até 50 IDs do Discord (17 a 20 dígitos cada), separados por vírgula, ou deixe em branco.");

const GAME = fields(
  {
    schema: oneOf("1"),
    id: gameIdField,
    name: text(1, 40),
    version: versionField,
    active: bool,
    runtime: runtimeField,
    entry: entryField,
    categories: listOf(CATEGORIES, 1, 3),
    description: text(10, 160),
    cover: coverField,
    author: authorField,
    licence: licenceField,
  },
  { low_score_wins: bool },
);

const GAME_EXAMPLE = fields(
  {
    schema: oneOf("2"),
    id: gameIdField,
    name_en: text(1, 40),
    name_pt_br: text(1, 40),
    description_en: text(10, 160),
    description_pt_br: text(10, 160),
    version: blankOr(versionField),
    active: bool,
    status: statusExampleField,
    runtime: blankOr(runtimeField),
    entry: blankOr(entryField),
    platform: oneOf(...PLATFORMS),
    genre: listOf(GENRES, 1, 3),
    recommended_players: blankOr(int(1, 20)),
    cover: blankOr(coverField),
    author: blankOr(authorField),
    licence: blankOr(licenceField),
    creator_discord_id: blankOr(z.string().regex(DISCORD_ID, "Use um ID do Discord de 17 a 20 dígitos, ou deixe em branco.")),
    access_discord_ids: discordIdsField,
  },
  { adult: bool, low_score_wins: blankOr(bool) },
);

const MODE = fields(
  { name: text(1, 32), help: text(10, 180), min_players: int(1, 8), max_players: int(1, 8), teams: bool, clock: oneOf("none", "turn", "bank") },
  { turn_ms: int(5_000, 300_000), bank_ms: int(30_000, 3_600_000), increment_ms: int(0, 60_000) },
);

const MODE_EXAMPLE = fields(
  { min_players: int(1, 20), max_players: int(1, 20) },
  {
    name: text(1, 32),
    help: text(10, 180),
    teams: bool,
    clock: oneOf("none", "turn", "bank"),
    turn_ms: int(5_000, 300_000),
    bank_ms: int(30_000, 3_600_000),
    increment_ms: int(0, 60_000),
  },
);

const CLOCK_KEYS = new Map([
  ["none", []],
  ["turn", ["turn_ms"]],
  ["bank", ["bank_ms", "increment_ms"]],
]);

const shot = like(SHOT, "Use shots/<nome>.webp, o nome só com letras minúsculas, números e -.");
const MEDIA = fields({}, { shot_turn: shot, shot_turn_alt: text(1, 160), shot_watch: shot, shot_watch_alt: text(1, 160) });

/** Smallest min_players and largest max_players across valid mode sections. */
export function playerBounds({ sections }: Ini): [number, number] | null {
  let min = Infinity;
  let max = -Infinity;
  for (const [name, found] of sections) {
    if (!name.startsWith("mode.")) continue;
    const lo = found.keys.get("min_players")?.value ?? "";
    const hi = found.keys.get("max_players")?.value ?? "";
    if (!/^[0-9]+$/.test(lo) || !/^[0-9]+$/.test(hi)) return null;
    min = Math.min(min, Number(lo));
    max = Math.max(max, Number(hi));
  }
  return min <= max ? [min, max] : null;
}

export function checkSchema({ sections }: Ini): Problem[] {
  const problems: Problem[] = [];
  const fail = (line: number, where: string, message: string) => void problems.push({ line, where, text: message });

  const section = (name: string, { line, keys }: Section, allowed: Fields) => {
    for (const [key, { value, line: at }] of keys) {
      const field = allowed.get(key);
      if (!field) {
        fail(at, `${name}.${key}`, `Chave desconhecida. As que valem aqui: ${[...allowed.keys()].join(", ")}.`);
        continue;
      }
      const result = field.type.safeParse(value);
      if (!result.success) fail(at, `${name}.${key}`, `Valor inválido. ${result.error.issues[0]!.message}`);
    }
    for (const [key, { optional }] of allowed) {
      if (!optional && !keys.has(key)) fail(line, `${name}.${key}`, `Falta a chave. Acrescente ${key} = ... nesta seção.`);
    }
  };

  /** step_1, step_2, ... with no hole. */
  const list = (name: string, found: Section, prefix: string, min: number, max: number, type: z.ZodType) => {
    const size = found.keys.size;
    if (size < min || size > max) fail(found.line, name, `Use de ${min} a ${max} itens (${prefix}_1, ${prefix}_2, ...).`);
    const expected = fields(Object.fromEntries(Array.from({ length: Math.min(size, max) }, (_, i) => [`${prefix}_${i + 1}`, type])));
    section(name, found, expected);
  };

  const game = sections.get("game")?.keys;
  const isV2 = game?.get("schema")?.value === "2";
  if (isV2) {
    const status = game?.get("status");
    if (!status || status.value !== "example") {
      fail(
        status?.line ?? sections.get("game")!.line,
        "game.status",
        status ? "Valor ainda não aceito. Com schema = 2, por enquanto só vale status = example." : "Falta a chave. Acrescente status = example nesta seção.",
      );
      const adult = game?.get("adult");
      if (adult?.value === "true") fail(adult.line, "game.adult", "adult = true só é aceito com status = example.");
      return problems;
    }
  }

  let modes = 0;
  const modeRanges: [number, number][] = [];
  for (const [name, found] of sections) {
    if (name === "game") section(name, found, isV2 ? GAME_EXAMPLE : GAME);
    else if (name === "how_to_play") list(name, found, "step", 1, 12, text(5, 240, true));
    else if (name === "credits") list(name, found, "credit", 0, 16, text(3, 160));
    else if (name === "media") {
      section(name, found, MEDIA);
      for (const one of ["shot_turn", "shot_watch"]) {
        if (found.keys.has(one) !== found.keys.has(`${one}_alt`)) {
          fail(found.line, `media.${one}`, `A imagem e o texto dela andam juntos: ${one} e ${one}_alt.`);
        }
      }
    } else if (/^mode\.[a-z0-9-]{1,32}$/.test(name)) {
      if (RESERVED.has(name.slice(5))) fail(found.line, name, "Este id de modo é reservado. Escolha outro.");
      if (++modes === 9) fail(found.line, name, "No máximo 8 modos.");
      section(name, found, isV2 ? MODE_EXAMPLE : MODE);
      const get = (key: string) => found.keys.get(key)?.value;
      const [min, max] = [Number(get("min_players")), Number(get("max_players"))];
      if (!Number.isNaN(min) && !Number.isNaN(max)) {
        if (min > max) fail(found.line, `${name}.min_players`, "min_players não pode passar de max_players.");
        else modeRanges.push([min, max]);
        if (get("teams") === "true" && (min % 2 || max % 2)) {
          fail(found.line, `${name}.teams`, "Com times, min_players e max_players precisam ser pares.");
        }
      }
      const clock = get("clock");
      const wanted = CLOCK_KEYS.get(clock ?? "");
      if (wanted) {
        for (const key of ["turn_ms", "bank_ms", "increment_ms"]) {
          if (found.keys.has(key) !== wanted.includes(key)) {
            fail(found.keys.get(key)?.line ?? found.line, `${name}.${key}`, wanted.includes(key) ? `clock = ${clock} pede esta chave.` : `clock = ${clock} não usa esta chave. Apague.`);
          }
        }
      }
    } else if (!/^cosmetic\.[a-z0-9._-]+$/.test(name)) {
      // cosmetic.* is kept for HUB-54: parsed, not read.
      fail(found.line, name, "Seção desconhecida. Valem: [game], [how_to_play], [credits], [media] e [mode.<id>].");
    }
  }
  if (!sections.has("game")) fail(1, "game", "Falta a seção [game].");
  if (!isV2 && !sections.has("how_to_play")) fail(1, "how_to_play", "Falta a seção [how_to_play], com step_1 = ...");
  if (modes === 0) fail(1, "mode", "Falta ao menos um modo: uma seção [mode.<id>].");

  const [runtime, entry] = [game?.get("runtime")?.value, game?.get("entry")];
  // The Hub's page loads this one name.
  if (entry && entry.value !== "") {
    if (runtime === "web" && entry.value !== "index.js") fail(entry.line, "game.entry", "Com runtime = web, use index.js.");
    if (runtime === "godot" && !entry.value.endsWith(".tscn")) fail(entry.line, "game.entry", "Com runtime = godot, use um arquivo .tscn.");
  }
  const recommended = game?.get("recommended_players");
  if (isV2 && recommended && recommended.value !== "" && /^[0-9]+$/.test(recommended.value) && modeRanges.length > 0) {
    const count = Number(recommended.value);
    if (!modeRanges.some(([min, max]) => min <= count && count <= max)) {
      fail(recommended.line, "game.recommended_players", "recommended_players precisa estar dentro de algum modo.");
    }
  }
  return problems;
}
