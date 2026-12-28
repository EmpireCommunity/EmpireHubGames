# The wooden table (direction A)

For any table: `const Wood := preload("res://shared/wood/wood.gd")`, then `Wood.table(canvas, _visible)` under all,
`Wood.slip` for paper, `Wood.block(canvas, rect, "violet"|"brick"|"tan", down)` for choices, `Wood.FACE` and `Wood.HEAVY`
for type, `Wood.shadow(canvas, rect, high)` under what stands on it. A card table only has to
`extends "res://shared/wood/card_table.gd"`, give `_sheet_box()` and draw its own rules.
A table with a vira (truco, capote) extends `manilha_table.gd` instead: the pile, the deal and the manilha's paper
(`manilha_paper.gd`). Card tables are open: the hub draws the people around the canvas, at `card_table.plate_spot`.

## The pictures

Baked from one 3D scene with one light (upper left). Sizes are in table units, one unit = one CSS pixel of the mock-up at 390x844.
"Density" is picture pixels per unit: draw the picture at 1 / density.

| File | Density | Use |
|---|---|---|
| `table.webp` | 1.347 | One repeat is 760 x 760 units, seamless, grain down the screen. The same scale in every composition. |
| `light.png` | any | Black with alpha, stretched over the whole table, above everything but the texts of a dialogue. The window's falloff. |
| `card.png` | 3 | 9-slice, margin 12 units (36 px). Radius 8. The paper of a face. |
| `figures.png` | 3 | `J Q K`, one bust each, 348 x 356 px at x 0, 352, 704, on paper `#fbf9f3`; the same for the four suits. |
| `suits.png` | - | 4 cells of 192 px, `d s h c`, white: tint it. |
| `paper.png` | 3 | 9-slice, margin 6 units (18 px). Radius 2. |
| `block-*.png` | 3 | 9-slice, margin 14 units (42 px). Radius 9, 52 units high. |
| `shadow-rest.png` | 2 | 9-slice, margin 24 units (48 px), of which 8 lie **outside** the shape. |
| `shadow-lift.png` | 1 | 9-slice, margin 44 units (44 px), of which 28 lie outside. |
| `stamp.png` | 3.7 | 216 px, white: the winner's seal, a crown in a ring, tint it `#a3231b`. |

**Shadow.** Offset right and down: at rest (2, 2) with `shadow-rest`; lifted by `h` units, (0.65 h, 0.61 h) with `shadow-lift`.
A block or a deck of cards is about 9 to 20 units high.

**Colours, already lit** (flat drawing on this table uses these, not the ones of the mock-up's source):
paper `#fbf9f3`, black suits `#352e3d`, red suits `#e03a30`, words `#241a3d`, win `#3d2c7a`, raise `#a3231b`, on a dark block `#f6f0e2`.

**A face**, in fractions of the card (480 x 672): index 800 at 138, centre x 58, baseline 112; small suit 88, centre x 58, baseline 190;
the same turned 180. Pips 104: columns at 240 and 240 +- 84, rows from 126 to 546, turned below the middle. Ace: one suit at 330.
Figure (`figures.png`): panel at (26, 208), 428 x 438, radius 14, with a line of 4 in `#352e3d`; index and small suit only at the top
left; one suit of 150, centre x 380, baseline 170.

**The back**, drawn in code on `card.png`, same fractions: a rounded rectangle inset 30, radius 14, in `#5a469a`; on it lines of 5 in
`#faf6ea` at 45 degrees both ways, every 42, and a dot of radius 5 in the middle of each diamond; outside it a line of 5 in
`#5a469a`, inset 20, radius 20.

**Import:** lossy WebP 0.8 for `table` and `figures`; lossless for the small ones; mipmaps on.
