# @empirehub/rules-pool

Sinuca para o contrato `GameRules` (`docs/specs/002-playable-activity/contracts.md` do EmpireHub). Modos `bola-8`, `bola-9` e `regra-brasileira`. A física (`physics.ts`, `table.ts`) é a mesma nos três e não conhece o modo; cada modo fica em um arquivo de `modes/`.

## Bola 8

[WPA Rules of Play, em vigor desde 2026-10-21](https://wpapool.com/wp-content/uploads/2026/10/WPA-Rules-2026-10-21-211.pdf), capítulos 1 a 4. Consultada em 2026-12-23.

Implementado: saída atrás da linha de saída, mesa aberta, grupos, primeira bola tocada, caçapa indicada na 8, vitória e derrota na 8. As faltas não são as da WPA: são as da regra de bar brasileira, a seguir.

Simplificações em relação à WPA:

| Regra da WPA | Aqui |
|---|---|
| A bola e a caçapa são indicadas em toda tacada, e há "safety" (1.7, 4.6) | Só a caçapa da 8 é indicada |
| Grupo definido pela bola indicada (4.4) | Pela primeira bola do jogador que cai, depois da saída |
| Saída inválida ou com falta: o adversário escolhe entre aceitar a mesa, mandar sair de novo ou ter bola na mão (4.3) | Não há saída inválida; falta na saída dá bola na mão |
| 8 na saída: recolocar ou sair de novo, à escolha (4.3 e) | A 8 volta à marca do fundo; sem falta, quem saiu continua |
| Jogar de trás da linha de saída tem restrições (3.10, 3.11) | Só a posição da branca é limitada |
| Bola "congelada" na tabela não conta como levada à tabela (2.7) | Todo toque conta |
| Bola fora da mesa, toque na bola, tacada dupla e faltas do jogador (3.4 a 3.9) | Não existem na simulação |

Quem sai é o `first` que o servidor passa a `init` (séries); sem ele, o menor `seat`. Vale para os três modos.

### Falta: a regra de bar brasileira

Faltas: a branca não toca em bola nenhuma (`no_contact`), toca primeiro em uma do adversário (`wrong_ball_first`), cai (`scratch`) ou cai uma bola do adversário (`wrong_ball_potted`).

A pena: a menor bola do **adversário de quem fez a falta** sai da mesa (ajuda o adversário, que passa a ter uma a menos) e a vez passa a ele. O evento `removed` diz qual saiu.

1. Tocar primeiro em uma bola própria e não encaçapar nada não é falta: a vez passa e nada sai.
2. Depois da falta a branca fica onde parou; se caiu, volta à área de saída.
3. Se ao adversário só resta a 8, ela fica, e ele recebe a bola na mão.

Onde o dono não disse, a escolha foi a menor que se sustenta, fácil de mudar:

- a. Com a mesa aberta ninguém tem bola: só são falta não tocar em nada e a branca cair (tocar primeiro na 8 não é). Nada sai, e o adversário recebe a bola na mão.
- b. Falta na saída: como em a. Não há exigência de tabela na saída.
- c. Tocar primeiro na 8 tendo bolas próprias é falta, com a mesma pena. A 8 encaçapada antes da hora ou com falta continua valendo derrota.
- d. A bola do adversário encaçapada fica fora **e** sai também a menor das que restam; se só resta a 8, vale a regra 3.
- e. Não levar bola à tabela deixou de ser falta neste modo.
- f. Tempo esgotado é falta com a mesma pena; três seguidas continuam tirando o jogador da mesa.
- g. Uma própria e uma do adversário na mesma tacada: falta; as duas ficam fora, sai também a menor das restantes e a vez passa.

Quando há várias faltas na mesma tacada, sai uma bola só.

Quando uma bola sai, o relógio do próximo só começa depois do tempo que a mesa leva para mostrar isso (`REMOVAL_MS`, 1,3 s), somado ao da tacada.

Pontos em aberto, como o código faz hoje:

- A 8 que cai na mesma tacada da última bola do grupo perde: antes da tacada ela ainda não era a bola da vez.
- Com a mesa aberta e um grupo já todo fora da mesa, a 8 passa a ser alvo: toda tacada exige `calledPocket`, e a 8 encaçapada na caçapa indicada, em tacada legal, vence mesmo sem grupo definido.

## Bola 9

[WPA Rules of Play, em vigor desde 2026-10-21](https://wpapool.com/wp-content/uploads/2026/10/WPA-Rules-2026-10-21-211.pdf), capítulo 5. Consultada em 2026-12-23.

Implementado: losango com a 1 na ponta e a 9 no meio, sobre a marca do fundo; saída atrás da linha de saída; a branca precisa tocar primeiro a menor bola da mesa; vence quem encaçapar a 9 em tacada legal, inclusive na saída ou por combinação; a 9 que cai em tacada com falta volta à marca, as outras ficam fora; toda falta dá bola na mão em qualquer lugar; na saída sem bola encaçapada, quatro bolas precisam tocar tabela; três faltas seguidas perdem.

| Regra da WPA | Aqui |
|---|---|
| "Push out" na tacada seguinte à saída (5.4) | Não existe |
| Três bolas precisam passar da linha de saída (5.3 c, regulamento 16) | Não se aplica |
| Disputa da saída e partidas seguidas (5.1) | `init` cria uma partida; a série é do servidor, que diz quem sai |
| Aviso antes da terceira falta (3.13) | A contagem aparece em `publicView.fouls` |
| Impasse (5.9) | Não existe |

No tempo esgotado a falta conta para as três.

Deixar o tempo acabar em três vezes seguidas tira o jogador da mesa, em qualquer modo (regra do servidor, `forfeit`). Aqui é essa regra que encerra a partida, antes que os três tempos contem como três faltas.

## Regra brasileira

[Regras da Sinuca, CBBS, consolidação de 10.11.2012](https://www.juventus.com.br/wp-content/uploads/2015/09/REGRAS-DA-SINUCA-2012.pdf) (documento da confederação, em cópia hospedada por um clube). Consultada em 2026-12-23.

Sete bolas, em que o número é o valor: 1 vermelha, 2 amarela, 3 verde, 4 marrom, 5 azul, 6 rosa, 7 preta. A de menor valor na mesa é a bola da vez; as outras são as coloridas.

| Momento da visita (`stage`) | Pode tocar primeiro | Errar custa 7 (`legal.punished`) |
|---|---|---|
| Início | qualquer bola | as coloridas |
| Depois de uma colorida | só a bola da vez | nada |
| Depois da bola da vez | qualquer bola (colorida livre) | nada |
| Depois da colorida livre | qualquer bola | as coloridas |

A bola da vez encaçapada no início, depois de uma colorida ou depois da segunda colorida fica fora da mesa. As outras voltam à marca; logo depois da bola da vez, a de valor seguinte conta como colorida e também volta. Toda falta dá 7 pontos ao adversário e a vez; tudo o que caiu na tacada volta à mesa; a bola na mão, só no semicírculo, apenas depois de encaçapar a branca.

Faltas: `scratch` (branca encaçapada), `no_contact`, `wrong_ball_first` (depois de uma colorida, tocar outra que não a da vez), `wrong_ball_potted` (cai uma bola que não foi a primeira tocada), `colour_missed` (colorida com castigo não convertida).

Saída: bola na mão no semicírculo, joga-se a bola 1 e, com falta ou bola encaçapada, ela é repetida sem penalidade (`rebreak`; a mesa não se mexe).

Fim: acabadas as bolas, vence quem tem mais pontos. A partida acaba antes quando a vantagem passa de 46 com a 5 na vez, 27 com a 6 ou 7 com a 7. No empate volta só a 7, com a branca na mão no semicírculo, e um sorteio diz quem joga (desempate).

No desempate não há saída (`rebreak` não se aplica): a 7 encaçapada em tacada legal ou a primeira falta encerra a partida, pelos 7 pontos; errar sem falta passa a vez; no tempo esgotado a vez passa sem pontos. É escolha nossa: o texto do art. 9 não foi conferido.

Simplificações e escolhas em relação à CBBS:

| Regra da CBBS | Aqui |
|---|---|
| A saída é repetida quantas vezes for preciso (art. 2, 3) | Depois de 3 repetições seguidas ela passa ao adversário, sem pontos, para a mesa não travar. É escolha nossa |
| Saída impedida por outras bolas: o adversário pode optar por jogar (art. 2, 3c e 4) | Não existe |
| Recusa: depois de falta ou colorida não convertida, o jogador devolve a vez (art. 4) | Não existe |
| Situação de sinuca e bola livre depois de falta (art. 3) | Não existem |
| Cantar a bola e a caçapa não evidentes | Não se canta |
| Jogar colorida em defesa, faltas do jogador e faltas intencionais | Não existem |
| Desistir da partida | É sair da sala (`forfeit`) |
| As marcas estão no Regulamento dos Esportes do Bilhar, fora deste documento; o texto só descreve a da vermelha e o ponto neutro | Posições abaixo, no padrão do snooker |

No tempo esgotado a vez passa com a branca no semicírculo, sem pontos. A mesa o anuncia como falta (`timeout`), mas ele não dá os 7 pontos ao adversário.

## Mesa (copiar no Godot)

Unidades da mesa: 2000 x 1000, `x` para a direita, `y` para baixo. O bico das tabelas fica nas bordas (`x` = 0 e 2000, `y` = 0 e 1000).

| Item | Valor |
|---|---|
| Raio da bola | 38 |
| Linha de saída | `x` = 500 |
| Marca do fundo (vértice do triângulo) | (1500, 500) |
| Boca das caçapas de canto | 165 (cada ponta da tabela a 116,7 do canto, ao longo da borda) |
| Boca das caçapas do meio | 175 (pontas em `x` = 912,5 e 1087,5) |
| Caçapas, para `calledPocket` | 0 (0,0), 1 (1000,0), 2 (2000,0), 3 (0,1000), 4 (1000,1000), 5 (2000,1000) |

Só na regra brasileira (`y` = 0 é o alto):

| Item | Valor |
|---|---|
| Semicírculo "D" | centro (400, 500), raio 170, do lado de `x` menor |
| Marcas | 1 (1500, 250), 2 (400, 670), 3 (400, 330), 4 (400, 500), 5 (1000, 500), 6 (1500, 500), 7 (1820, 500) |
| Ponto neutro | (230, 500) |

A bola que volta vai para a própria marca; ocupada, para a marca livre de uma bola de valor maior; todas ocupadas, para o ponto neutro. Voltando várias, a de maior valor vai primeiro.

A bola cai quando o centro passa da linha reta entre as duas pontas da caçapa. As pontas rebatem a bola. O desenho da UX (furo de raio 56) pode ficar; o que precisa bater são as pontas das tabelas.

As bocas são um pouco mais largas, em relação à bola, que as da mesa oficial (cerca de 2,0 e 2,25 diâmetros; aqui 2,17 e 2,30). Medido com a mira na bola fantasma, corte até 45 graus e distâncias até 900: mira exata encaçapa 100%; com 0,5 grau de erro, 79% nos cantos e 89% no meio; com 1 grau, 41% e 56%.

## Física

Passo fixo de 5 ms, com o instante exato de cada contato dentro do passo. Unidades por segundo.

| Item | Valor |
|---|---|
| Velocidade da branca com `power` 1 | 5000 |
| Atrito | desaceleração 180 + 0,35 x velocidade; para abaixo de 6 |
| Restituição | bola com bola 0,95; tabela 0,8 |
| Alcance de uma bola sozinha | cerca de 430 (10%), 1700 (25%), 3600 (50%), 6700 (100%) |
| Limites | 20 s de mesa, 1000 contatos, 2200 pontos de trajeto |

Ao atingir um limite, as bolas param onde estão. Saída com força máxima: 3 a 5 s de mesa, no máximo cerca de 7 KB de eventos e 25 ms de CPU na primeira chamada (mediana de 1 ms), na VPS, em 300 saídas. O teto de pontos de trajeto garante menos de 45 KB.

O efeito é simplificado: `spin.y` (seguir ou puxar) age uma vez, no primeiro contato da branca, sem criar energia; `spin.x` desvia a branca nas tabelas, para o lado em que foi batida.

## Intenções

- `{ "type": "shot", "angle", "power", "spin": { "x", "y" }, "calledPocket"? }`: `angle` em radianos a partir de `+x` no sentido de `+y`, de -2π a 2π; `power` maior que 0 e até 1; `spin` dentro do círculo de raio 1.
- `{ "type": "place", "x", "y" }`: com bola na mão, quantas vezes quiser antes da tacada.

## Dados para a mesa

- Evento `shot`: leva `calledPocket` quando a intenção o trouxe.
- Evento `{ "type": "tiebreak", "seat" }`: houve empate na regra brasileira; `seat` é quem foi sorteado para jogar.
- Evento `{ "type": "removed", "seat", "n", "x", "y" }`: a falta da Bola 8 tirou a bola `n`, do dono `seat`, que estava em `x`, `y`. Vem depois do `foul`; a bola já não está em `publicView.balls`.
- `publicView.ended`: como a partida foi decidida. Ausente enquanto ela corre e quando acaba por desistência ou tempo esgotado, que estão em `result.reason`.

| `ended` | Significado |
|---|---|
| `eight_early` | Bola 8: a 8 caiu antes de ser a bola da vez (mesmo que a tacada também tenha falta) |
| `eight_wrong_pocket` | Bola 8: a 8 caiu em caçapa diferente da indicada |
| `eight_with_foul` | Bola 8: a 8 da vez caiu em tacada com falta |
| `third_foul` | Bola 9: terceira falta seguida, cometida em uma tacada |
| `points` | Regra brasileira: com bolas na mesa, a vantagem ficou grande demais para ser alcançada |
| `cleared` | A última bola decidiu: a 8 na caçapa indicada, a 9 encaçapada, a última bola da regra brasileira ou o desempate (pela 7 ou por falta) |

## Prévia e relógio

- `preview(state, seat, raw)`: o que o outro vê enquanto a tacada é preparada, `{ "angle", "power", "spin": { "x", "y" }, "calledPocket"?, "cue"?: { "x", "y" } }`. `power` pode ser 0 (mirando sem puxar o taco). `calledPocket` segue a mesma validação da intenção. `cue` só vale com bola na mão, em um ponto permitido. Só vale para quem está na vez; qualquer outra coisa vira `null`. Não muda o estado.
- `newTurn`: toda tacada é uma vez nova, mesmo para quem continua na mesa, com `delayMs` igual à `durationMs` da tacada (o relógio cheio começa quando as bolas param). No tempo esgotado, `delayMs` 0. Pousar a bola não reinicia o relógio.
