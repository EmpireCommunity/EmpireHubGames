# The chess pictures

One square = 136 px. Baked from one scene, one light from the upper left.

| File | Layout |
|---|---|
| `pieces.png` | 6 columns `K Q R B N P`, 2 rows white and black, cell 160 x 272. Anchor (80, 212): the middle of the foot. |
| `piece-shadows.png` | The same 6 columns, one row for both sides, cell 136 x 102, black with alpha, at **half** the resolution: draw it twice as large. Anchor (40, 51). |
| `../shared/wood/maple.webp`, `walnut.webp` | 512 x 512. A square is a region of 128 x 128 at `((row * 37 + col * 61) % 384, (row * 53 + col * 29) % 384)`. The frame is walnut, modulate 0.75. |

Order: all shadows, then the pieces from the far row to the near one. A piece lifted `h` units goes up by 0.42 h and its shadow right
and down by (0.65 h, 0.61 h). What is touched is the square, never the picture.
Import: lossy WebP 0.8, mipmaps.

Source: [chess_set](https://polyhaven.com/a/chess_set), [white_maple_veneer](https://polyhaven.com/a/white_maple_veneer) and
[natural_walnut_veneer](https://polyhaven.com/a/natural_walnut_veneer), Poly Haven, CC0 1.0, recoloured and lit.
