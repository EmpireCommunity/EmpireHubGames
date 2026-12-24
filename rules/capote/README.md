# @empirehub/rules-capote

Capote para o contrato `GameRules` (`docs/specs/002-playable-activity/contracts.md` e `games.md`, seção 6, do EmpireHub). Cada pessoa diz quantas vazas vai fazer e paga pela diferença, com o baralho do truco. Modo `capote`, de 2 a 6 lugares, 30 s por vez.

- 3 cartas por pessoa em toda mão, mais a vira. Baralho de 40 cartas, ordem e manilha do truco (código de `rules/truco`). O resto do baralho não é guardado.
- Palpite de 0 a 3, ao mesmo tempo e em segredo; os números aparecem quando todos tiverem dito. A soma é livre.
- Quem abre começa a primeira vaza. Qualquer carta pode ser jogada. A carta mais forte leva a vaza e abre a próxima; se a mais forte empatar, ninguém leva e a mesma pessoa abre de novo.
- Depois da terceira vaza, cada um soma a diferença entre o palpite e o que fez. Com 4 erros, capotou e sai. Vence quem sobrar; se todos saírem na mesma mão, vence quem tiver menos erros, e empate em menos erros é empate.
- A pontuação do resultado são os erros: menor é melhor.
- Quem abandona sai e perde; a mão nunca é mostrada, e o palpite e a carta na mesa deixam de valer.
- Tempo esgotado: palpite 0 para quem não disse; na vez de jogar, a carta mais fraca.

## Ajustes

`createRules(ajustes)` muda os valores de `SETTINGS` em `src/rules.ts`: `bidding` (`together`, o padrão, ou `spoken`, um de cada vez e o último não pode fechar a soma em 3), `handSize`, `errorLimit`, `errorsPerTrickMissed`, `timeoutBid`, `minSeats`, `maxSeats` e `turnMs`.

## Privacidade

`publicView` e os eventos levam só a quantidade de cartas; a mão vai apenas em `seatView`. O palpite depende de `bidding`:

- `together` (padrão): antes de todos dizerem, o público vê só quem já disse, e o próprio palpite vai apenas em `seatView`; quando o último diz, todos são revelados juntos.
- `spoken`: cada palpite é público assim que é dito, no `publicView` e no evento, porque é falado na mesa.
