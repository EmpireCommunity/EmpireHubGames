# The checkers pictures

One square = 136 px, the chess projection and light. Board: `../shared/wood/maple.webp` and `walnut.webp`, cut as in `../chess/README.md`.

| File | Layout |
|---|---|
| `men.png` | 4 columns: light man, light king, dark man, dark king. Cell 160 x 176. Anchor (80, 108): the middle of the foot. |
| `men-shadows.png` | 2 columns: man, king (both sides). Cell 104 x 88 at **half** the resolution: draw it twice as large. Anchor (44, 40). |

The anchor goes on the middle of the square, 0.02 square lower. Order: all shadows, then the pieces from the far row to the near one.
A piece lifted `h` units goes up by 0.42 h, its shadow right and down by (0.65 h, 0.61 h).
Two signals: light and dark, and the top, one wide dish or three rings; a king is two men high with a crown in the other wood.
Sets 2 (cream and red) and 3 (white and graphite, gold crown) are `men-2.png`, `men-3.png` and their `men-shadows-`:
same cells and anchors. The person picks one in Ajustes (`settings.pieces.checkers`); the dark side is then "vermelhas"
or "cinza" on their screen.
Import: lossy WebP 0.8, mipmaps. Shapes made for EmpireHub; woods from Poly Haven, CC0 1.0.
