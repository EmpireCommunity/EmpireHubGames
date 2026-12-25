# The domino pictures

Blank tiles, density 3, lit from the upper left. **Never turn one into the other**: the light would turn with it.

| File | Pixels | Units |
|---|---|---|
| `tile-standing.png` | 156 x 331 | face 52 x 104, then 6.3 of front edge |
| `tile-lying.png` | 312 x 175 | face 104 x 52, then 6.3 of front edge |

| `pip.png` | 36 x 36 | a sunk pip, 12 x 12, its middle in the middle |
| `line-standing.png`, `line-lying.png` | 120 x 12, 12 x 120 | the groove in the middle, 40 x 4 |

The face starts at the top left of the picture: place by it, and let the edge hang below. Draw from the far tile to the near one.
Pips are a quarter of the tile's width from the middle of their half, both ways, whichever way it lies. They and the groove are lit
too: move them, never turn them. The back is the blank picture with modulate `#6b57ab`. Shadow: `Wood.shadow`, 9 high at rest.
Import: lossless, mipmaps. Made for EmpireHub, no third party.

`black-standing.png`, `black-lying.png` and `black-pip.png` are the black set the hub's settings can choose ("4"): same sizes,
the groove baked in, the face from Kenney's Domino Pack (CC0, `art/CREDITS.md`). They are loaded only when chosen; backs
stay as today's.
