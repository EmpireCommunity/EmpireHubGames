extends Node2D
## The ludo board and the cloth around it, drawn in code and turned by whole quarter turns. It does not move: the
## table bakes it into a texture.

const Geometry := preload("res://ludo/geometry.gd")
const Art := preload("res://ludo/art.gd")

const CLOTH := Color("3a2761")
const FRAME := Color("6b4a32")
const CELL_FILL := Color("f3e7d1")
const LINE := Color("7a5c3e")

var visible_area := Rect2():
	set(value):
		if value != visible_area:
			visible_area = value
			queue_redraw()
var origin := Vector2.ZERO
var cell := 0.0
var turns := 0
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


func place(at: Vector2, size: float, quarter_turns: int) -> void:
	if at != origin or size != cell or quarter_turns != turns:
		origin = at
		cell = size
		turns = quarter_turns
		queue_redraw()


func _draw() -> void:
	draw_rect(visible_area, CLOTH)
	draw_texture_rect(_lamp, visible_area, false)
	var board := Rect2(origin, Vector2.ONE * cell * Geometry.SIZE)
	var box := StyleBoxFlat.new()
	box.bg_color = FRAME
	box.set_corner_radius_all(int(cell * 0.4))
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = maxi(1, int(cell * 0.3))
	box.shadow_offset = Vector2(cell * 0.1, cell * 0.15)
	draw_style_box(box, board.grow(cell * 0.25))
	draw_rect(board, CELL_FILL)
	for colour in 4:
		_yard(colour)
		_home(colour)
	for index in Geometry.TRACK_CELLS:
		_track_cell(index)
	_centre()


func _rect(grid: Vector2i, size := 1) -> Rect2:
	var a := Geometry.turned_point(Vector2(grid), turns)
	var b := Geometry.turned_point(Vector2(grid) + Vector2.ONE * size, turns)
	return Rect2(origin + a.min(b) * cell, (a - b).abs() * cell)


func _point(grid: Vector2) -> Vector2:
	return origin + Geometry.turned_point(grid, turns) * cell


func _yard(colour: int) -> void:
	var rect := _rect(Geometry.yard(colour), 6)
	draw_rect(rect, Art.COLOURS[colour])
	var inner := rect.grow(-cell * 0.55)
	draw_rect(inner, CELL_FILL)
	draw_rect(inner, Art.INK, false, 1.5)
	# A large pale symbol behind the pawns that wait there.
	Art.symbol(self, rect.get_center(), cell * 2.0, colour, Color(Art.COLOURS[colour], 0.22))


func _home(colour: int) -> void:
	for pos in range(Geometry.HOME, Geometry.CENTRE):
		var rect := _rect(Geometry.cell(colour, pos))
		draw_rect(rect, Art.COLOURS[colour])
		draw_rect(rect, LINE, false, 1.0)
		Art.symbol(self, rect.get_center(), cell * 0.2, colour, Color(Art.PAPER, 0.75))


func _track_cell(index: int) -> void:
	var rect := _rect(Geometry.track(index))
	var start := index % 13 == 0
	draw_rect(rect, Art.COLOURS[index / 13] if start else CELL_FILL)
	draw_rect(rect, LINE, false, 1.0)
	if start:
		# Where a colour comes out: its symbol, and it is safe like the starred cells.
		Art.symbol(self, rect.get_center(), cell * 0.3, index / 13, Art.PAPER, Art.INK)
	elif Geometry.SAFE.has(index):
		_star(rect.get_center(), cell * 0.4)


func _star(at: Vector2, size: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.from_angle(TAU * i / 10.0 - PI / 2.0) * size * (1.0 if i % 2 == 0 else 0.45))
	draw_colored_polygon(points, Color("8d7458"))


func _centre() -> void:
	var middle := _point(Vector2(7.5, 7.5))
	for colour in 4:
		var points := PackedVector2Array([
			_point(Geometry.turned_point(Vector2(6, 6), colour)), middle,
			_point(Geometry.turned_point(Vector2(6, 9), colour)),
		])
		draw_colored_polygon(points, Art.COLOURS[colour])
		points.append(points[0])
		draw_polyline(points, CELL_FILL, maxf(1.0, cell * 0.07), true)
