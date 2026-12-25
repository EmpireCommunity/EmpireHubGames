# The ludo pictures

The owner's pick: the classic pawn with one large sign on its head, which tells the colours apart in grey too.

Each person may pick another set in Ajustes (`settings.pieces.ludo`), for their own screen: `pawns-1.png` (flat
piece), `pawns.png` (2, today's and the default), `pawns-3.png`, `pawns-4.png` (tall pawn on a base of the sign's
shape), `pawns-5.png` (rimmed token). All are on the cell of `pawns.png`; 1, 4 and 5 have their own
`pawn-shadow-N.png`.

| File | Layout |
|---|---|
| `pawns.png` | Same 4 columns as the discs. One board square = 80 px. Cell 96 x 128, anchor (48, 92): the middle of the foot. |
| `pawn-shadow.png` | 96 x 72, at **half** the resolution: draw it twice as large. Anchor (28, 24). |
| `discs.png` | 4 columns: green square, orange circle, red triangle, blue diamond. One board square = 80 px. Cell 96 x 112, anchor (48, 64): the middle of the foot. |
| `disc-shadow.png` | 72 x 64, at **half** the resolution: draw it twice as large. Anchor (28, 28). |
| `die.png` | 6 columns, the values 1 to 6 on top. Density 2, the die is 60 units. Cell 160 x 200, anchor (80, 124). |
| `die-film.png` | 10 columns, 8 rows, density 1.5, cell 150 x 156, anchor (75, 97): 14 frames for every face, then 11 for each face 1 to 6. Use it through `die_film.gd`. |
| `die-shadow.png` | 180 x 160, density 1.5. Anchor (60, 60). |

Anchors go on the middle of the square. All shadows first, then discs from the far row to the near one. Lifted `h` units: up by 0.42 h, the
shadow right and down by (0.65 h, 0.61 h). **The throw** is a real one, recorded from the
physics of dice-3d (Daniel Lewis, CC0) and baked, 0.93 s at 30 frames a second. In `die_film.gd`, `paint(canvas, at, face, age, unit)` draws die and shadow; at `LIFE` it rests on `face`. Two throws differ if the table
moves `at` by a few units. Reduced motion: call it without `age`.
**The board** is printed paper, drawn in code and baked once: paper `#f3e6c8`, lines `#8a6a45`, green `#2c7a55`, orange `#df8a26`, red
`#b5322a`, blue `#2d5da3`, the player's sign in paper on every coloured square, a ring on the safe ones. Frame: `../shared/wood/walnut.webp`.
Import: lossy WebP 0.8, mipmaps. Made for EmpireHub.
