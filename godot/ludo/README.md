# The ludo pictures

Discs, not pawns: at 390 px and in grey the heads of the pawns could not be told apart, the signs can.

| File | Layout |
|---|---|
| `discs.png` | 4 columns: green square, orange circle, red triangle, blue diamond. One board square = 80 px. Cell 96 x 112, anchor (48, 64): the middle of the foot. |
| `disc-shadow.png` | 72 x 64, at **half** the resolution: draw it twice as large. Anchor (28, 28). |
| `die.png` | 6 columns, the values 1 to 6 on top. Density 2, the die is 60 units. Cell 160 x 200, anchor (80, 124). |
| `die-roll.png` | 8 columns: the die tumbling to the lower right or the upper right. Density 2. Cell 200 x 228, anchor (100, 156). |
| `die-shadow.png` | 180 x 160, density 1.5. Anchor (60, 60). |

Anchors go on the middle of the square. All shadows first, then discs from the far row to the near one. Lifted `h` units: up by 0.42 h, the
shadow right and down by (0.65 h, 0.61 h). **The throw**, 0.78 s, p from 0 to 1: the way is `1 - (1 - p)^2.2`; the column of `die-roll.png` is `int(way * 13) % 8`; three hops of 46, 20 and
6 units, over p 0 to 0.42, 0.42 to 0.72 and 0.72 to 0.88, each `4 q (1 - q)`; from 0.88 on, the value from `die.png`, at rest. The shadow stays on the
table by the rule above and pales to 0.55 at the top of the first hop. Reduced motion: the value at once.
**The board** is printed paper, drawn in code and baked once: paper `#f3e6c8`, lines `#8a6a45`, green `#2c7a55`, orange `#df8a26`, red
`#b5322a`, blue `#2d5da3`, the player's sign in paper on every coloured square, a ring on the safe ones. Frame: `../shared/wood/walnut.webp`.
Import: lossy WebP 0.8, mipmaps. Made for EmpireHub.
