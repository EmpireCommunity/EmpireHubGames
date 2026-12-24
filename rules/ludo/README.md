# @empirehub/rules-ludo

Ludo para o contrato `GameRules` (`docs/specs/002-playable-activity/contracts.md` e `games.md`, seção 4, do EmpireHub). Modos `ludo` (4 peões no pátio) e `ludo-rapido` (2 peões já na saída), de 2 a 4 lugares, 30 s por vez. O servidor rola o dado.

- Posição do peão: -1 no pátio; 0 a 50 na volta, a partir da própria saída; 51 a 55 na reta final; 56 no centro. A casa da volta é `(13 * cor + pos) % 52`.
- Só o 6 tira um peão do pátio. O centro exige o número exato. Sem lance, a vez passa (mesmo com 6); com um único lance distinto, o servidor o faz.
- Joga de novo com 6, captura ou peão que chega ao centro. O terceiro 6 seguido não é jogado e passa a vez.
- Cair numa casa com peões de outras cores manda todos ao pátio, menos nas casas seguras (0, 8, 13, 21, 26, 34, 39, 47). Não há bloqueio.
- Vence quem levar todos os peões ao centro; a pontuação é o número de peões no centro.
- Quem abandona tem os peões retirados; os outros seguem, e o último que ficar vence.
- Tempo esgotado: rola o dado, ou move o peão mais adiantado entre os que podem andar.
- Os 30 s valem para rolar e, quando há escolha, outros 30 s (mais a animação) para mover o peão. Três vezes seguidas sem jogar liberam o lugar, o que conta como abandono.
- Joga-se em ordem crescente de lugar. As cores seguem essa ordem; com dois jogadores são a 0 e a 2, frente a frente.
- A própria saída é casa segura: entrar nela não captura, e peões de outras cores podem dividi-la.
- Captura ou chegada ao centro sem um 6 dá nova rolagem, mas não conta para os três seis, e a contagem recomeça.
- Os peões que quem saiu já tinha no centro continuam na pontuação. Não há empate: há sempre um único vencedor, também quando todos os outros saem.
