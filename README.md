# EmpireGames

Games application for EmpireHub.

> **Estado (2026-12-23):** nenhum jogo criado. Os jogos serão feitos em Godot e exportados para a web (`docs/project-planning-and-instructions/REPLANNING.md` do EmpireHub); o texto abaixo descreve o desenho anterior, com templates da `EmpireEngine`. A pasta `EmpireGamesDevelopment/` daqui é uma cópia vazia: o guia fica no repositório EmpireHubGamesDevelopment.

## Projeto Godot

`godot/` é o único projeto Godot (4.8-stable, renderizador Compatibility, exportação web sem threads). Tem as mesas de dominó, de damas e de sinuca, dirigidas só pela ponte do hub (`window.EmpireBridge`, `contracts.md` seção 8): o jogo desenha `view`, `events` e `secret` e envia intenções, sem decidir regra; tudo é desenhado em código, sem arquivos de imagem, fonte ou som. O CI (`.github/workflows/godot-export.yml`) roda os testes, exporta o projeto, faz a varredura de segredos e, só em push na `main`, guarda o build como artefato. Localmente:

```bash
mkdir -p build/web
godot --headless --path godot --import
godot --headless --path godot --export-release Web ../build/web/index.html
```

O build precisa ser servido por HTTP (abrir o arquivo direto não funciona).

| Pasta | Conteúdo |
|---|---|
| `godot/main.gd` | Carregador: troca de cena a cada `load` |
| `godot/baked.gd` | O que não se mexe (mesa, tabuleiro) desenhado uma vez numa textura e redesenhado só ao mudar de tamanho. O projeto usa `low_processor_mode`: um quadro só é desenhado quando algo muda |
| `godot/shared/` | O que as mesas usam: mensagens do hub, composição larga e alta, toque, intenção pendente e texto |
| `godot/pool/` | Cena da sinuca: mira, guia, força, efeito, caçapa indicada, bola na mão, lupa, a reprodução dos trajetos do servidor, a faixa das bolas encaçapadas e a mira do outro jogador (`preview`). As bolas são um shader (`ball.gdshader`). A guia é só desenho: o cliente não simula física |
| `godot/bridge/` | Cliente da ponte e leitura das mensagens; mensagem malformada é ignorada |
| `godot/domino/` | Cena do dominó: corrente, mão, monte, lugares, animações; no modo Duplas, o placar de cada dupla e o fim de cada mão (`duplas.gd`; os lugares em `seats.gd`, parceiro à frente). Peças (`tile_view.gd`) e mesa (`board.gd`) são desenhadas em código; cada face é guardada em textura (`tile_art.gd`) |
| `godot/checkers/` | Cena das damas, para os três modos: tabuleiro virado para quem joga, escolha do caminho, capturadas, animações. A moldura é desenhada em código e as peças são um shader (`disc.gdshader`) |
| `godot/tests/` | Testes das leituras, dos layouts, da escolha de caminho, da orientação, da bola fantasma, dos trajetos e do toque até a intenção: `godot --headless --path godot --import` (num checkout novo, para os sons) e `godot --headless --path godot --script res://tests/run_tests.gd` (fora do export) |
| `godot/sounds/` | Os sons das mesas, com licenças e `assets.lock.json`; vêm do EmpireAssets por `tools/sounds.sh`, sem edição (quem toca é `shared/sounds.gd`) |
| `godot/dev/` | Página de desenvolvimento que faz o papel do hub com mensagens gravadas de `rules/domino`, `rules/checkers` e `rules/pool` (fora do export) |

Para abrir a página de desenvolvimento, exporte, sirva a raiz do repositório com `python3 -m http.server --bind 127.0.0.1` e abra `http://127.0.0.1:8000/godot/dev/`.

## Regras

`rules/<jogo>/` guarda as regras em TypeScript puro, executadas só no `EmpireServer` (contrato: `docs/specs/002-playable-activity/contracts.md` do EmpireHub). Cada pasta é um pacote `@empirehub/rules-<jogo>` do workspace do EmpireHub e exporta `rules` por `src/index.ts`; lint, tipos e testes rodam a partir de `source/` do Hub.

- `rules/domino`: modos Compra (`draw`) e Bloqueio (`block`), de 2 a 4 lugares, e Duplas (`duplas`), 2 contra 2 até 6 pontos ([fontes e pontuação](rules/domino/README.md)).
- `rules/checkers`: damas 8x8, modos `brasileira`, `relampago` e `perde-ganha` ([fonte das regras](rules/checkers/README.md)).
- `rules/pool`: sinuca, modos `bola-8`, `bola-9` e `regra-brasileira`; a tacada é simulada no servidor ([mesa, física e regras](rules/pool/README.md)).

## Visão Geral

Guarda os **cartuchos** do EmpireHub: cada jogo é praticamente só lógica/regras (`GameLogic.ts`) — quem renderiza é o `EmpireClient` usando os templates da `EmpireEngine` (veja [`ARCHITECTURE.md`](../../../docs/project-planning-and-instructions/ARCHITECTURE.md)). Um jogo pode trazer cena e/ou assets próprios quando precisar de algo fora do repertório genérico da Engine — é uma válvula de escape, não a regra. Hoje o diretório só contém a documentação/template de referência (`EmpireGamesDevelopment/`); ainda não existe uma pasta de jogo real.

## Estrutura

```
EmpireGames/
├── gamelist.ini                # registro dos jogos instalados (lido pelo gamesRegistry do EmpireServer) — vazio por enquanto
├── gamelist-project.md         # notas/planejamento de jogos — vazio por enquanto
└── EmpireGamesDevelopment/     # documentação, templates e exemplos — NÃO é código de produção, é referência viva
    ├── docs/
    │   ├── README.md
    │   ├── CORE-API-FOR-GAMES.md      # como um jogo fala com o EmpireServer
    │   ├── ENGINE-API-FOR-GAMES.md    # como um jogo consome templates/assets da EmpireEngine
    │   ├── GAME-DEVELOPMENT-GUIDE.md  # passo a passo para criar um jogo novo
    │   └── TROUBLESHOOTING.md
    └── template/
        └── my-game/                   # scaffold de referência para um jogo novo
            ├── game.ini                 # manifest do jogo
            ├── config/
            │   ├── gameConfig.ts
            │   ├── loadGameConfig.ts
            │   ├── loadGameConfig.test.ts
            │   └── __fixtures__/         # empty.ini, mismatched-id.ini — casos de teste do loader
            ├── server/
            │   └── GameLogic.ts           # contrato de lógica server-side (onPlayerAction, checkWinCondition)
            ├── src/
            │   ├── main.tsx
            │   ├── types.ts
            │   ├── scenes/
            │   │   └── GameScene.ts        # cena própria (quando o jogo não usa só templates da Engine)
            │   └── services/
            │       ├── CoreService.ts       # chamadas ao EmpireServer
            │       └── EngineService.ts     # chamadas à EmpireEngine
            └── assets/                    # assets próprios do jogo (escape hatch — vazio no template)
```

> Um jogo real (ex.: `EmpireGames/tic-tac-toe/`) ainda não foi criado nesta estrutura. Este README será ampliado com a lista de jogos publicados assim que o primeiro for codificado.
