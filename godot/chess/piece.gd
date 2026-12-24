extends Node2D
## One chess piece, drawn in code: a flat silhouette with a rim and a contact shadow. Six outlines that stay apart
## at the size of a phone square. `lift` raises it above the board while it moves. The captured trays and the
## promotion choice draw the same silhouettes.

const CELL := 100.0 # drawn for a square of this size, then scaled
const RISE := 14.0 # how far a lifted piece goes up
const NEAR := 0.1 # how much larger it looks up there
const SHADOW := Color("1e1210")
# fill, rim, inner line
const LOOKS := {
	true: [Color("f6f1e7"), Color("2b1c11"), Color("2b1c11")],
	false: [Color("2a1f3d"), Color("e4daf7"), Color("e4daf7")],
}
const PLINTH := [Vector2(-30, 40), Vector2(30, 40), Vector2(30, 34), Vector2(24, 28), Vector2(-24, 28), Vector2(-30, 34)]
# Per piece, from the back: polygons, then circles as [centre, radius], then lines.
const SHAPES := {
	"p": {
		"polygons": [
			[Vector2(-18, 28), Vector2(-9, 2), Vector2(9, 2), Vector2(18, 28)],
			[Vector2(-15, 3), Vector2(-15, -3), Vector2(15, -3), Vector2(15, 3)],
		],
		"circles": [[Vector2(0, -15), 13.0]],
	},
	"r": {
		"polygons": [
			[Vector2(-20, 28), Vector2(-16, -12), Vector2(16, -12), Vector2(20, 28)],
			[Vector2(-23, -10), Vector2(-23, -36), Vector2(-14, -36), Vector2(-14, -28), Vector2(-5, -28),
					Vector2(-5, -36), Vector2(5, -36), Vector2(5, -28), Vector2(14, -28), Vector2(14, -36), Vector2(23, -36),
					Vector2(23, -10)],
		],
	},
	"n": {
		"polygons": [
			[Vector2(-20, 28), Vector2(-17, 14), Vector2(-3, 2), Vector2(-4, -6), Vector2(-20, 1), Vector2(-30, -3),
					Vector2(-33, -12), Vector2(-16, -29), Vector2(-9, -33), Vector2(-7, -46), Vector2(3, -35),
					Vector2(16, -28), Vector2(24, -14), Vector2(26, 6), Vector2(22, 28)],
		],
		"circles": [[Vector2(-11, -21), 2.5]],
		"lines": [[Vector2(5, -27), Vector2(13, -18), Vector2(17, -5), Vector2(16, 10)]],
	},
	"b": {
		"polygons": [
			[Vector2(-18, 28), Vector2(-8, 6), Vector2(8, 6), Vector2(18, 28)],
			[Vector2(-15, 8), Vector2(-15, 2), Vector2(15, 2), Vector2(15, 8)],
			[Vector2(-9, 2), Vector2(-15, -9), Vector2(-14, -19), Vector2(-8, -29), Vector2(0, -36), Vector2(8, -29),
					Vector2(14, -19), Vector2(15, -9), Vector2(9, 2)],
		],
		"circles": [[Vector2(0, -41), 5.0]],
		"lines": [[Vector2(11, -24), Vector2(-3, -9)]],
	},
	"q": {
		"polygons": [
			[Vector2(-20, 28), Vector2(-13, 0), Vector2(13, 0), Vector2(20, 28)],
			[Vector2(-17, 2), Vector2(-32, -28), Vector2(-14, -13), Vector2(-16, -36), Vector2(-5, -15),
					Vector2(0, -40), Vector2(5, -15), Vector2(16, -36), Vector2(14, -13), Vector2(32, -28),
					Vector2(17, 2)],
		],
		"circles": [[Vector2(-32, -30), 4.5], [Vector2(-16, -39), 4.5], [Vector2(0, -43), 4.5],
				[Vector2(16, -39), 4.5], [Vector2(32, -30), 4.5]],
	},
	"k": {
		"polygons": [
			[Vector2(-22, 28), Vector2(-16, 4), Vector2(16, 4), Vector2(22, 28)],
			[Vector2(-18, 5), Vector2(-27, -9), Vector2(-22, -20), Vector2(-9, -20), Vector2(0, -12),
					Vector2(9, -20), Vector2(22, -20), Vector2(27, -9), Vector2(18, 5)],
			[Vector2(-4.5, -47), Vector2(4.5, -47), Vector2(4.5, -39), Vector2(13, -39), Vector2(13, -30),
					Vector2(4.5, -30), Vector2(4.5, -14), Vector2(-4.5, -14), Vector2(-4.5, -30), Vector2(-13, -30),
					Vector2(-13, -39), Vector2(-4.5, -39)],
		],
	},
}

var piece := "P": # as in the board: upper case is white
	set(value):
		if value != piece:
			piece = value
			queue_redraw()
var lift := 0.0: # 0 rests on the board, 1 is held above it
	set(value):
		if value != lift:
			lift = value
			queue_redraw()


## One step of a flight: up and down again. `from` is how high it already was when it started.
func hop(t: float, from: float) -> void:
	lift = maxf(from * (1.0 - t), sin(PI * t))


static func scale_for(cell: float) -> Vector2:
	return Vector2.ONE * (cell / CELL)


## A piece on a canvas, `cell` being the size of the square it would stand on.
static func draw_piece(canvas: CanvasItem, center: Vector2, cell: float, which: String, raised := 0.0) -> void:
	var unit := cell / CELL
	_shadow(canvas, center + Vector2(3.0 + 6.0 * raised, 38.0 + 3.0 * raised) * unit, unit, raised)
	var grown := unit * (1.0 + NEAR * raised)
	canvas.draw_set_transform(center - Vector2(0, raised * RISE * unit), 0.0, Vector2.ONE * grown)
	var white := which == which.to_upper()
	var fill: Color = LOOKS[white][0]
	var rim: Color = LOOKS[white][1]
	var shape: Dictionary = SHAPES[which.to_lower()]
	_polygon(canvas, PLINTH, fill, rim)
	for points: Array in shape["polygons"]:
		_polygon(canvas, points, fill, rim)
	var lines: Array = shape.get("lines", [])
	for circle: Array in shape.get("circles", []):
		# The knight's circle is its eye.
		var eye := which.to_lower() == "n"
		canvas.draw_circle(circle[0], circle[1], rim if eye else fill, true, -1.0, true)
		canvas.draw_circle(circle[0], circle[1], rim, false, 3.2, true)
	for line: Array in lines:
		canvas.draw_polyline(PackedVector2Array(line), LOOKS[white][2], 3.6, true)
	canvas.draw_set_transform(Vector2.ZERO)


static func _polygon(canvas: CanvasItem, points: Array, fill: Color, rim: Color) -> void:
	var outline := PackedVector2Array(points)
	canvas.draw_colored_polygon(outline, fill)
	outline.append(outline[0])
	canvas.draw_polyline(outline, rim, 3.2, true)


static func _shadow(canvas: CanvasItem, at: Vector2, unit: float, raised: float) -> void:
	canvas.draw_set_transform(at, 0.0, Vector2(1.0, 0.28) * unit)
	canvas.draw_circle(Vector2.ZERO, 34.0 * (1.0 + 0.1 * raised), Color(SHADOW, 0.45 - 0.17 * raised))
	canvas.draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	draw_piece(self, Vector2.ZERO, CELL, piece, lift)
