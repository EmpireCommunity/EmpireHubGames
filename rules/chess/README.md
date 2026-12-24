# @empirehub/rules-chess

Xadrez para o contrato `GameRules` (`docs/specs/002-playable-activity/games.md`, seção 3, do EmpireHub). Modos `xadrez` (10 min por lado) e `xadrez-relampago` (3 min + 2 s), 2 lugares. `first` joga de brancas; sem ele, as cores são sorteadas.

As regras da FIDE, com roque, en passant, promoção, xeque, mate e afogamento. O empate vale na hora, sem ninguém pedir: afogamento, material insuficiente, terceira repetição e 50 lances sem captura nem lance de peão. Sair é abandonar.

Quando o tempo de um lado acaba, o outro vence se ainda puder dar mate por alguma sequência de lances legais; senão é empate. Rei sozinho nunca pode; um cavalo sozinho só se o adversário tiver outra peça além de damas; bispos de uma só cor só se o adversário tiver peão, cavalo ou bispo da outra cor.

## chess.js

Os lances são gerados e aplicados pelo [`chess.js`](https://github.com/jhlywa/chess.js) 1.4.0 (BSD-2-Clause, sem dependências). O estado é JSON puro: a posição em FEN e, para a repetição, as posições desde a última captura ou lance de peão.

A lista de lances usa o gerador interno `_moves` do `chess.js`: o método público `moves({ verbose: true })` leva mais de 20 ms numa posição cheia. Por isso a versão é exata, e um teste compara as duas listas. Atualizar o pacote pede rodar os testes.
