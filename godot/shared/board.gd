extends Node2D
## The board and what surrounds it (ux.md, "Damas"), for checkers and chess: a wooden frame with thickness, squares set into it and one
## tray for the captured pieces of each side. All drawn in code. The light comes from the top left.

const LIGHT := Color("e3c79f")
const DARK := Color("4c2e1c")
const FRAME := Color("6b4a32")
const FRAME_LIGHT := Color("9a7048")
const FRAME_DARK := Color("4a3222")
const WALL := Color("2b1c11")
const EDGE := Color("3e2a1c")
const CLOTH := Color("3a2761")
const CLOTH_SHADOW := Color("1f142f")
const GOLD := Color("d4af37")
# Widths in squares. The wide composition has no more room than this above and below the squares.
const RIM := 0.3
const FRONT := 0.24
const THICK := 0.09

var visible_area := Rect2():
	set(value):
		if value != visible_area:
			visible_area = value
			queue_redraw()
var origin := Vector2.ZERO
var cell := 0.0
var trays: Array[Rect2] = []
var _rim := RIM # the frame's sides, in squares
var _lamp := GradientTexture2D.new()


func _init() -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 0.96, 1, 0.09), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.3)])
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	_lamp.gradient = gradient
	_lamp.fill = GradientTexture2D.FILL_RADIAL
	_lamp.fill_from = Vector2(0.4, 0.38)
	_lamp.fill_to = Vector2(1.05, 0.95)
	_lamp.width = 128
	_lamp.height = 128


## `rim` is the width of the frame's sides, in squares: thin where the squares need the room.
func place(at: Vector2, size: float, captured: Array[Rect2], rim := RIM) -> void:
	if at != origin or size != cell or captured != trays or rim != _rim:
		_rim = rim
		origin = at
		cell = size
		trays = captured
		queue_redraw()


func _draw() -> void:
	draw_rect(visible_area, CLOTH)
	draw_texture_rect(_lamp, visible_area, false)
	for tray in trays:
		_tray(tray)
	var squares := Rect2(origin, Vector2.ONE * cell * 8.0)
	var side := cell * _rim
	var frame := squares.grow_individual(side, side, side, cell * minf(FRONT, _rim))
	_slab(frame)
	_squares()
	_recess(squares)
	if _rim < 0.2:
		return # no room for the corner studs
	for x: float in [frame.position.x + cell * 0.16, frame.end.x - cell * 0.16]:
		for y: float in [frame.position.y + cell * 0.16, frame.end.y - cell * 0.13]:
			_diamond(Vector2(x, y), cell * 0.075)


## A shallow slot in the cloth: its top and left walls are in shadow, the far lip catches the light.
func _tray(rect: Rect2) -> void:
	var corner := int(minf(rect.size.x, rect.size.y) / 2.0)
	_box(Rect2(rect.position + Vector2(1, 1.5), rect.size), Color(1, 0.94, 1, 0.2), corner)
	_box(Rect2(rect.position - Vector2(1, 1.5), rect.size), Color(0, 0, 0, 0.5), corner)
	_box(rect, CLOTH_SHADOW, corner)


func _slab(frame: Rect2) -> void:
	var corner := cell * 0.2
	var wall := Rect2(frame.position + Vector2(0, cell * THICK), frame.size)
	var box := StyleBoxFlat.new()
	box.bg_color = WALL
	box.set_corner_radius_all(int(corner))
	box.shadow_color = Color(CLOTH_SHADOW, 0.75)
	box.shadow_size = maxi(1, int(cell * 0.22))
	box.shadow_offset = Vector2(cell * 0.08, cell * 0.1)
	draw_style_box(box, wall)

	var outline := _rounded(frame, corner)
	var colours := PackedColorArray()
	for point in outline:
		var t := (point - frame.position) / frame.size
		colours.append(FRAME_LIGHT.lerp(FRAME_DARK, (t.x + t.y) / 2.0))
	draw_polygon(outline, colours)
	for i in 3: # grain
		var at := cell * (0.07 + i * 0.075)
		var grain := Color(WALL, 0.28 - i * 0.05)
		draw_line(Vector2(frame.position.x + corner, frame.position.y + at),
				Vector2(frame.end.x - corner, frame.position.y + at + 1), grain, 1.0, true)
		draw_line(Vector2(frame.position.x + corner, frame.end.y - at),
				Vector2(frame.end.x - corner, frame.end.y - at - 1), grain, 1.0, true)
		draw_line(Vector2(frame.position.x + at, frame.position.y + corner),
				Vector2(frame.position.x + at + 1, frame.end.y - corner), grain, 1.0, true)
		draw_line(Vector2(frame.end.x - at, frame.position.y + corner),
				Vector2(frame.end.x - at - 1, frame.end.y - corner), grain, 1.0, true)
	# The bevel is one line, so that the short segments of a corner do not pile up.
	var bevel := PackedColorArray()
	outline.append(outline[0])
	for point in outline:
		var out := (point - frame.get_center()) / (frame.size / 2.0)
		var facing := clampf(-(out.x + out.y), -1.0, 1.0)
		bevel.append(Color(1, 0.92, 0.8, 0.5 * facing) if facing > 0.0 else Color(0, 0, 0, -0.5 * facing))
	draw_polyline_colors(outline, bevel, cell * 0.045, true)


