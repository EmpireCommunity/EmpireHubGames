# Plano dos efeitos

A linguagem está em [`DESIGN.md`](../DESIGN.md). Aqui: o que cada mesa tem hoje, o trabalho em ordem, os assets e a arte
que falta. Levantado em 2026-12-24 sobre o código de `96ac4ba`, passando as mensagens gravadas de `godot/dev/` pelas mesas em
390x652 e 1120x708. Alguns fins foram derivados delas: a mesma partida vista de outro lugar, ou com o resultado trocado
para empate. Os sons foram lidos da lista do que tocou, não ouvidos.

## O que falta na arte

O EmpireAssets não tinha estas quatro imagens. Feitas em 2026-12-24: estão em `godot/art/`, com os créditos. O resto continua desenhado em código, que fica nítido em
qualquer escala e não pesa.

| Prioridade | Imagem | Tamanho | Estilo | Onde |
|---|---|---|---|---|
| 1 | Valete, dama e rei: três figuras, uma por imagem | 320x640 cada, fundo transparente | Meio corpo, plano, 3 ou 4 tons sem cor (o jogo tinge por naipe), traço grosso, silhuetas bem diferentes, legível a 60 px de largura. Sem texto nem naipe | `shared/cards.gd`, campo das figuras: Truco e Capote |
| 2 | Brasão da vitória: coroa sobre dois ramos | 512x512, fundo transparente | Latão visto de cima, como os losangos das molduras, luz do alto à esquerda, sem brilho em volta | `shared/effects.gd`, momento da vitória, nas oito mesas |

O que a biblioteca tem e por que não serve:

- `2d/cards/thirdparty/free-game-assets-08-playing-cards` (CC BY 3.0): valete, dama e rei quase iguais, com detalhe que vira
  ruído a 60 px.
- `2d/cards/thirdparty/casino-pack` (CC BY-SA 4.0): obriga a compartilhar pela mesma licença, e traz clima de cassino.
- `2d/cards/thirdparty/card-game-gfx` e `card-asset`: licença própria, que limita a redistribuição; o repositório é público.
- `2d/cards/kenney/playing-cards-pack` (`ok`): pixel art, outra família visual.
- `ui/kenney/medals` (`ok`): medalha de fita, outra matéria.

Orçamento: até 120 KB em WebP para as quatro.

## Assets escolhidos

Imagens: nenhuma. `vfx/kenney/particle-pack` (`ok`) foi descartado: são brilhos de 512x512 com 30 a 90 KB cada, e o
`DESIGN.md` do hub proíbe brilho em volta de elemento.

Sons: os 32 arquivos que já estão em `godot/sounds/` (322.672 bytes), todos de kits `ok` (CC0). Kits, arquivos e licenças em
`godot/sounds/CREDITS.md` e `assets.lock.json`; escolha e volume são do Timbre.

| Kit | Uso |
|---|---|
| `audio/sfx/kenney/casino-audio` | `deal`, `draw`, `card`, `ball`, `dice` |
| `audio/sfx/kenney/impact-sounds` | `tile`, `piece`, `rail`, `knock`, `strike`, `pocket`, `capture` |
| `audio/ui/kenney/interface-sounds` | `button`, `refused`, `tick`, `call` |
| `audio/music/kenney/music-jingles` | `points`, `round`, `win`, `loss`, `tie` |

Limite de `index.pck`: 2 MiB. O build de `96ac4ba` tinha 434.108 bytes, com os sons antigos.

## As oito mesas, por momento

Tem = funciona e se entende. Fraco = existe, mas passa despercebido ou diz a coisa errada. Falta = não existe.

