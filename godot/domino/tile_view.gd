extends Node2D
## One domino drawn in code: long axis vertical, values[0] on top.

const Palette := preload("res://domino/palette.gd")
const BASE := 80.0 # drawn at this short side, then scaled
const PIPS := {
	0: [], 1: [Vector2(0, 0)], 2: [Vector2(-1, -1), Vector2(1, 1)],
	3: [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
	4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
	5: [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
	6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
}

var values: Array = [] # empty: face down
var ring := Color.TRANSPARENT:
	set(value):
		if value != ring:
			ring = value
			queue_redraw()


func _init() -> void:
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		queue_redraw() # the shadow always falls down and right


func set_values(next: Array) -> void:
	if next != values:
		values = next.duplicate()
		queue_redraw()


static func scale_for(width: float) -> Vector2:
	return Vector2.ONE * (width / BASE)


func _draw() -> void:
	var rect := Rect2(-BASE / 2.0, -BASE, BASE, BASE * 2.0)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(12)
	box.anti_aliasing_size = 1.5

	box.bg_color = Palette.SHADOW
	draw_style_box(box, Rect2(rect.position + Vector2(5, 5).rotated(-rotation), rect.size))

	if values.is_empty():
		box.bg_color = Palette.BACK
		box.border_color = Palette.BACK_LINE
		box.set_border_width_all(6)
		draw_style_box(box, rect)
		var mark := PackedVector2Array([Vector2(0, -34), Vector2(23, 0), Vector2(0, 34), Vector2(-23, 0), Vector2(0, -34)])
		draw_polyline(mark, Palette.BACK_MARK, 6.0, true)
	else:
		box.bg_color = Palette.TILE_FACE
		box.border_color = Palette.TILE_EDGE
		box.set_border_width_all(4)
		draw_style_box(box, rect)
		draw_line(Vector2(-28, 0), Vector2(28, 0), Palette.TILE_EDGE, 5.0, true)
		for half in 2:
			var center := Vector2(0, -40.0 if half == 0 else 40.0)
			for pip: Vector2 in PIPS[values[half]]:
				draw_circle(center + pip * 21.0, 8.5, Palette.TILE_INK, true, -1.0, true)

	if ring.a > 0.0:
		var outline := StyleBoxFlat.new()
		outline.draw_center = false
		outline.border_color = ring
		outline.set_border_width_all(7)
		outline.set_corner_radius_all(18)
		draw_style_box(outline, rect.grow(8))
