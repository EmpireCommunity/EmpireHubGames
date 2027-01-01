# @empirehub/rules-truco

Truco Paulista para o contrato `GameRules` (`docs/specs/002-playable-activity/contracts.md` e `games.md`, seção 2, do EmpireHub). Modos `paulista` (2 lugares) e `paulista-duplas` (4 lugares, duplas `seat % 2`), 45 s por vez.

- Baralho de 40 cartas (sem 8, 9, 10 e curingas), da mais fraca à mais forte: `4 5 6 7 Q J K A 2 3`. A carta seguinte à virada é a manilha; entre manilhas, ouros, espadas, copas e paus.
- Melhor de três vazas. Vaza empatada: decide a seguinte que não empatar; empate na segunda ou na terceira dá a mão a quem fez a primeira; as três empatadas não dão ponto. Parceiros nunca empatam entre si. Depois de vaza empatada, puxa quem jogou primeiro uma das cartas mais fortes.
- A primeira mão é puxada por quem abre; cada mão seguinte, pelo lugar seguinte, inclusive depois de mão sem ponto.
- Truco, seis, nove e doze; quem responde pode aceitar, correr ou aumentar (no doze, só aceitar ou correr), e nas duplas vale a primeira resposta. Aceito o pedido, joga quem estava na vez; quem corre dá ao outro lado o valor anterior ao pedido (1, se o truco foi recusado). Pode-se pedir mais do que falta para vencer, e o placar para em 12.
- Mão de onze: joga por 3 ou corre e dá 1; só então os parceiros veem as cartas um do outro. Nas duplas, qualquer um dos dois decide, e vale a primeira resposta. Mão de ferro (11 a 11): ninguém vê as próprias cartas.
- Carta coberta a partir da segunda vaza, também para puxar e na mão de ferro: não vence nada e nenhum jogador a vê. Uma vaza só de cartas cobertas empata.
- Mão encerrada (`endedHand`): as três cartas de cada cadeira, quais foram cobertas e a vira da última mão que acabou no jogo (vaza, corrida, mão de onze recusada ou tempo esgotado que a encerra). Nula antes da primeira e depois de desistência. É para quem assiste; não entra em nenhuma visão nem evento.
- Depois de uma mão a mesa segura 5 s, o tempo de recolher, embaralhar e distribuir.
- Partida até 12 pontos. Quem abandona leva o seu lado à derrota.
- Tempo esgotado: joga a carta mais fraca aberta (na mão de ferro, a primeira, qualquer que seja), corre do truco, corre na mão de onze. Três vezes seguidas sem jogar liberam o lugar, o que conta como abandono.

## Privacidade

As cartas de cada lugar saem só por `seatView`. A visão pública e os eventos trazem apenas a virada e as cartas jogadas abertas.
