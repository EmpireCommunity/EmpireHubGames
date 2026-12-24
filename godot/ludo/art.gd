extends RefCounted
## The four colours and their symbols, so that no one needs to see colour, and the pawn token. Drawn in code.

const COLOURS := [Color("d0453a"), Color("23894f"), Color("e8890c"), Color("2f63c9")]
const SYMBOLS := ["triangle", "square", "circle", "diamond"]
const INK := Color("14101c")
const PAPER := Color("f7f2ea")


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
	if rim.a > 0.0:
		points.append(points[0])
		canvas.draw_polyline(points, rim, maxf(1.0, size * 0.16), true)


## A pawn seen from above: a disc of its colour with its symbol, `radius` across the disc.
static func pawn(canvas: CanvasItem, at: Vector2, radius: float, colour: int) -> void:
	canvas.draw_circle(at + Vector2(radius * 0.12, radius * 0.22), radius, Color(0, 0, 0, 0.35), true, -1.0, true)
	canvas.draw_circle(at, radius, PAPER, true, -1.0, true)
	canvas.draw_circle(at, radius * 0.84, COLOURS[colour], true, -1.0, true)
	canvas.draw_circle(at, radius, INK, false, maxf(1.0, radius * 0.16), true)
	symbol(canvas, at, radius * 0.52, colour, PAPER, INK)
