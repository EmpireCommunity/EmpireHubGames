# The wooden table, for any game
1. `const Wood := preload("res://shared/wood/wood.gd")`; in `_draw_felt`, `Wood.table(canvas, _visible)`.
2. Words go on paper: `Wood.slip(canvas, rect, angle)`. Choices are blocks: `Wood.block(canvas, rect, "violet", down)`.
3. Type: `_bold.base_font = Wood.FACE` (and `Wood.HEAVY` for the one big word); colours `Wood.INK`, `CHOICE`, `BRICK`.
4. Anything standing on the table casts `Wood.shadow(canvas, rect, high)`. Card faces are the card games' own.