func _squares() -> void:
	draw_rect(Rect2(origin, Vector2.ONE * cell * 8.0).grow(cell * 0.07), EDGE)
	for row in 8:
		for column in 8:
			# The square at the bottom left of each person is dark, seen from either side.
			var dark := (row + column) % 2 == 1
			var at := origin + Vector2(column, row) * cell
			var far := at + Vector2.ONE * cell
			draw_rect(Rect2(at, Vector2.ONE * cell), DARK if dark else LIGHT)
			var seed_number := row * 8 + column
			for i in 3: # grain, the same on every redraw
				var y := at.y + cell * (0.16 + 0.29 * i + 0.05 * ((seed_number * 7 + i * 3) % 4))
				draw_line(Vector2(at.x + 2.0, y), Vector2(far.x - 2.0, y + ((seed_number + i) % 3 - 1) * 1.5),
						Color(1, 0.86, 0.66, 0.07) if dark else Color(0.45, 0.27, 0.12, 0.11), 1.0, true)
			var lit := Color(1, 0.94, 0.82, 0.16 if dark else 0.55)
			var shade := Color(0, 0, 0, 0.32 if dark else 0.2)
			draw_line(Vector2(at.x, at.y + 0.75), Vector2(far.x, at.y + 0.75), lit, 1.5)
			draw_line(Vector2(at.x + 0.75, at.y), Vector2(at.x + 0.75, far.y), lit, 1.5)
			draw_line(Vector2(at.x, far.y - 0.75), Vector2(far.x, far.y - 0.75), shade, 1.5)
			draw_line(Vector2(far.x - 0.75, at.y), Vector2(far.x - 0.75, far.y), shade, 1.5)


## The squares sit below the frame: it casts on the top and left ones, and the other two edges catch the light.
func _recess(squares: Rect2) -> void:
	var a := squares.position
	var b := Vector2(squares.end.x, a.y)
	var c := squares.end
	var d := Vector2(a.x, squares.end.y)
	var reach := cell * 0.13
	var dark := Color(0, 0, 0, 0.42)
	var clear := Color(0, 0, 0, 0)
	draw_polygon(PackedVector2Array([a, b, b + Vector2(0, reach), a + Vector2(reach, reach)]),
			PackedColorArray([dark, dark, clear, clear]))
	draw_polygon(PackedVector2Array([a, a + Vector2(reach, reach), d + Vector2(reach, 0), d]),
			PackedColorArray([dark, clear, clear, dark]))
	var grow := Vector2.ONE * cell * 0.07
	var lip := Color(1, 0.9, 0.74, 0.45)
	draw_line(d + Vector2(-grow.x, grow.y), c + grow, lip, cell * 0.03, true)
	draw_line(b + Vector2(grow.x, -grow.y), c + grow, lip, cell * 0.03, true)


func _diamond(at: Vector2, size: float) -> void:
	var points := PackedVector2Array([at + Vector2(0, -size), at + Vector2(size, 0), at + Vector2(0, size),
			at + Vector2(-size, 0)])
	draw_colored_polygon(Transform2D(0.0, Vector2(1.0, 1.5)) * points, Color(0, 0, 0, 0.35))
	draw_colored_polygon(points, GOLD)
	draw_line(points[3], points[0], Color(1, 0.96, 0.75, 0.9), 1.0, true)


static func _rounded(rect: Rect2, corner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var centres := [rect.end - Vector2(corner, corner), Vector2(rect.position.x + corner, rect.end.y - corner),
			rect.position + Vector2(corner, corner), Vector2(rect.end.x - corner, rect.position.y + corner)]
	for quarter in 4:
		for step in 7:
			points.append(centres[quarter] + Vector2.from_angle((quarter + step / 6.0) * PI / 2.0) * corner)
	return points


func _box(rect: Rect2, fill: Color, corner: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(corner)
	draw_style_box(box, rect)
