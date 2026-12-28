# @empirehub/rules-domino

Dominó para o contrato `GameRules` (`docs/specs/002-playable-activity/contracts.md` do EmpireHub). Modos `draw` (Compra) e `block` (Bloqueio), de 2 a 4 lugares, uma mão por partida; `duplas`, 4 lugares, até 6 pontos.

Compra e Bloqueio seguem as decisões da seção 9 do contrato: 7 peças (6 na Compra com 3 ou 4), a maior carroça abre, no jogo travado vence quem tem menos pontos na mão, e quem sai é eliminado enquanto os outros continuam. Em todos os modos a visão pública traz `passed`: quem passou e ainda não voltou a jogar.

## Turno, tempo e abandono

- Joga-se em ordem crescente de lugar. Cada vez tem 60 s; esgotado o tempo, é feita a primeira jogada legal ou, sem nenhuma, o passe. Na Compra, antes de passar, compra-se até uma peça servir ou o monte acabar. Três vezes seguidas sem jogar liberam o lugar, o que conta como abandono.
- Na Compra, compra-se uma peça por vez, só quando nada serve, sem perder a vez nem reiniciar o relógio; assim que a peça comprada serve, é ela que se joga.
- A mesa está travada quando ninguém em jogo tem peça que sirva; na Compra, só com o monte vazio.
- Sem nenhuma carroça distribuída, abre a peça de maior soma e, no empate da soma, a de maior número.
- Na Compra e no Bloqueio, as peças de quem sai ficam separadas, viradas para baixo, e não voltam ao monte. Se sobrar um só jogador, ele vence sem que as mãos sejam mostradas.
- Empate na contagem em Compra ou Bloqueio: os lugares empatados empatam, os outros perdem.
- Em Duplas, a mão seguinte começa depois de 5 s (o tempo de ver as mãos, embaralhar e distribuir), com o relógio cheio, mesmo que abra quem fechou a anterior.

## Duplas

Lugares pares contra ímpares (`seat % 2`), 7 peças cada, sem compra.

| Batida (`knock`) | Pontos |
|---|---|
| `simples` | 1 |
| `carroca` (a última peça é uma carroça) | 2 |
| `la_e_lo` (peça simples que serve nas duas pontas, com pontas diferentes) | 3 |
| `cruzada` (carroça que serve nas duas pontas) | 4 |
| Jogo travado: a dupla com menos pontos na mão, somados os dois | 1 |
| Jogo travado empatado | 0 |

- A primeira mão é aberta pela maior carroça (6-6), obrigatoriamente.
- Quem bateu abre a mão seguinte com qualquer peça. Depois de jogo travado, abre o último a jogar da dupla que venceu. Depois de empate, a maior carroça de novo.
- **Quem abandona a partida leva a dupla à derrota**, qualquer que seja o placar, e a dupla adversária vence. O parceiro também perde: assim sair nunca compensa. As mãos não são reveladas.
- No tempo esgotado é feita a primeira jogada legal (ou o passe).

## Fontes

Não achamos regulamento de federação ou confederação de dominó. Usamos regulamentos de competições e um guia, consultados em 2026-12-23:

- [Volta Redonda (RJ), Olimpíada: regras do jogo de dominó](https://www2.voltaredonda.rj.gov.br/olimped/mod/regulamento/Regras%20Jogo%20de%20Domino.pdf): até 6 pontos, batida simples e jogo travado 1, carroça 2, lá e lô 3.
- [FENAFISCO, 9º Torneio Desportivo](https://www.conafisco.org.br/xviiiiconafisco/wp-content/uploads/2022/10/Regulamento-Torneio-Desportivo-Ajustado.pdf): a mesma contagem.
- [Manaus (AM), SEMED: regulamento de dominó](https://www.manaus.am.gov.br/semed/wp-content/uploads/sites/3/2023/02/Regulamento-JISS-Domino.pdf): quem bateu abre a mão seguinte; no jogo travado somam-se os pontos da dupla, e no empate ninguém pontua.
- [Jogos do Rei: regras do dominó](https://www.jogosdorei.com.br/blog/2026/08/14/como-jogar-domino-regras-oficiais-5-minutos/): quem bateu abre; depois de jogo travado, o último a jogar da dupla vencedora.

## Onde as fontes divergem

| Ponto | Aqui | Alternativa |
|---|---|---|
| Cruzada | 4, como no plano do produto | 6 em Volta Redonda e na FENAFISCO |
| Jogo travado empatado | ninguém pontua | perde a dupla que travou (Jogos do Rei) |
| Quem abre a mão seguinte | quem bateu | rodízio no sentido anti-horário (Volta Redonda) |
| Com que peça quem bateu abre | qualquer uma | só uma carroça (Manaus) |
| Saída com 4 ou 5 carroças na mão | joga-se normalmente | novo embaralhamento (Volta Redonda, FENAFISCO, Manaus) |
