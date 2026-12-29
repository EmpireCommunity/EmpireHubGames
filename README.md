# EmpireHubGames

> **Vem mudança por aí.** As mesas dos jogos vão passar a rodar numa engine pública. Está planejado, ainda não existe. Antes de começar um jogo novo, leia [O que vai mudar](https://github.com/EmpireCommunity/EmpireHubGamesDevelopment/blob/main/docs/o-que-vai-mudar.md), no guia de quem cria jogos.

Os jogos do EmpireHub: dominó, damas, sinuca, truco, xadrez, ludo, capote e Duno - Last Card, um jogo de cartas de descarte. No workspace do Hub, este repositório é o submodule `source/apps/EmpireGames`.

- `games/<id>/`: cada jogo, com o seu `game.ini` (nome, modos, como jogar; formato em [`tools/manifest`](tools/manifest/README.md)), a capa e, em `rules/`, as regras em TypeScript, executadas só no servidor.
- `godot/`: as mesas, um único projeto Godot exportado para a web, que o Hub abre num `iframe`.

## Jogos

| Jogo | Lugares | Modos (`id`) | Regras | Mesa |
|---|---|---|---|---|
| Dominó | 2 a 4 (duplas: 4) | Compra (`draw`), Bloqueio (`block`), Duplas (`duplas`) | `games/domino/rules/` | `godot/domino/` |
| Damas | 2 | Brasileira (`brasileira`), Relâmpago (`relampago`), Perde-ganha (`perde-ganha`) | `games/checkers/rules/` | `godot/checkers/` |
| Sinuca | 2 | Bola 8 (`bola-8`), Bola 9 (`bola-9`), Regra brasileira (`regra-brasileira`) | `games/pool/rules/` | `godot/pool/` |
| Truco Paulista | 2 ou 4 | 1 x 1 (`paulista`), duplas (`paulista-duplas`) | `games/truco/rules/` | `godot/truco/` |
| Xadrez | 2 | Xadrez (`xadrez`), Relâmpago (`xadrez-relampago`) | `games/chess/rules/` | `godot/chess/` |
| Ludo | 2 a 4 | Ludo (`ludo`), Ludo rápido (`ludo-rapido`) | `games/ludo/rules/` | `godot/ludo/` |
| Capote | 2 a 6 | Capote (`capote`) | `games/capote/rules/` | `godot/capote/` |
| Duno - Last Card | 2 a 4 | Descarte (`descarte`) | `games/discard/rules/` | `godot/discard/` |

## Projeto Godot

`godot/` é o único projeto Godot (4.8-stable, renderizador Compatibility, exportação web sem threads). Tem as mesas dos oito jogos, dirigidas só pela ponte do hub (`window.EmpireBridge`, `contracts.md` seção 8): o jogo desenha `view`, `events` e `secret`, envia intenções e a mira de quem joga (`preview`) e avisa quando a animação acaba (`animated`), sem decidir regra; tudo é desenhado em código e em shaders, menos as figuras das cartas e o brasão da vitória (`godot/art/`); os únicos arquivos são os sons e a fonte (Inter). Parte das gravações vai ao lado do pacote (`sounds-extra/`). O CI (`.github/workflows/godot-export.yml`) roda os testes, exporta o projeto, confere o limite de tamanho (`index.pck` até 2 MiB, download comprimido até 12 MiB), confere e copia os sons de fora do pacote (`tools/godot/sounds-extra.ts`), faz a varredura de segredos e, só em push na `main`, guarda o build como artefato. Localmente:

```bash
mkdir -p build/web
godot --headless --path godot --import
godot --headless --path godot --export-release Web ../build/web/index.html
node tools/godot/sounds-extra.ts godot/shared/sounds.gd sounds-extra build/web
```

O build precisa ser servido por HTTP (abrir o arquivo direto não funciona).

| Pasta | Conteúdo |
|---|---|
| `godot/main.gd` | Carregador: troca de cena a cada `load` |
| `godot/baked.gd` | O que não se mexe (mesa, tabuleiro) desenhado uma vez numa textura e redesenhado só ao mudar de tamanho. O projeto usa `low_processor_mode`: um quadro só é desenhado quando algo muda |
| `godot/shared/` | A base das mesas (`game_table.gd`: composição larga e alta, toque, intenção pendente, texto e relógios), a fonte das mesas (`fonts.gd`, carregada antes de qualquer cena), os nomes como as mesas os desenham (`names.gd`), o monte das cartas, que embaralha e distribui (`card_deck.gd`), o tabuleiro 8x8 de damas e xadrez (`board.gd`, `board_geometry.gd`), os sons (`sounds.gd`) e a paleta |
| `godot/shared/effects.gd` | Os efeitos comuns às mesas (vez, captura, ponto, vitória, derrota, empate), com o som de cada um: `play(momento, onde, opções)`. A linguagem está em [`DESIGN.md`](DESIGN.md) |
| `godot/shared/cards.gd`, `card_view.gd` | As cartas de baralho e do jogo de descarte, desenhadas em código e guardadas em textura (as mesas de madeira têm as suas em `shared/wood/`) uma vez por tamanho |
| `godot/fonts/` | Inter 700 recortada para latim e latim estendido (48 KB), com a licença e o `assets.lock.json`; vem do EmpireAssets por `tools/font.sh`. O que ela não tem cai na fonte do próprio Godot |
| `godot/truco/` | Cena do truco, 1 x 1 e duplas: mão, vira e manilha, vazas, valor da mão, pedidos de aumento, mão de onze e de ferro, carta coberta. A base das mesas de cartas (lugares, cartas em movimento, botões, chamada) está em `shared/card_table.gd` |
| `godot/capote/` | Cena do capote, de 2 a 6 lugares: a vaza no meio, o papel da manilha, os blocos do palpite e o monte, que junta, embaralha e distribui a cada mão. Nomes, palpites, vazas, vidas e a vez ficam nas placas do hub. |
| `godot/discard/` | Cena de Duno - Last Card, o jogo de descarte, de 2 a 4 lugares: a mão em fileiras de qualquer tamanho, monte e descarte, a cor em jogo e o sentido, a escolha de cor do curinga, compra e passe, o aviso de última carta e as mãos abertas no fim |
| `godot/pool/` | Cena da sinuca: mira, guia, força, efeito, caçapa indicada, bola na mão, lupa, a reprodução dos trajetos do servidor, a faixa das bolas (e, na Bola 9 e na brasileira, faltas ou pontos e a bola da vez), o aviso de falta e a mira do outro jogador (`preview`). As bolas são um shader (`ball.gdshader`). A guia é só desenho: o cliente não simula física |
| `godot/bridge/` | Cliente da ponte e leitura das mensagens; mensagem malformada é ignorada |
| `godot/domino/` | Cena do dominó: mesa aberta com corrente, mão e monte (nomes, contagens, vez e placar são do hub), o embaralhar e distribuir de cada mão (`deal.gd`) e, em Duplas, o fim de cada mão (`duplas.gd`; `seats.gd` diz por onde as pedras de cada um saem, parceiro à frente). Peças (`tile_view.gd`) e mesa (`board.gd`) são desenhadas em código; cada face é guardada em textura (`tile_art.gd`) |
| `godot/checkers/` | Cena das damas, para os três modos: tabuleiro virado para quem joga, escolha do caminho, capturadas, animações, o nome de cada jogador e, no fim, como acabou e quem venceu. O tabuleiro é o de `shared/board.gd` e as peças são um shader (`disc.gdshader`) |
| `godot/chess/` | Cena do xadrez, para os dois modos: tabuleiro virado para quem joga, casas permitidas, último lance, xeque, peças perdidas de cada lado, escolha na promoção, roque e en passant animados, os dois relógios com o nome de cada jogador e, no fim, como acabou e quem venceu. As peças são desenhadas em código (`piece.gd`) |
| `godot/ludo/` | Cena do ludo, para os dois modos: tabuleiro virado para o seu quintal ficar embaixo à esquerda, peões distinguidos também por símbolo, peões na mesma casa lado a lado, casas seguras marcadas, destaque dos que podem andar e de onde cairiam, o dado e, no fim, quem venceu |
| `godot/tests/` | Testes das leituras, dos layouts, da escolha de caminho, da orientação, da bola fantasma, dos trajetos e do toque até a intenção: `godot --headless --path godot --import` (num checkout novo, para os sons) e `godot --headless --path godot --script res://tests/run_tests.gd` (fora do export) |
| `godot/sounds/` | Os sons das mesas, com licenças e `assets.lock.json`; vêm do EmpireAssets por `tools/sounds.sh`, sem edição; em `own/` as nossas gravações, com crédito próprio (quem toca é `shared/sounds.gd`) |
| `sounds-extra/` | Gravações a mais de sons que já estão no pacote. O nome leva o hash do conteúdo (`tools/sounds.sh extra <arquivo.ogg>` copia e imprime a linha de `EXTRA` em `shared/sounds.gd`, com o ganho a preencher). O CI confere nome, hash, tamanho e duração (até 64 KB e 10 s por arquivo, 600 KB e 100 arquivos), copia para o lado do `index.pck` e escreve `sounds.sha256`; na web, `shared/sound_fetch.gd` busca um por vez depois que a mesa aparece, só com som ligado, e só toca o arquivo idêntico ao da tabela |
| `godot/dev/` | Página de desenvolvimento que faz o papel do hub com mensagens gravadas de `games/domino/rules/`, `games/checkers/rules/`, `games/pool/rules/`, `games/truco/rules/`, `games/chess/rules/`, `games/ludo/rules/`, `games/capote/rules/` e `games/discard/rules/` (fora do export) |

Para abrir a página de desenvolvimento, exporte, sirva a raiz do repositório com `python3 -m http.server --bind 127.0.0.1` e abra `http://127.0.0.1:8000/godot/dev/`.

## Regras

`games/<jogo>/rules/` guarda as regras em TypeScript puro, executadas só no `EmpireServer` (contrato: `docs/specs/002-playable-activity/contracts.md` do EmpireHub). Cada pasta é um pacote `@empirehub/rules-<jogo>` do workspace do EmpireHub e exporta `rules` por `src/index.ts`. Numa série, `init` recebe `first`, o lugar que abre a partida; lint, tipos e testes rodam a partir de `source/` do Hub.

- `games/domino/rules/`: modos Compra (`draw`) e Bloqueio (`block`), de 2 a 4 lugares, e Duplas (`duplas`), 2 contra 2 até 6 pontos ([fontes e pontuação](games/domino/rules/README.md)).
- `games/checkers/rules/`: damas 8x8, modos `brasileira`, `relampago` e `perde-ganha` ([fonte das regras](games/checkers/rules/README.md)).
- `games/pool/rules/`: sinuca, modos `bola-8`, `bola-9` e `regra-brasileira`; a tacada é simulada no servidor ([mesa, física e regras](games/pool/rules/README.md)).
- `games/truco/rules/`: Truco Paulista, modos `paulista` e `paulista-duplas` ([regras](games/truco/rules/README.md)).
- `games/chess/rules/`: xadrez, modos `xadrez` e `xadrez-relampago` ([regras e uso do chess.js](games/chess/rules/README.md)).
- `games/ludo/rules/`: modos `ludo` e `ludo-rapido`, de 2 a 4 lugares; o dado é rolado no servidor ([regras](games/ludo/rules/README.md)).
- `games/capote/rules/`: palpite de vazas com o baralho do truco, de 2 a 6 lugares ([regras](games/capote/rules/README.md)).
- `games/discard/rules/`: Duno - Last Card, o jogo de descarte, modo `descarte`, de 2 a 4 lugares ([regras](games/discard/rules/README.md)).

## Créditos

- Figuras das cartas e brasão da vitória: feitos para este projeto com o ChatGPT Images ([pedidos e data](godot/art/CREDITS.md)).
- Sons: Casino Audio, Impact Sounds, Interface Sounds, Music Jingles e RPG Audio, de [Kenney](https://kenney.nl) (CC0 1.0); licenças do [Casino Audio](godot/sounds/License-casino-audio.txt), do [Impact Sounds](godot/sounds/License-impact-sounds.txt), do [Interface Sounds](godot/sounds/License-interface-sounds.txt), do [Music Jingles](godot/sounds/License-music-jingles.txt) e do [RPG Audio](godot/sounds/License-rpg-audio.txt).
- Fonte das mesas: [Inter](https://github.com/rsms/inter), dos autores do projeto Inter (OFL 1.1); [licença](godot/fonts/License-inter.txt).
- Lances de xadrez: [chess.js](https://github.com/jhlywa/chess.js) (BSD-2-Clause).

As capas (`games/<id>/cover.webp`) são renders próprios. Sinuca, damas, dominó e ludo: madeiras e linho do Poly Haven e dado de `2d/dice/thirdparty/dice-jameswhite` (CC0 1.0). Xadrez: peças `3d/games/thirdparty/polyhaven-chess-set` (CC0 1.0). Truco e capote: figuras de `2d/cards/thirdparty/english-pattern-diamond-courts`, de Dmitry Fomin (CC0 1.0). Duno: desenhada com as nossas cartas. As telas em `shots/` são capturas das mesas.

## Criar um jogo

[`docs/como-criar-um-jogo.md`](docs/como-criar-um-jogo.md): as regras, a mesa em Godot, os testes e o que muda no Hub.

