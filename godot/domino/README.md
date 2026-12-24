# The domino pictures

Blank tiles, density 3, lit from the upper left. **Never turn one into the other**: the light would turn with it.

| File | Pixels | Units |
|---|---|---|
| `tile-standing.png` | 156 x 331 | face 52 x 104, then 6.3 of front edge |
| `tile-lying.png` | 312 x 175 | face 104 x 52, then 6.3 of front edge |

The face starts at the top left of the picture: place by it, and let the edge hang below. Draw from the far tile to the near one.
In code, on the face: pips and the middle line in `#352e3d`; pips at 27, 50 and 73 % of the width and at 14, 25 and 36 % of the height of each
half (and 64, 75, 86), radius 9.6 % of the width. The back is the same picture with modulate `#6b57ab`. Shadow: `Wood.shadow`, 9 high at rest.
Pips are sunk: under each, the same circle in `#ffffff` at 70 %, 0.6 units lower and to the right.
Import: lossless, mipmaps. Made for EmpireHub, no third party.
