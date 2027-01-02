# Changelog

## [Unreleased]

### Added

- Manifest checker (`tools/manifest`): accepts `schema = 2` with `status = example` only (refusing other statuses as not yet supported), validates folder name against `platform` and mode player bounds, checks unique `id` across both schemas, allows planned games with only `game.ini` (and optional `cover.webp`/`rules/`/`[how_to_play]`/`[mode.*]` details as in `velha`), allows `adult = true` only under `status = example`, keeps Discord IDs as text, and sanitizes error messages.
- `.gitleaks.toml`: extends default rules and allowlists only `discord-client-id` on whole `creator_discord_id` and `access_discord_ids` lines inside `games/*/game.ini`.
- 31 planned game folders (`schema = 2`, `status = example`) with only `game.ini`, shown as coming soon in the hub.
- Truco: who watches sees everybody's cards when a hand ends, also the covered ones and those of who ran (needs the Hub update that shows them). The rules answer the ended hand in `endedHand`.

### Changed

- `velha`: moved from `games/velha` to `games/game-tabletop-tic_tac_toe-2-2` (id stays `velha`), updated to `schema = 2`, `active = true`, `status = example`, `platform = tabletop`, `genre = strategy`, bilingual names/descriptions, keeping its rules, scene, modes and steps.

- Dominó: real bone-domino recordings on a wooden table (by the project's owner) replace `pass_5` with nine pass takes (`knock.domino`: two in the pack, seven in `sounds-extra/`) and add extra takes beside the current ones in `sounds-extra/`: 11 for `tile`, 8 for `double`, 10 for `deal.domino`, 8 for `draw.domino`, and 12 for `shuffle` (`CREDITS.md` updated).

## [1.0.0-beta.1] - 2026-12-28

### Added

- Dominó pelo teclado, em partida individual e de duplas: as pedras com jogada, as duas pontas, o monte, "Passar" e a folha do resultado. Enter faz o mesmo que o toque, e a marca do foco nunca salta sozinha para outra jogada.
- Teclado no truco, no Duno e na capote: setas passam pelas cartas, pelo monte e pelos botões; Enter faz o que o toque faz. Depois de a oferta mudar o primeiro Enter só mostra o foco, e numa pergunta ele espera uma seta.

### Changed

- Dominó: a mesa ficou aberta, sem nomes, contagens, placar e a vez, que passaram para as placas do hub (pede o hub que as desenha); a corrente ficou com o meio todo e maior. A cada mão as 28 pedras são embaralhadas de face para baixo no meio e distribuídas uma a uma, e o monte da Compra mostra uma pedra por pedra que sobrou. Com movimento reduzido nada voa. Quem assiste não vê mais as costas das pedras no pé da mesa.
- Dominó: quem passou (`passed`) é público em todos os modos, para a placa do hub dizer; antes só no Bloqueio. Em Duplas, o tempo entre duas mãos passa de 2 s para 5 s, para ver as mãos, embaralhar e distribuir.
- Capote: o baralho ganhou o som das duas cortadas ao ser embaralhado, em três gravações (Kenney, CC0).
- Capote: a mesa ficou aberta, só com as cartas, o papel da manilha e os blocos do palpite; nomes, palpites, vazas, vidas e a vez passaram para as placas do hub (pede o hub que as desenha).
- Truco: a mesa ficou aberta como a da capote (nomes, pontos, valor da mão, vazas, vez e relógio nas placas do hub), e a cada mão as 40 cartas voltam ao monte, são embaralhadas e distribuídas antes de virar a vira. A mesa passa a ter 5 s depois de uma mão (eram 4).
- Duno: a mesa ficou aberta (nomes, número de cartas e a vez nas placas do hub). A partida começa com as 108 cartas embaralhadas e distribuídas à vista; o monte tem a altura do que resta; quando acaba, o descarte volta a ele e é embaralhado à vista, com "Embaralhou" (a mesa passa a ter 1,3 s para isso).
- Capote, truco e Duno: a primeira distribuição da partida também é vista (pede o hub que anime a primeira vista).
- Capote: há um monte na mesa. A cada mão as 40 cartas voltam para ele, são embaralhadas no meio e distribuídas uma a uma para todos, antes de virar a vira; o monte baixa conforme as cartas saem. Com movimento reduzido nada voa e o monte já aparece como ficou. O embaralhar dura 0,9 s, e o papel da manilha só diz a nova quando a vira mostra a face. A mesa passa a ter 5 s depois de uma mão (eram 4).

- Sons: parte das gravações de bola rolando, saída, coroar, embaralhar, carroça e capturas nas damas saiu do pacote para `sounds-extra/` e chega depois que a mesa aparece; até lá toca a que ficou no pacote. O `index.pck` ficou 106 KB menor.
- Segunda rodada de sons escolhidos: tacada fraca, bolas se tocando (leve e forte) e mais duas caçapas na sinuca; embaralhar a cada mão, mais três pedras na distribuição e as duas batidas de quem passa a vez no dominó. Os de fora são CC0, com o crédito em `godot/sounds/CREDITS.md`.
- Sons: um som com várias gravações passa a tocar uma ao acaso, sem repetir a anterior, e já aceita gravações por força (fraca, média, forte) e por tipo de jogada ou direção.
- Sons escolhidos para as mesas: tacada forte, tabela, caçapa, bola rolando na caçapa e saída na sinuca; distribuir, comprar, jogar pedra e carroça no dominó; mover, capturar, captura em sequência e coroar nas damas. São gravações próprias.
- Capote: vidas em corações, feitas e apostadas num sinal (falta, certo e passou se distinguem pela forma), a ordem das cartas numa faixa e a mão ordenada da mais fraca para a mais forte.
- Capote: cada mudança fica marcada por um instante; com movimento reduzido a última vaza não some antes de ser lida.

### Fixed

- Nomes que apareciam como quadrados nas mesas: letras estilizadas (matemáticas, de largura inteira, circuladas, versaletes e sobrescritas) viram letras comuns, nomes em grego, cirílico e hebraico são desenhados, e o que nenhuma fonte desenha (emoji, chinês, árabe) sai. Sem nada legível, o nome é "Jogador N"; dois nomes iguais ganham o número do lugar. Os jogos da comunidade continuam recebendo o nome como o hub envia.
- Ao trocar de jogo, a mesa removida e seus efeitos deixam de responder ao redimensionamento da janela.

- Dominó: Esc volta à pedra selecionada por toque ou clique. Depois de comprar uma pedra que não encaixa, Enter mostra o foco e o próximo Enter compra de novo.

- Duno: a marca do teclado no monte deixa a contagem de cartas legível.
- Capote: a marca do teclado nos palpites deixa a instrução legível em telas estreitas.

- Fim de partida no computador: o papel do resultado não passa de 400 px de largura, fica perto do meio e assim atrás da janela do hub. No celular nada muda.

- Pool: a ball that drops during a long frame is still heard, and a key later than any shot is ignored.
- Bordas serrilhadas em coisas inclinadas (fichas de papel, cartas, cartas viradas na mesa, taco, sinais do Ludo).
- Sinuca: o taco de quem joga em seguida só aparece depois que a bola tirada pela falta saiu da mesa.

### Fixed

- Pool: a tap while the shot rolls no longer ends the film, for anyone.
- Movimento reduzido: no Ludo a marca do último lance fica até o próximo; nas damas as casas da captura em sequência são marcadas; no xadrez a torre do roque também.

### Fixed

- Tables: four steps arriving at once no longer make the table catch up and drop the film on screen.
- Pool: with reduced motion the shot still rolls from the strike to rest, instead of the table jumping to the end.
- Pool: one bad key, ball or length in a shot no longer throws the whole film away; what is sound plays.
- The tables no longer ask for the engine's page icon, which the Hub's policy refused on every one of them.
- Pool: a phone turned sideways no longer reads the keyboard hint "(tecla B)".
- Sem o traço cinza ao lado dos nomes nos quartos do Ludo (e de outras fichas e botões baixos).
- Xadrez e damas com o celular deitado ou no computador: a linha do modo quebra em vez de sair da ficha.
- Damas: ao arrastar, a casa sob o dedo acende quando soltar ali joga, como no xadrez.
- Xadrez no celular em pé: as peças capturadas ao pé do tabuleiro não cobrem mais a moldura.
- Xadrez e damas: a casa recusada diz o motivo (xeque, captura obrigatória), e a captura de duas ou mais peças diz quantas.
- Jogo web: `entry` só pode ser `index.js`, o único que a página do Hub carrega.
- O CI também confere os tipos das regras, com o rigor do Hub (`pnpm run typecheck`).
- `games/velha/rules` passa no typecheck e no lint estritos do Hub.

### Changed

- Pool, Bola 8: the Brazilian bar rule for fouls. A foul takes the lowest ball of the opponent off the table (new `removed` event) instead of giving the cue ball in hand; no rail and a soft break are no longer fouls.
- Jogo web: a entrada é um script (`entry = index.js`) e a pasta `web/` não leva página `.html`; o Hub gera a do jogo.

### Added

- Pool, Bola 8: the table says which ball a foul took off, and the ball leaves after the shot has come to rest (it fades with reduced motion).
- Domino: a black set of tiles, chosen in the hub's settings on each screen; it changes at once, mid-match too.
- Xadrez pelo teclado, com promoção e roque; em xeque a tecla também ouve o motivo.
- Damas pelo teclado, captura passo a passo; num turno de captura obrigatória a tecla também ouve o motivo.
- Ludo pelo teclado: setas escolhem entre o que o servidor oferece, Enter ou espaço joga, Esc desiste; Tab sai do jogo. Um toque esconde a marca do foco.
- Peças à escolha em cada tela (`settings.pieces`): peões do Ludo e damas; nas damas o lado escuro leva o nome da cor.
- A Godot game that is not one of ours is checked and packed by a CI job of its own (`tools/godot`), with `games/velha` as
  the example, inactive. Our own pack is checked to hold only our folders.
- `tools/manifest`: o formato `game.ini` e o validador de um jogo (`validate.ts`).
- `games/<id>/game.ini`, capa e telas dos oito jogos, e `.github/CODEOWNERS`.
- Workflow `Game manifests`: valida cada jogo e roda os testes das regras neste repositório.

### Changed

- Capa do ludo: o tabuleiro inteiro, no centro.
- As regras passam de `rules/<id>/` para `games/<id>/rules/`.

### Removed

- `EmpireGamesDevelopment/`, `gamelist.ini` e `gamelist-project.md`, vazios ou sem uso.

### Fixed

- Truco in pairs: the four cards of a trick lie apart, so that none hides another.
- Card tables: a call that is up when the phone turns goes to its new place, and upright the raise no longer hides the right player's card.
- Ludo with four: a tap anywhere on a pawn picks it, the count over a shared square is readable, and the sheet says
  when a pawn is to be chosen.
- Domino pairs on a phone: the three names spread over the width and are lettered smaller before they are cut, and
  each team's names stand on two lines.
- Ludo: who is not rolling no longer sees a pawn under the board where the die goes; it read as an extra piece.
- Card tables: a refused tap on a card still moving only flashes it, so that it comes to rest in its place.
- No table cuts the move still on screen: what comes meanwhile waits for it, the turn and the clock included, and an
  early tap on a board shakes the piece.
- Ludo: who is not rolling no longer sees a pawn under the board where the die goes; it read as an extra piece.
- Chess: the four choices of a promotion stand on violet blocks for white, so that pale pieces can be told apart.
- Pool: a fast answer no longer cuts the shot being shown; the next one waits for the balls to rest.
- Truco on the wood: moves wait for the new hand to be face up, the TRUCO! paper keeps off the score slips, and the
  wide sheet and score have room for the three answers and the names.
- Card tables: a tap on a card that no move takes (too early, out of turn, a card that does not fit) shakes it
  instead of doing nothing.
- Card games: the end's words no longer cover Duno's winner row, capote's call stays off the last trick, and truco
  leaves out the plate that lies under a call.
- Pool on a phone: with the controls gone the table takes the middle. Domino: the turn line and the sentence stay
  clear of the raised tiles.
- Ludo: the pawns that arrived stay inside their own colour's triangle, and the board keeps a margin on a phone.
- Chess and checkers on a phone: the words under the board no longer touch the tray of captured pieces.

### Fixed

- Pool: the other seat's held cue ball is seen also when moved by keys; a fallen cue ball is heard; no points pop on the
  match's last shot; reduced motion rings what dropped; only your own call is yellow; the ball-in-hand ring stops pulsing;
  a match lost by a foul in Regra brasileira says the foul; the turn line no longer crosses the players' strip.
- Pool: after a rematch, a shot no longer replays the win or loss of the match before.
- Pool on dense screens: the small-canvas panel and the 44 px touch areas are counted in the page's pixels, so the strip's
  names no longer lie over the balls on a phone lying down.
- Tab leaves the game: the engine kept every key, so the focus was trapped inside its frame.

### Fixed

- The end banner shrinks before it cuts the winner's name, so a name of a dozen letters is whole on a phone.
- The 13 px floor of table text counts the page's pixels: on a dense phone screen it was about a third of that.

### Fixed

- Checkers, chess and ludo say how the match ended while the end effect runs, not after it; the end plays one sound, also
  with motion off; a long sentence beside the ludo board takes up to three lines; a ludo target that would capture is
  crossed; the draw reasons read as in the hub.

### Added

- Art made for the project (`godot/art`): jack, queen and king for the cards, and the emblem of the win.
- Light quality, when the hub asks for it (`settings`, `quality: "light"`): at most 1.5 canvas pixels for each one of the
  page, and no lamp or flying diamonds in the win.
- Ludo: the last move stays marked (where it left and the pawn that made it), the table says who rolls again and why,
  who captured whom, the only move played for you and who left, and a pawn that cannot move answers a tap.

### Fixed

- Ludo: the die no longer shows a number the person about to play did not roll; the turn and winner outline shows on the
  yellow yard; pawns are larger on a phone; yellow pawns are nearer orange, apart from the turn's yellow; a refused move
  shakes the pawn, not the die; the board no longer turns when your chair is freed at the end.

### Changed

- Duno: what cannot be played is dimmed on your turn, the plate of who plays is framed and names have more room.
- Capote with six on a phone: the trick's cards are a quarter wider, no plate is framed while all bid at once, and
  your hand rises higher on your turn.
- Pool under a finger: dragging anywhere turns the line round the cue ball (a tap still points), lifting the finger
  moves nothing, a held arrow keeps turning, and the turn outline waits for the balls to rest.
- Ludo on the wooden table: a printed board in a walnut frame, the classic pawns with a sign on the head, a die that
  rolls onto the server's face, every word on paper and the shared end.
- Chess and checkers on the wooden table: maple and walnut boards, baked pieces, the taken ones beside the board, paper
  slips and the shared end.
- Capote is laid on the wooden table, with paper plates, painted bid blocks and the trick gathered into the deck.
- A table's scripts and pictures load when it opens, not with the first screen: `ready` comes about 2 s sooner on a
  slowed processor, and the first opening of a table shows "Preparando a mesa" while it loads.
- Pool on the wooden table: walnut rail, linen cloth, maple cue, every word on paper, the arrows on painted blocks,
  and the end on the paper thrown once the balls stop.
- Domino on the wooden table: round ivory tiles with sunk pips, lit from the upper left, every word on paper, the way out on a painted
  block, and at the end the last tile is slapped down and the paper thrown over the chain.
- The wooden table lives in `godot/shared/wood/` (code and pictures), so that any game can ask for it.
- Truco is laid on a wooden table (direction A): paper, painted blocks, its own card faces and busts, and the end on
  a paper thrown over the last trick.
- A table's scripts and pictures load when it opens, not with the first screen: `ready` comes about 2 s sooner on a
  slowed processor, and the first opening of a table shows "Preparando a mesa" while it loads.
- Card games: the card that decided a match hops with the win; a blocked Duno match shows its hands before the end.
- Card games: jack, queen and king are drawn figures, tinted by suit, in place of the hat, tiara and crown.
- Duno - Last Card: at the end every hand is shown where yours was, the winner first and marked, and the table's own
  banner gives way to the shared effect, so a loss no longer looks like a win first. Sol is more orange, apart from
  the yellow of the turn.
- Chess: whoever plays has their name on the yellow plate, the colour of your pieces is said when a board opens, a move
  waiting for the server keeps its squares marked, the square under a dragged piece lights up, lost pieces are drawn
  larger, offers and the ending wait for the move to land, and "Seu rei está em xeque" answers a piece that cannot move.
- Chess: a stalemate rings the king that has no move; a check sounds as a call and a mate only as the end.

### Added

- Checkers says on the board why a match was drawn, that a capture is mandatory when a blocked piece is tapped, and which
  pieces are yours when a new board opens. Whoever plays has their name on the yellow plate; the last five seconds of
  your turn on a clock are heard and beat.

### Changed

- Checkers: the ending says why ("Fim das peças", "Sem jogada", "Empate" and its rule), an empty tray says what it
  counts, offers wait for the opponent's move to land, and a move waiting for the server keeps its squares marked.

### Fixed

- A chair freed as the match ends no longer shows the next person's clock under the name that played, nor turns the
  checkers board round.
- "Cadeira" instead of "Lugar" for a seat with no name, on the shared text.

### Changed

- Pool: the table says whose turn it is and how to shoot (also on a phone), why the match ended, the tie decider and
  what dropped when nothing moves; the called pocket is seen by everyone. A shot can be taken whole by keyboard (pocket
  1 to 6, spin on W A S D, ball in hand with B). Respotted balls fade in, the kitchen is shaded, a dropped ball rings
  its pocket, and a refused or pocket-less shot says so.
- Domino: the table says whose turn it is ("Sua vez", "Vez de …", what to do when nothing fits), who won and why a tap
  did nothing; a watcher sees the name of the bottom seat. The result says who went out or why the table closed, shows
  the tiles and pips left in every mode, waits for the last tile and closes with a tap. New hands are dealt in motion,
  the pairs' points rise at their score, a phone uses its height, and the back of a tile no longer reads as a card.
- Inter (700, Latin and Latin Extended) is the font of every table, with digits of one width; Godot's own font stays
  behind it for what it lacks. The smallest text on a table is 13 px.

### Fixed

- Duno - Last Card: a match that ends with no winner shows its hands; "Nada para comprar: passe" when the pile is
  dry; a refused card goes back down; the winning card keeps flying; the choice of colour no longer covers the
  hand; with two players there is no direction to announce.
- Capote: who won is told once the last card is at rest and marked on the plates, someone who left reads "saiu"
  and not "capotou", the errors of a hand show on every plate, and the cards of the trick are bigger.
- Truco: the winner is told once the last card is at rest, in the words of pairs when there are pairs, and stays
  marked on the table; the iron hand plays the card that was tapped; a watcher reads who took each trick.
- Card tables: the felt is a smooth light, a name of one word is cut instead of broken in two, and a free seat is
  "Cadeira".
- Pool: the end of a match (effect, sound and `animated`) waits for the last shot to stop; the winner is no longer
  celebrated before the ball drops.
- Chess: the last move shows on the light squares too, in violet.
- The end of a match has one effect and one sound on every table (win, loss or tie, by your own outcome), after the
  last move is at rest; a snapshot of a match already over shows none. Chess, checkers and ludo lose their own chime.

### Added

- `DESIGN.md`: the visual and sound language of the eight tables, and `godot/shared/effects.gd` with the effects they
  share: your turn, capture, points, win, loss and draw, the win with the piece that decided it. No table calls it yet.
- Checkers: the move that draws a match says which rule did it, in a `draw` event (`repetition`, `king_moves`,
  `material` or `endgame`).
- Pool rules: the called pocket in the preview and in the shot event, a `tiebreak` event, and `ended` in the view
  to say how the match was decided.
- One family of table sounds for the eight games: new names for dealing, card, piece, last seconds, call,
  refused, button, end of round, win, loss and tie, levelled per file, with priorities when all voices are busy.
- Capote table (`godot/capote`), 2 to 6 seats: bids of 0 to 3, the trick in the middle, each seat's tricks against its
  bid and its errors, and the word at the end of a hand and of who is out.
- Capote rules (`rules/capote`): bid your tricks and pay the difference, with the truco deck, 2 to 6 seats, with a
  recorded match for the development page. `rules/truco` now exports its deck and card order.

### Changed

- Cards slap the wood and calls land as paper; card, deal and draw sounds now start with the movement.
- Dice are heard as they are thrown, not a moment later.

- Duno: with nothing left to draw or shuffle, a card that fits must be played, and a whole round of passes ends the
  match (`blocked`): fewest cards, then fewest points in hand, else a tie (our choice).
- Captures and points no longer sound like casino chips.
- The discard game has its name, "Duno - Last Card", in place of the working title.
- Chess and checkers on a narrow canvas: a thin frame and squares of 44 px on a 360 px phone.
- Truco and the discard game: a long name in a side plate takes two lines.

### Fixed

- Dominoes: who leaves is no longer listed as having passed.
- Dominoes in Duplas: the next hand starts with a full clock, also when whoever closed the last one opens it.
- Pool, Regra brasileira: the black of a tie is no longer judged as a break; its first legal pot or the first foul
  ends the match.
- Truco and capote: after a rematch, or in a series, the winner of the last match no longer stays on the table
  hiding whose turn it is.
- Pool and truco say who won when the match ends.
- No text on any table is under 12 px, the winner's name is no longer cut beside empty room, and the line that names them
  stays clear of the board.
- Domino names are cut only when the row or the plate has no room; the shot arrows of pool take a 44 px finger.
- Every table keeps the names and "Você" of who played when a match is over, also when the freed chair already went to
  whoever was waiting; the winner is no longer named after a newcomer.
- Chess: a draw on time says why, that there were no pieces left to mate with.

### Added

- Checkers: each player's name at their end of the board; at the end the table says how it ended and who won, with a
  sound.
- Chess: each player's name by their clock, yellow for whoever plays; at the end the table says how it ended and who
  won, resignation and time included, with a sound.
- Ludo: at the end the table says who won, marks their yard and plays a sound; a passed turn is heard.
- Truco table (`godot/truco`), 1 x 1 and duplas: hand, vira and manilha, tricks, the value of the hand, the raise calls,
  the eleven and iron hands and covered cards, in three compositions (upright, square and wide frames).
- Cards drawn in code for truco and the discard game (`godot/shared/cards.gd`, `card_view.gd`): French faces with a large
  index and suits told apart by shape, the back, and the discard faces with leaf, drop, sun and flame. No image file.
- Discard table (`godot/discard`, Duno - Last Card), 2 to 4 seats: the hand in rows however long it grows, the
  colour in play and the direction, the colour choice for a wild, drawing and passing, the last card call and every hand
  shown at the end. Drawn in code.
- Chess table (`godot/chess`), for Xadrez and Relâmpago: pieces drawn in code, the board turned to whoever plays black,
  legal squares, the last move, the king in check, the pieces each side lost, a choice of piece on promotion, castling and
  en passant animated, and both bank clocks at their ends of the board.
- Rules of the discard game (`rules/discard`, Duno - Last Card), with a recorded match for the table.
- Chess rules (`rules/chess`): `xadrez` and `xadrez-relampago`, with recorded matches for the table on the development
  page, which now also replays a whole match.
- Ludo table (`godot/ludo`), for Ludo and Ludo rápido: the board turned so that yours is the bottom left yard, pawns told
  apart by symbol as well as colour, pawns sharing a cell side by side, safe cells starred, the pawns that can move and
  where they would land marked, and a die that rolls in under a second. Drawn in code; the die's sound is from EmpireAssets.
- Truco Paulista rules (`rules/truco`), 1 x 1 and duplas, with a recorded match for the table.
- Ludo rules (`rules/ludo`), `ludo` and `ludo-rapido`, with a recorded match for the table.
- The web build carries `index.wasm.br` (Brotli 11): the hub server sends the engine at about 6.8 MB.

### Fixed

- Discard: the end of a match reports how long it takes to watch, so the next game of a series and the update notice
  wait for it; the hands are up before the hub's result window, also after a wild4, and stay on the final board; a play
  that says several things no longer costs the next one their time.
- Chess and checkers: the clock of a seat nobody holds, as after a resignation, shows a dash instead of "! 0:00".
- Pool: on a phone lying down, in the hub's frame, the panel's text is at least 12 px: the foul and each player's
  strip take the height the table leaves free. The table and the controls stay where they were.
- Pool: balls come to rest with their number upright; turned around, a 6 read as a 9.
- Dominoes, Bloqueio: the "passou" tag survives a reload. The public view now says who passed and has not played since,
  and the table reads it there.
- The tables are cheap to draw again: boards and table tops are drawn once into a texture, each domino face once per turn
  and size, and no frame is drawn while nothing changes (`low_processor_mode`). The pool magnifier no longer keeps the
  table rendering while closed.

### Added

- Checkers: Relâmpago shows both clocks at their ends of the board, with a warning in the last 20 s, and Perde-ganha
  how many pieces each side has left to lose, each under the mode's name and rule.
- Dominoes, Bloqueio: "sem monte" where the pile would be, and who passed stays marked until they play.
- Pool, Regra brasileira: the colours that are a foul if missed carry a warning mark, on the table and in the strip,
  before the shot.
- Rules: `init` takes an optional `first`, the seat that opens a game of a series: white in checkers, the break in pool.
  Dominoes keeps choosing by the tiles. A `first` that is not seated is refused.
- Pool, Bola 9 and Regra brasileira: each player's fouls or points by name, every ball in order with the next one marked,
  a ring round that ball on the table, and the D lit while the cue ball is placed.
- Pool, every mode: who fouled and why, until the next shot.
- Table sounds (Kenney, CC0, from EmpireAssets; `godot/sounds/CREDITS.md`) at the hub's `sfxVolume`, and the pool's
  calls: the shot is heard from the server's track, with balls meeting, rails and pockets.
- Table sounds on checkers and dominoes: a piece or tile is heard as it lands, then captures as they reach the tray,
  the crown, a draw, a pass and a hand's points.
- Dominoes table: tiles drawn as slabs with bevels, sunken pips, a brass pin and contact shadows, lit from the top left, that
  lift while dragged or played; a wooden table with relief, a rim and a rack under the hand, and the boneyard as a pile.
  Drawn in code, with no image files.
- Checkers table: a wooden frame with relief and thickness, squares set into it, pieces with height and contact shadows lit
  from the top left, a piece that lifts while it moves, kings as two stacked discs with a crown, and a tray for each side's
  captured pieces that is always on screen. Drawn in code and one shader, with no image files.
- Dominoes table for Duplas: chips with names, partner across, each pair's score and the end of a hand with who went
  out, the points and the hands by pair. Seats now follow ux.md section 5 (next player on the right) in every mode.
- Dominoes table, all modes: every other seat's chip carries the player's name; the hand's closing tile is seen before
  the next hand, and its result stays for 6 s or until tapped.
- CI fails when `index.pck` passes 2 MiB or the compressed web download passes 12 MiB, and shows both sizes.
- Pool table: a strip with the pocketed balls, each player's group and what is left to pot, or the open table.
- Pool table: balls drawn as lit spheres that roll with their number and stripe, contact shadows, relief on the wood,
  cushions and pockets, and a cue with a shadow and height. Drawn in code and one shader, with no image files.
- Pool table: the other player sees the aim being taken (`preview` of the bridge, at most 5 a second, only on change).
- Godot skills for the agents, copied from hibi/godot-claude-kit at a fixed commit (`.claude/skills/README.md`), and LF line
  endings on every system.
- `@empirehub/rules-pool` 0.3.0: `preview()` for the live aim of the seat to act, and a new turn on every shot and
  timeout, so that each shot gets the full clock.
- Dominoes table in Godot, driven only by the hub bridge: bridge client, scene loader, chain that folds at the table
  edge, hand, draw, pass, spectator view, round-end reveal, wide and tall layouts, reduced motion.
- Checkers table in Godot for the three modes: board turned towards the person, movable pieces, capture paths chosen
  square by square, captured piles, promotion, animated moves. The export workflow now runs the headless tests.
- Pool table in Godot for Bola 8: aim by drag with a guide to the ghost ball, fine adjustment, power bar, spin,
  called pocket, ball in hand, magnifier on small screens and playback of the server's tracks. Ball looks and the
  status line are data, ready for Bola 9 and the Brazilian rule.
- Development page (`godot/dev/`) that plays the hub side of the bridge with recorded messages, outside the export.
- `@empirehub/rules-pool` 0.2.0: the `bola-9` mode after the WPA rules and the `regra-brasileira` mode after the CBBS rules.
- `@empirehub/rules-domino` 0.2.0: the `duplas` mode, two against two to 6 points, with a README citing its sources.
- `@empirehub/rules-pool` 0.1.0 in `rules/pool/`: pool with the `bola-8` mode after the WPA rules, and the server side shot simulation with tracks.
- `@empirehub/rules-checkers` 0.1.0 in `rules/checkers/`: Brazilian draughts after the IDF rules, with the `brasileira`, `relampago` and `perde-ganha` modes, the official draw counters and repetition.
- `@empirehub/rules-domino` 0.1.0 in `rules/domino/`: dominoes rules with the Compra (`draw`) and Bloqueio (`block`) modes for 2 to 4 seats, including blocked rounds, leavers and timeouts.
- Godot 4.8 project in `godot/` with an empty scene and a CI job that exports it for the web, and a secret scan job.

### Fixed

- Pool: a tap anywhere inside the ring drawn round a pocket calls it, instead of turning the cue.
