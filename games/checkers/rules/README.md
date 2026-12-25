# @empirehub/rules-checkers

Regras de damas 8x8 para o contrato `GameRules` (`docs/specs/002-playable-activity/contracts.md` do EmpireHub).

## Fonte das regras

[IDF Official Rules of the game in draughts-64](https://idf64.org/wp-content/uploads/2016/09/Official-Rules-of-the-game.pdf), com as diferenças da variante brasileira no artigo 4.16. Consultada em 2026-12-23.

| Regra | Artigo |
|---|---|
| Captura obrigatória, para trás também; dama voadora | 4.1 a 4.6 |
| Peças capturadas saem só ao fim do lance; não se salta a mesma peça duas vezes | 4.8, 4.11 |
| Lei da maioria, sem preferência entre dama e pedra | 4.16.1 |
| Pedra que só passa pela última fileira durante a captura não é promovida | 4.16.2 |
| Vitória: adversário sem peças ou sem lance | 6.1 |
| Empate por três repetições | 7.2.3 |
| Empate: três damas ou mais contra uma, 15 lances | 7.2.4 |
| Empate: 15 lances só de damas, sem captura | 7.2.5 |
| Empate: material igual há 30 lances (4 ou 5 peças) ou 60 (6 ou 7), com damas dos dois lados | 7.2.6 |
| Empate: três peças contra uma dama na grande diagonal, 5 lances | 7.2.7 |
| Empate: uma dama, duas damas ou dama e pedra contra uma dama, 5 lances | 7.2.8 |

O lance que empata a partida traz, depois do evento `move`, o evento `{ "type": "draw", "reason" }`:

| `reason` | Artigo |
|---|---|
| `repetition` | 7.2.3 |
| `king_moves` | 7.2.5 |
| `material` | 7.2.6 |
| `endgame` (contra uma dama sozinha) | 7.2.4, 7.2.7 e 7.2.8 |

Um "lance" da regra é um de cada jogador. Ficam de fora o empate por acordo (7.2.1; não há intenção para isso no contrato), o julgamento de árbitro (7.2.2) e o 7.2.9, que só vale para relógio sem acréscimo.

Textos brasileiros secundários divergem da IDF (20 lances de damas em vez de 15; preferência por capturar a dama); o pacote segue a IDF.

## Modos

| `mode` | Regras | Relógio |
|---|---|---|
| `brasileira` | as acima | 90 s por lance; no tempo esgotado joga o primeiro lance legal |
| `relampago` | as mesmas | 3 min mais 2 s por lance; tempo esgotado perde |
| `perde-ganha` | mesmos lances; vence quem ficar sem peças ou sem lance | como na `brasileira` |

- O lance jogado no tempo esgotado é o da casa de origem de menor número; para a mesma peça, segue a ordem fixa das diagonais. Três vezes seguidas sem jogar liberam o lugar, o que conta como abandono.
- Os limites por material (7.2.4, 7.2.6 e 7.2.8) contam desde a última captura ou coroação, e não desde que o material ou o final aparece; no 7.2.6, lances de pedra não reiniciam a contagem. O 7.2.5 conta desde a última captura ou lance de pedra; o 7.2.7, enquanto a dama sozinha se mantém na grande diagonal.
- O empate vale assim que o limite é atingido, mesmo que o adversário tenha uma captura a fazer.
- No `relampago`, quem deixa o tempo acabar perde mesmo que o adversário não pudesse vencer (o 7.2.9 fica de fora).
- Em série, quem começa de brancas é alternado, e três empates a encerram.

`perde-ganha` não tem regra oficial. Os empates 7.2.4, 7.2.7 e 7.2.8 não valem nele, porque tratam de não conseguir vencer, o contrário do objetivo.

## Formato

- Casas de 0 a 63: `linha * 8 + coluna`, com a1 = 0, h1 = 7 e h8 = 63.
- `board`: 64 caracteres; `.` vazia, `w`/`b` pedra, `W`/`B` dama.
- Quem joga de brancas, que começam, é o `first` que o servidor passa a `init` (séries); sem ele, o menor `seat`.
- Intenção: `{ "type": "move", "path": [origem, ...casas de parada] }`. `legalIntents` devolve só caminhos completos; uma mesma captura pode ter mais de um caminho.