| Mesa | Distribuir | Jogar | Captura, ponto | Sua vez | Últimos 5 s | Vitória | Derrota | Empate | Fim da mão |
|---|---|---|---|---|---|---|---|---|---|
| Dominó | Falta | Tem | Tem (placar) | Fraco | Falta | Fraco | Falta | Falta | Tem |
| Damas | não se aplica | Tem | Fraco | Fraco | Fraco | Fraco | Falta | Falta | não se aplica |
| Xadrez | não se aplica | Tem | Fraco | Fraco | Fraco | Fraco | Falta | Falta | não se aplica |
| Sinuca | não se aplica | Tem | Tem | Fraco | Falta | Fraco | Falta | não se aplica | não se aplica |
| Ludo | não se aplica | Tem | Fraco | Fraco | Falta | Fraco | Falta | não se aplica | não se aplica |
| Truco | Tem | Tem | Tem | Tem | Falta | Fraco | Falta | não se aplica | Tem |
| Duno | Tem | Tem | não se aplica | Tem | Falta | Tem | Falta | não se aplica | não se aplica |
| Capote | Tem | Tem | Tem | Tem | Falta | Fraco | Falta | Fraco | Tem |

O que as capturas mostram:

- **Vitória e derrota são iguais nas oito mesas:** a mesma frase com outro nome, na mesma cor, com o mesmo som (na sinuca, sem som). É a falta mais grave.
- **O empate** é mudo em damas e xadrez, e no Capote soa como ponto.
- **Truco e Capote contam o fim antes da hora:** "Bia venceu" aparece com a última carta ainda no ar.
- **Damas, xadrez e ludo:** o som do fim toca depois do `animated`, quando o hub já pode cobrir a mesa.
- **Ludo:** no fim, `points` toca duas vezes em 0,1 s.
- **Sinuca:** quem venceu aparece no amarelo da vez.
- **Capote:** no empate, "Fim da mão" fica grande e "Empate!", pequeno embaixo.
- **Dominó em duplas:** a 390 de largura, as pedras encostam em "18 na mão".
- **Sua vez:** só uma cor muda, sem transição. Nenhuma mesa toca os últimos segundos.

## Trabalho, em ordem

Cada arquivo tem um dono só; quem precisa de algo no arquivo de outro pede.

### 1. Camada comum

| Quem | Arquivos | Resultado que se confere |
|---|---|---|
| Faísca | `shared/effects.gd`, `tests/effects_tests.gd` | Feito: seis momentos com som, parada sem desenhar |
| Timbre | `shared/sounds.gd`, `sounds/` | Feito: nomes, volumes e prioridades |
| Malabar | `shared/game_table.gd` | `_effects` criado; `apply_result` toca `win`, `loss` ou `tie` depois da última jogada, pelo `_match_seat`; `animated` só depois; `tick` nos últimos 5 s da própria vez. Teste: cada resultado toca um som só |
| Naipe | `shared/card_table.gd` | O aviso de quem venceu espera a última carta parar |

### 2. Por jogo

Três pessoas ao mesmo tempo, cada uma na sua pasta, na ordem da lista.

| Quem | Mesa | Resultado que se confere |
|---|---|---|
| Malabar | `checkers/` | `capture` em cada peça tomada, na cor dela; coroação com `call`; sem `points` no fim |
| Malabar | `chess/` | `capture`; xeque com `call`; empate diz "Empate" com `tie` |
| Malabar | `ludo/` | `capture` na casa; chegada ao centro com `points`, uma vez só; `turn` no quintal de quem joga |
| Naipe | `truco/` | Fim só depois da última vaza; ponto com `points`; pedido com `call` |
| Naipe | `discard/` | Derrota diferente da vitória; o aviso não cobre o descarte; `call` na última carta |
| Naipe | `capote/` | Empate em destaque; quem capotou com `call`; fim da mão com `round` |
| Carambola | `domino/` | Pedras distribuídas do monte; `round` no fim da mão; "18 na mão" livre das pedras |
| Carambola | `pool/` | `turn` fora da faixa dos jogadores; quem venceu em `gold-soft`; o fim começa com as bolas paradas |

Para dar cada mesa por pronta: capturas de vez, vitória, derrota e empate em 390x844, 844x390 e 1280x800; as mesmas com
movimento reduzido; mudo sem nenhum som; nenhum quadro desenhado com a mesa parada.

### 3. Segunda versão dos efeitos

Faísca, em `shared/effects.gd`:

- Feito: a peça, a carta ou a pedra que decidiu salta e pousa (opção `piece`), os losangos saem em duas levas e as palavras
  entram maiores. Continua em 1,1 s e quieta com movimento reduzido.
- Feito: o brasão atrás das palavras.
- Ajustes que as capturas das mesas prontas pedirem.
