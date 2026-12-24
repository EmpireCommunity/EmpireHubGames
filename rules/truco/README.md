# @empirehub/rules-truco

Truco Paulista para o contrato `GameRules` (`docs/specs/002-playable-activity/contracts.md` e `games.md`, seção 2, do EmpireHub). Modos `paulista` (2 lugares) e `paulista-duplas` (4 lugares, duplas `seat % 2`), 45 s por vez.

- Baralho de 40 cartas (sem 8, 9, 10 e curingas), da mais fraca à mais forte: `4 5 6 7 Q J K A 2 3`. A carta seguinte à virada é a manilha; entre manilhas, ouros, espadas, copas e paus.
- Melhor de três vazas. Truco, seis, nove e doze; quem responde pode aceitar, correr ou aumentar, e nas duplas vale a primeira resposta.
- Mão de onze: joga por 3 ou corre e dá 1; só então os parceiros veem as cartas um do outro. Mão de ferro (11 a 11): ninguém vê as próprias cartas.
- Carta coberta a partir da segunda vaza: não vence nada e nunca é revelada (o estado nem a guarda).
- Partida até 12 pontos. Quem abandona leva o seu lado à derrota.
- Tempo esgotado: joga a carta mais fraca aberta (na mão de ferro, a primeira, qualquer que seja), corre do truco, corre na mão de onze.

## Privacidade

As cartas de cada lugar saem só por `seatView`. A visão pública e os eventos trazem apenas a virada e as cartas jogadas abertas.
