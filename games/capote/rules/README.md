# @empirehub/rules-capote

Capote para o contrato `GameRules` (`docs/specs/002-playable-activity/contracts.md` e `games.md`, seção 6, do EmpireHub). Cada pessoa diz quantas vazas vai fazer e paga pela diferença, com o baralho do truco. Modo `capote`, de 2 a 6 lugares, 30 s por vez. Depois de uma vaza a mesa tem 1,5 s; depois de uma mão, 5 s, para juntar, embaralhar e distribuir.

- 3 cartas por pessoa em toda mão, mais a vira. Baralho de 40 cartas, ordem e manilha do truco (código de `games/truco/rules/`). O resto do baralho não é guardado.
- Palpite de 0 a 3, ao mesmo tempo e em segredo; os números aparecem quando todos tiverem dito. A soma é livre.
- Quem abre começa a primeira vaza. Qualquer carta pode ser jogada. A carta mais forte leva a vaza e abre a próxima; se a mais forte empatar, ninguém leva e a mesma pessoa abre de novo.
- Depois da terceira vaza, cada um soma a diferença entre o palpite e o que fez. Com 4 erros, capotou e sai. Vence quem sobrar; se todos saírem na mesma mão, vence quem tiver menos erros, e empate em menos erros é empate.
- A pontuação do resultado são os erros: menor é melhor.
- Quem abandona sai e perde; a mão nunca é mostrada, e o palpite e a carta na mesa deixam de valer.
- Tempo esgotado: palpite 0 para quem não disse; na vez de jogar, a carta mais fraca (entre duas de mesma força, a primeira distribuída). Três vezes seguidas sem jogar liberam o lugar, o que conta como abandono; um palpite perdido no tempo também conta.
- Quem capotou continua sentado, assistindo, e já está derrotado. Entre os derrotados, a ordem é a dos erros, não a de quem saiu primeiro.
- A abertura passa a cada mão para o lugar seguinte ainda na partida. Se quem abre sair, começa o seguinte; se o líder sair no meio da vaza, a liderança passa a quem jogou a primeira carta que resta, e um empate a mantém com essa pessoa.
- No empate com 3 ou mais, só os que têm menos erros empatam; os outros perdem.
- Com `spoken`, se alguém sair, o palpite dele deixa de valer, a soma pode voltar a 3 e os palpites já ditos não se reabrem.

## Ajustes

`createRules(ajustes)` muda os valores de `SETTINGS` em `src/rules.ts`: `bidding` (`together`, o padrão, ou `spoken`, um de cada vez e o último não pode fechar a soma em 3), `handSize`, `errorLimit`, `errorsPerTrickMissed`, `timeoutBid`, `minSeats`, `maxSeats` e `turnMs`.

## Privacidade

`publicView` e os eventos levam só a quantidade de cartas; a mão vai apenas em `seatView`. O palpite depende de `bidding`:

- `together` (padrão): antes de todos dizerem, o público vê só quem já disse, e o próprio palpite vai apenas em `seatView`; quando o último diz, todos são revelados juntos.
- `spoken`: cada palpite é público assim que é dito, no `publicView` e no evento, porque é falado na mesa.
