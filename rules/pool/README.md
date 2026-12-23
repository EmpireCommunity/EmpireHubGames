# @empirehub/rules-pool

Sinuca para o contrato `GameRules` (`docs/specs/002-playable-activity/contracts.md` do EmpireHub). Modo `bola-8`; Bola 9 e regra brasileira vêm depois. A física (`physics.ts`, `table.ts`) não conhece o modo, que fica em `modes/`.

## Fonte das regras

[WPA Rules of Play, em vigor desde 2026-10-21](https://wpapool.com/wp-content/uploads/2026/10/WPA-Rules-2026-10-21-211.pdf), capítulos 1 a 4. Consultada em 2026-12-23.

Implementado: saída atrás da linha de saída, mesa aberta, grupos, primeira bola tocada, tabela depois do contato, branca encaçapada e bola na mão, caçapa indicada na 8, vitória e derrota na 8.

Simplificações em relação à WPA:

| Regra da WPA | Aqui |
|---|---|
| A bola e a caçapa são indicadas em toda tacada, e há "safety" (1.7, 4.6) | Só a caçapa da 8 é indicada |
| Grupo definido pela bola indicada (4.4) | Pela primeira bola do jogador que cai, depois da saída |
| Saída inválida ou com falta: o adversário escolhe entre aceitar a mesa, mandar sair de novo ou ter bola na mão (4.3) | Falta na saída dá bola na mão atrás da linha de saída |
| 8 na saída: recolocar ou sair de novo, à escolha (4.3 e) | A 8 volta à marca do fundo; sem falta, quem saiu continua |
| Jogar de trás da linha de saída tem restrições (3.10, 3.11) | Só a posição da branca é limitada |
| Bola "congelada" na tabela não conta como levada à tabela (2.7) | Todo toque conta |
| Bola fora da mesa, toque na bola, tacada dupla e faltas do jogador (3.4 a 3.9) | Não existem na simulação |

Quem sai é o menor `seat`. No tempo esgotado a vez passa com bola na mão (atrás da linha de saída, se ainda for a saída).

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
