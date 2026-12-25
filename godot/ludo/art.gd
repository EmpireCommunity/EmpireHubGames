extends RefCounted
## The four colours and their symbols, so that no one needs to see colour, drawn in code on the board.

const Wood := preload("res://shared/wood/wood.gd")

const COLOURS := [Color("b5322a"), Color("2c7a55"), Color("df8a26"), Color("2d5da3")]
const SYMBOLS := ["triangle", "square", "circle", "diamond"]
const INK := Color("14101c")


## A colour's symbol, `size` from its middle to its edge.
static func symbol(canvas: CanvasItem, at: Vector2, size: float, colour: int, fill: Color, rim := Color.TRANSPARENT) -> void:
	var points := PackedVector2Array()
	match SYMBOLS[colour]:
		"triangle":
			points = PackedVector2Array([Vector2(0, -1.15), Vector2(1.05, 0.7), Vector2(-1.05, 0.7)])
		"square":
			points = PackedVector2Array([Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0.8, 0.8), Vector2(-0.8, 0.8)])
		"circle":
			for i in 24:
				points.append(Vector2.from_angle(TAU * i / 24.0) * 0.95)
		"diamond":
			points = PackedVector2Array([Vector2(0, -1.2), Vector2(0.85, 0), Vector2(0, 1.2), Vector2(-0.85, 0)])
	for i in points.size():
		points[i] = at + points[i] * size
	canvas.draw_colored_polygon(points, fill)
	if rim.a == 0.0:
		var closed := points.duplicate()
		closed.append(closed[0])
		Wood.feather(canvas, closed, at, fill, Wood.pixel(canvas))
	if rim.a > 0.0:
		points.append(points[0])
		canvas.draw_polyline(points, rim, maxf(1.0, size * 0.16), true)
