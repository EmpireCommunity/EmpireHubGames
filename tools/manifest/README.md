# Validador do `game.ini`

Cada jogo mora em `games/<id>/` e se descreve em um arquivo, o `game.ini`. Este programa lê a pasta do seu jogo e diz, linha por linha, o que corrigir. Ele só lê arquivos: não roda nada do seu jogo.

Precisa do Node 26 e do pnpm. Na primeira vez, dentro desta pasta:

```bash
pnpm install --frozen-lockfile --ignore-scripts
```

Depois, a partir da raiz do repositório:

```bash
node tools/manifest/validate.ts games/game-tabletop-tic_tac_toe-2-2   # um jogo
node tools/manifest/validate.ts                                       # todos
```

Cada problema sai assim: `games/domino/game.ini:6: [game.version] Valor inválido. Use três números, como 1.0.0.`

## `schema = 2` (`status = example`)

Para jogos planejados (`Em breve`), o `game.ini` usa `schema = 2` e `status = example` (os demais estágios ainda são recusados). A pasta se chama `game-<platform>-<name>-<min_players>-<max_players>`, com `<name>` em minúsculas, números e `_`; os números batem com o menor `min_players` e o maior `max_players` dos modos. O `id` precisa ser único entre todas as pastas dos dois esquemas.

- Campos obrigatórios: `id`, `name_en`, `name_pt_br` (1–40), `description_en`, `description_pt_br` (10–160, texto puro), `active`, `status = example`, `platform` (`tabletop`, `board`, `card`, `arcade`, `party`), `genre` (1 a 3 sem repetir: `strategy`, `luck`, `bar`, `precision`, `memory`, `word`, `puzzle`, `action`), e pelo menos um `[mode.<id>]` com `min_players`/`max_players` de 1 a 20.
- `adult = true` é opcional e só vale com `status = example`.
- `creator_discord_id` (1 ID de 17–20 dígitos) e `access_discord_ids` (até 50 IDs separados por vírgula) ficam em texto e **são públicos** no repositório (e permanecem no histórico do git mesmo se removidos); podem ficar em branco. O `.gitleaks.toml` dispensa apenas a regra `discord-client-id` nessas duas linhas dentro de `games/*/game.ini`.
- `version`, `runtime`, `entry`, `recommended_players` (dentro de algum modo se preenchido), `cover`, `author`, `licence` e `low_score_wins` podem ficar em branco em `example`. `[how_to_play]`, `cover.webp`, `rules/` e a cena/script só são validados se existirem.

## A pasta de um jogo

```
games/velha/
├── game.ini
├── cover.webp          # até 100 KiB e 1280×720
├── shots/              # opcional, até 150 KiB e 1920×1080 cada
├── rules/              # as regras: package.json e src/index.ts
└── web/index.js        # quando runtime = web: scripts, estilos e mídia, sem nenhuma página .html
                        #   (até 50 arquivos, 2 MiB, 1 MiB compactada)
```

Pode haver ainda `README.md`, `rules/README.md`, `godot/` e `dev/` (a sua página de teste, que o Hub não usa). `node_modules/`, `.godot/` e `build/` podem existir na sua máquina, mas nunca no git. Em `rules/src/` só arquivos `.ts`. Qualquer outro arquivo, nome começado por ponto ou atalho (symlink) é recusado.

Com `runtime = web`, o Hub gera a página do jogo: ela tem um `<div id="root"></div>`, carrega `web/style.css` se existir e depois o seu script de entrada.

## `game.ini`

UTF-8 sem BOM, até 16 KiB e 500 linhas. Comentário só em linha própria, com `#` ou `;`. Só texto, sem HTML. Entre aspas valem `\"`, `\\` e `\n`.

```ini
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
author = Seu nome
licence = MIT

[how_to_play]
step_1 = Dois jogadores marcam X e O no tabuleiro 3x3.
step_2 = Vence quem alinhar três marcas primeiro.

[mode.classico]
name = Clássico
help = Partida rápida 1 contra 1 no tabuleiro 3x3.
min_players = 2
max_players = 2
teams = false
clock = turn
turn_ms = 30000
```

| Seção | Chaves |
|---|---|
| `[game]` | todas as do exemplo; `low_score_wins` (opcional) quando vence quem fizer menos pontos. `categories`: de 1 a 3 entre `estrategia`, `tabuleiro`, `bar`, `precisao`. `licence`: `MIT`, `Apache-2.0`, `BSD-2-Clause`, `BSD-3-Clause`, `ISC` ou `CC0-1.0` |
| `[how_to_play]` | `step_1` a `step_12`, em ordem |
| `[mode.<id>]` | de 1 a 8, na ordem em que aparecem na tela. `clock`: `none`, `turn` (com `turn_ms`) ou `bank` (com `bank_ms` e `increment_ms`) |
| `[credits]` | opcional: `credit_1` a `credit_16` |
| `[media]` | opcional: `shot_turn` e `shot_watch` (`shots/<nome>.webp`), cada um com o seu texto `_alt` |

## `rules/package.json`

Copie este modelo e troque `velha` pelo seu `id`. Scripts e dependências a mais são recusados; se o seu jogo precisar de uma biblioteca, peça antes.

```json
{
  "name": "@empirehub/rules-velha",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "exports": "./src/index.ts",
  "scripts": { "typecheck": "tsc -p tsconfig.json" },
  "devDependencies": { "@empirehub/shared-types": "workspace:*" }
}
```

E este é o `rules/tsconfig.json`, igual para todos, sem mudar nada:

```json
{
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
```

## Antes de mandar

Na raiz do repositório, o que o CI roda com as suas regras:

```bash
pnpm install --ignore-scripts
pnpm test               # os testes das regras
pnpm run typecheck      # os tipos, com o mesmo rigor do Hub; só um jogo: pnpm run typecheck games/velha
```

## `--with-rules`

```bash
node tools/manifest/validate.ts --with-rules games/velha
```

Confere se os modos do `game.ini` são os mesmos que as regras declaram. **Este modo executa o código das regras.** Use só com código seu ou em um contêiner ou CI isolado, nunca para examinar o jogo de outra pessoa na sua máquina.
