# The ludo pictures

Discs, not pawns: at 390 px and in grey the heads of the pawns could not be told apart, the signs can.

| File | Layout |
|---|---|
| `discs.png` | 4 columns: green square, orange circle, red triangle, blue diamond. One board square = 80 px. Cell 96 x 112, anchor (48, 64): the middle of the foot. |
| `disc-shadow.png` | 72 x 64, at **half** the resolution: draw it twice as large. Anchor (28, 28). |
| `die.png` | 6 columns, the values 1 to 6 on top. Density 3, the die is 60 units. Cell 240 x 296, anchor (120, 186). |
| `die-shadow.png` | 180 x 160, at half the resolution. Anchor (60, 60). |

Anchors go on the middle of the square. All shadows first, then discs from the far row to the near one. Lifted `h` units: up by 0.42 h, the
shadow right and down by (0.65 h, 0.61 h). While the die rolls, change the column and turn it a little; it always rests as baked.
**The board** is printed paper, drawn in code and baked once: paper `#f3e6c8`, lines `#8a6a45`, green `#2c7a55`, orange `#df8a26`, red
`#b5322a`, blue `#2d5da3`, the player's sign in paper on every coloured square, a ring on the safe ones. Frame: `../shared/wood/walnut.webp`.
Import: lossy WebP 0.8, mipmaps. Made for EmpireHub.
