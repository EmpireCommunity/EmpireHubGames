# @empirehub/rules-discard

Última Carta (título provisório) para o contrato `GameRules` (`docs/specs/002-playable-activity/games.md`, seção 5, do EmpireHub): o jogo de descarte da família do "oito maluco". Modo `descarte`, de 2 a 4 lugares. `first` começa; sem ele, sorteia-se.

Ganha quem ficar sem cartas. Joga-se uma carta da cor em vigor ou do mesmo valor da de cima, ou um coringa, dizendo a cor. Quem quiser compra uma carta (mesmo podendo jogar) e então joga essa carta ou passa. As mãos e o monte são segredo: cada lugar recebe só a própria mão, por `seatView`, e o evento de compra diz apenas quantas.

## Decisões onde o contrato não diz

- Cartas viradas antes do primeiro número, no começo, voltam para baixo do monte.
- A mão de quem sai é embaralhada antes de ir para baixo do monte, para que a ordem não seja conhecida.
- Depois de `draw2` e `wild4` saem os eventos `draw` (com `forced`) e `skip`.
- A última carta jogada ainda tem efeito, e o que o próximo compra conta nos pontos dele.
- Quando a saída de alguém encerra a partida, não há evento `end`: nenhuma mão é mostrada. Os pontos de quem saiu são as cartas que tinha.
