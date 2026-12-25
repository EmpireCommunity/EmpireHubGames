# Créditos das imagens

## A mesa de madeira (`shared/wood/` e a pasta de cada jogo)

As fontes estão no EmpireAssets, no kit citado; aqui ficam as nossas imagens, menores e já assadas com a luz da mesa.

| Arquivos | Kit no EmpireAssets | Autor e página | Licença |
|---|---|---|---|
| `shared/wood/figures.png` | `2d/cards/thirdparty/english-pattern-diamond-courts` | Dmitry Fomin, Wikimedia Commons, em 2026-12-24: [valete](https://commons.wikimedia.org/wiki/File:English_pattern_jack_of_diamonds.svg), [dama](https://commons.wikimedia.org/wiki/File:English_pattern_queen_of_diamonds.svg) e [rei](https://commons.wikimedia.org/wiki/File:English_pattern_king_of_diamonds.svg) de ouros, do [baralho inglês completo](https://commons.wikimedia.org/wiki/File:English_pattern_playing_cards_deck.svg) | CC0 1.0 |
| `shared/wood/table.webp` | `textures/thirdparty/polyhaven-oak-wood-planks` | Dimitrios Savva, [Poly Haven](https://polyhaven.com/a/oak_wood_planks) | CC0 1.0 |
| `shared/wood/walnut.webp`, damas escuras | `textures/thirdparty/polyhaven-natural-walnut-veneer` | Jenelle van Heerden, [Poly Haven](https://polyhaven.com/a/natural_walnut_veneer) | CC0 1.0 |
| `shared/wood/maple.webp`, damas claras | `textures/thirdparty/polyhaven-white-maple-veneer` | Jenelle van Heerden, [Poly Haven](https://polyhaven.com/a/white_maple_veneer) | CC0 1.0 |
| `chess/pieces.png`, `piece-shadows.png` | `3d/games/thirdparty/polyhaven-chess-set`, com as duas madeiras acima | Riley Queen, [Poly Haven](https://polyhaven.com/a/chess_set) | CC0 1.0 |
| `pool/cloth.webp` | `textures/thirdparty/polyhaven-rough-linen` | colormass (fotografia) e Rico Cilliers (processamento), [Poly Haven](https://polyhaven.com/a/rough_linen) | CC0 1.0 |
| `ludo/pawns.png` (a forma, refeita e alisada) | `3d/games/thirdparty/kaykit-boardgamebits` | Kay Lousberg, [KayKit](https://www.kaylousberg.com) | CC0 1.0 |
| `ludo/pawns-4.png`, `pawns-5.png` e sombras (a forma, redesenhada) | `3d/games/thirdparty/kaykit-boardgamebits` | Kay Lousberg, [KayKit](https://www.kaylousberg.com) | CC0 1.0 |
| `checkers/men-2.png` (a ficha, redesenhada) | `3d/games/thirdparty/kaykit-boardgamebits` | Kay Lousberg, [KayKit](https://www.kaylousberg.com) | CC0 1.0 |
| `ludo/die-film.png` (o movimento, gravado da física do kit) | `godot/cards-dice/thirdparty/dice-3d` | Daniel Lewis (dl-devworks), Dice 3D | CC0 1.0 |
| `domino/black-*.png` (só a face; a borda de baixo é a nossa) | `2d/dominoes/kenney/domino-pack` | [Kenney](https://kenney.nl), Domino Pack | CC0 1.0 |
| `capote/heart.png`, `capote/heart-broken.png` (brancos, tingidos na mesa) | `icons/kenney/board-game-icons` (`suit_hearts`, `suit_hearts_broken`) | [Kenney](https://kenney.nl), Board Game Icons | CC0 1.0 |
| `shared/wood/suits.png` | nenhum: naipes da fonte DejaVu Sans | DejaVu fonts | licença Bitstream Vera |
| Os outros | nenhum: feitos para o EmpireHub | EmpireHub | a do repositório |

O que mudou: nas figuras, as cores (uma por posto: violeta, vermelho, dourado), o corte num busto só e o naipe apagado; nas madeiras,
no pano e no xadrez, a cor e a luz, assadas em imagens.

## As imagens geradas

Feitas para este projeto com o ChatGPT Images (a ferramenta não disse a versão do modelo), em 2026-12-24. Nenhuma vem do
EmpireAssets. Depois de geradas: recorte das margens e, no valete e no rei, manchas soltas pintadas com o tom da própria área.

- `jack.png`, `queen.png`, `king.png`: as figuras das cartas, em quatro cinzas, para o jogo tingir por naipe.
- `victory.png`: o brasão da vitória, atrás das palavras (`shared/effects.gd`).

### Pedidos

As três figuras:

> Create an original transparent game sprite sheet, three separate waist-up playing-card court figures side by side in three
> equal columns with generous empty gutters and no overlap. Left Jack: lean youth, long asymmetric swept cap and narrow
> shoulders. Middle Queen: tall pointed headdress, wide sleeves and high collar. Right King: broad shoulders, squared low
> crown and blocky beard. Same cohesive flat graphic family, four neutral grays only, broad filled planes and thick dark
> outlines, boldly distinct silhouettes readable at 60 pixels wide. Each isolated figure fits a narrow 1:2 portrait canvas. No
> frame, borders, letters, text, suit marks, casino aesthetics or existing deck designs. Actual alpha transparency.

O brasão:

> Create an original square transparent game sprite: a brass crown centered immediately above two matching outward-curving
> laurel branches with simple broad leaves. Orthographic overhead view of a stamped brass ornament, warm matte brass with
> crisp shallow bevels, lighting from upper left and shadows confined within the metal. Compact bold readable silhouette at 60
> pixels wide, ample transparent margins. Actual alpha transparency. No surrounding glow, cast shadow, text, plaque, ribbon or
> frame.
