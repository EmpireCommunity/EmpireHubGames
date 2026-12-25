// The grammar of game.ini (T-222, section 1). Strict on purpose: two parsers must not be able to disagree.
export const MAX_BYTES = 16_384;
export const MAX_LINES = 500;

export interface Problem {
  line: number;
  where: string;
  text: string;
}
export interface Value {
  value: string;
  line: number;
}
export interface Section {
  line: number;
  keys: Map<string, Value>;
}
export interface Ini {
  sections: Map<string, Section>;
  problems: Problem[];
}

// Controls other than tab and line ends, line separators other parsers honour, and every character that is not seen.
const FORBIDDEN = /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f-\u009f\u2028\u2029\p{Cf}\p{Default_Ignorable_Code_Point}]|\r(?!\n)/u;
const BLANKS = /^[ \t]+|[ \t]+$/g;

export function parseIni(bytes: Uint8Array): Ini {
  const sections = new Map<string, Section>();
  const problems: Problem[] = [];
  const fail = (line: number, where: string, text: string) => void problems.push({ line, where, text });
  const refused = () => ({ sections: new Map<string, Section>(), problems });

  if (bytes.length > MAX_BYTES) {
    fail(1, "arquivo", `O arquivo passa de ${MAX_BYTES} bytes. Encurte os textos.`);
    return refused();
  }
  let text: string;
  try {
    text = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(bytes);
  } catch {
    fail(1, "arquivo", "O arquivo não é UTF-8. No editor, salve como UTF-8 sem BOM.");
    return refused();
  }
  if (text.startsWith("\ufeff")) {
    fail(1, "arquivo", "O arquivo começa com BOM. Salve como UTF-8 sem BOM.");
    return refused();
  }
  const lines = text.split("\n");
  if (lines.at(-1) === "") lines.pop();
  if (lines.length > MAX_LINES) {
    fail(1, "arquivo", `O arquivo passa de ${MAX_LINES} linhas. Encurte.`);
    return refused();
  }

  let current: Section | null = null;
  let name = "";
  for (const [index, raw] of lines.entries()) {
    const number = index + 1;
    const whole = raw.endsWith("\r") ? raw.slice(0, -1) : raw;
    if (FORBIDDEN.test(whole)) {
      fail(number, "arquivo", "A linha tem um caractere invisível proibido (controle ou direção de texto). Apague e digite de novo.");
      continue;
    }
    const line = whole.replace(BLANKS, "");
    if (line === "" || line.startsWith("#") || line.startsWith(";")) continue;

    if (line.startsWith("[")) {
      const found = /^\[([a-z0-9._-]+)\]$/.exec(line);
      current = null;
      if (!found) {
        fail(number, "seção", "Nome de seção inválido. Use [letras-minúsculas], sem nada depois do ]: comentário vai em linha própria.");
        continue;
      }
      name = found[1]!;
      if (sections.has(name)) {
        fail(number, name, "A seção aparece duas vezes. Junte as duas em uma só.");
        continue;
      }
      current = { line: number, keys: new Map() };
      sections.set(name, current);
      continue;
    }

    const equals = line.indexOf("=");
    const key = equals < 0 ? "" : line.slice(0, equals).replace(BLANKS, "");
    if (!/^[a-z0-9_]+$/.test(key)) {
      fail(number, name || "arquivo", "Linha que não entendi. Escreva chave = valor, com a chave em letras minúsculas, números e _.");
      continue;
    }
    if (!current) {
      fail(number, key, "Chave fora de uma seção. Coloque-a abaixo de um [nome] válido.");
      continue;
    }
    if (current.keys.has(key)) {
      fail(number, `${name}.${key}`, "A chave aparece duas vezes. Apague uma.");
      continue;
    }
    let value = line.slice(equals + 1).replace(BLANKS, "");
    if (value.startsWith('"')) {
      const quoted = /^"((?:[^"\\]|\\["\\n])*)"$/.exec(value);
      if (!quoted) {
        fail(number, `${name}.${key}`, 'Aspas mal fechadas. Dentro de aspas só valem \\" , \\\\ e \\n, e nada depois da última aspa.');
        continue;
      }
      value = quoted[1]!.replace(/\\(["\\n])/g, (_, c: string) => (c === "n" ? "\n" : c));
    }
    if (/<[a-zA-Z/!?]/.test(value)) {
      fail(number, `${name}.${key}`, "HTML não é permitido. Escreva só texto.");
      continue;
    }
    current.keys.set(key, { value, line: number });
  }
  return { sections, problems };
}
