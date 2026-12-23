extends Node2D
## Wooden planks of 80 units, drawn past the safe area to the edges of the canvas.

const Palette := preload("res://domino/palette.gd")
const PLANK := 80.0
const PERIOD := 936.0

var visible_area := Rect2():
	set(value):
		if value != visible_area:
			visible_area = value
			queue_redraw()


func _draw() -> void:
	draw_rect(visible_area, Palette.WOOD)
	var first := floori(visible_area.position.y / PLANK)
	var last := ceili(visible_area.end.y / PLANK)
	for row in range(first, last):
		var y := row * PLANK
		if posmod(row, 2) == 1:
			draw_rect(Rect2(visible_area.position.x, y, visible_area.size.x, PLANK), Palette.WOOD_ALT)
		draw_line(Vector2(visible_area.position.x, y), Vector2(visible_area.end.x, y), Palette.WOOD_JOINT, 2.0)
		var joint := posmod(row * 389, int(PERIOD))
		var x := joint + PERIOD * floorf((visible_area.position.x - PERIOD) / PERIOD)
		while x < visible_area.end.x:
			draw_line(Vector2(x, y), Vector2(x, y + PLANK), Palette.WOOD_JOINT, 2.0)
			var grain := Vector2(x + 340.0, y + 36.0)
			draw_line(grain, grain + Vector2(374, 0), Palette.WOOD_GRAIN, 3.0, true)
			x += PERIOD
