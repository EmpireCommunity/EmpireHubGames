extends Node2D
## The board and what surrounds it (ux.md, "Damas").

const LIGHT := Color("e3c79f")
const DARK := Color("4c2e1c")
const FRAME := Color("6b4a32")
const EDGE := Color("3e2a1c")
const CLOTH := Color("3a2761")
const CLOTH_SHADOW := Color("1f142f")

var visible_area := Rect2():
	set(value):
		if value != visible_area:
			visible_area = value
			queue_redraw()
var origin := Vector2.ZERO
var cell := 0.0


func place(at: Vector2, size: float) -> void:
	if at != origin or size != cell:
		origin = at
		cell = size
		queue_redraw()


func _draw() -> void:
	draw_rect(visible_area, CLOTH)
	var squares := Rect2(origin, Vector2.ONE * cell * 8.0)
	var frame := squares.grow(cell * 0.34)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(cell * 0.2))
	box.bg_color = CLOTH_SHADOW
	draw_style_box(box, Rect2(frame.position + Vector2(0, cell * 0.09), frame.size))
	box.bg_color = FRAME
	draw_style_box(box, frame)
	draw_rect(squares.grow(cell * 0.085), EDGE)
	for row in 8:
		for column in 8:
			# The square at the bottom left of each person is dark, seen from either side.
			var color := DARK if (row + column) % 2 == 1 else LIGHT
			draw_rect(Rect2(origin + Vector2(column, row) * cell, Vector2.ONE * cell), color)
