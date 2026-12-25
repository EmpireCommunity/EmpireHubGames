# @empirehub/rules-discard

Duno - Last Card para o contrato `GameRules` (`docs/specs/002-playable-activity/games.md`, seção 5, do EmpireHub): o jogo de descarte da família do "oito maluco". Modo `descarte`, de 2 a 4 lugares. `first` começa; sem ele, sorteia-se.

Ganha quem ficar sem cartas. Joga-se uma carta da cor em vigor ou do mesmo valor da de cima, ou um coringa, dizendo a cor. Quem quiser compra uma carta (mesmo podendo jogar) e então joga essa carta ou passa. As mãos e o monte são segredo: cada lugar recebe só a própria mão, por `seatView`, e o evento de compra diz apenas quantas.

## Decisões onde o contrato não diz

- Cartas viradas antes do primeiro número, no começo, voltam para baixo do monte.
- A mão de quem sai é embaralhada antes de ir para baixo do monte, para que a ordem não seja conhecida.
- Depois de `draw2` e `wild4` saem os eventos `draw` (com `forced`) e `skip`.
- A última carta jogada ainda tem efeito, e o que o próximo compra conta nos pontos dele.
- Quando a saída de alguém encerra a partida, não há evento `end`: nenhuma mão é mostrada. Os pontos de quem saiu são as cartas que tinha.
- Quem comprou uma carta continua com o mesmo relógio de 45 s.
- **Nada para comprar** (monte vazio e nenhum descarte além da carta de cima), por escolha nossa: não se compra, e só passa quem não tem carta que sirva. Quando todos os que estão na partida passam em seguida, ela termina com motivo `blocked`: vence quem tiver menos cartas; no empate, quem tiver menos pontos na mão (número vale o próprio valor; `skip`, `reverse` e `draw2`, 20; `wild` e `wild4`, 50); persistindo, os empatados empatam e os outros perdem. Uma jogada, uma compra ou a saída de alguém recomeça a contagem.
- `draw2` e `wild4` maiores que o que resta compram o que houver, e o próximo perde a vez do mesmo jeito. Não se empilham nem se contestam, e o `wild4` pode ser jogado sempre.
- A inversão com dois lugares ainda na partida (também depois de saídas) faz o outro perder a vez.
- O último que ficar na partida vence, com motivo `forfeit`.
- Tempo esgotado: compra uma carta e passa, sem jogá-la; se já tinha comprado, só passa. Sem nada para comprar, passa se nenhuma carta servir; senão joga a primeira carta de cor que sirva, na ordem da mão, ou o coringa, dizendo a cor que mais tem (no empate, a de menor número; sem cartas de cor, a 0). Três vezes seguidas sem jogar liberam o lugar, o que conta como abandono.
- `score` é o número de cartas na mão no fim, e menos é melhor; quem saiu fica com as que tinha ao sair.
