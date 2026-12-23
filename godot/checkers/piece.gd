extends Node2D
## One disc drawn in code, with a crown when it is a king.

const Palette := preload("res://shared/palette.gd")
const CELL := 140.0 # drawn for a square of this size, then scaled
const FACES := {"w": [Color("f4f4f6"), Color("b9b9c6"), Color("dfdfe7")], "b": [Color("9b72de"), Color("5f3d97"), Color("855ec8")]}
const SHADOW := Color("1e1210", 0.55)
const CROWN := [
	Vector2(3, 6.8), Vector2(7.6, 10), Vector2(11, 4.2), Vector2(12, 3.6), Vector2(13, 4.2), Vector2(16.4, 10),
	Vector2(21, 6.8), Vector2(22.5, 7.9), Vector2(20.3, 19), Vector2(3.7, 19), Vector2(1.5, 7.9),
]

var side := "w"
var king := false
var ring := Color.TRANSPARENT


func set_look(next_side: String, next_king: bool, next_ring := Color.TRANSPARENT) -> void:
	if next_side != side or next_king != king or next_ring != ring:
		side = next_side
		king = next_king
		ring = next_ring
		queue_redraw()


static func scale_for(cell: float) -> Vector2:
	return Vector2.ONE * (cell / CELL)


## A flat disc with its drop shadow, also used for the captured piles.
static func draw_disc(canvas: CanvasItem, center: Vector2, radius: float, side_key: String) -> void:
	var face: Array = FACES[side_key]
	canvas.draw_circle(center + Vector2(radius * 0.08, radius * 0.26), radius, SHADOW, true, -1.0, true)
	canvas.draw_circle(center, radius, face[1], true, -1.0, true)
	canvas.draw_circle(center, radius * 0.9, face[0], true, -1.0, true)
	canvas.draw_circle(center, radius * 0.52, face[2], false, radius * 0.13, true)


func _draw() -> void:
	draw_disc(self, Vector2.ZERO, CELL * 0.34, side)
	if king:
		var points := PackedVector2Array()
		for point: Vector2 in CROWN:
			points.append((point - Vector2(12, 12)) * (CELL * 0.0225))
		draw_colored_polygon(points, Color("ffe08a"))
		points.append(points[0])
		draw_polyline(points, Color("1e1210"), CELL * 0.032, true)
	if ring.a > 0.0:
		draw_circle(Vector2.ZERO, CELL * 0.44, ring, false, CELL * 0.085, true)
