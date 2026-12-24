extends Node2D
## The ludo board: printed paper in a walnut frame, lying on the wooden table, turned by whole quarter turns. It does
## not move: the table bakes it into a texture.

const Geometry := preload("res://ludo/geometry.gd")
const Art := preload("res://ludo/art.gd")
const Wood := preload("res://shared/wood/wood.gd")

const CELL_FILL := Color("f3e6c8")
const LINE := Color("8a6a45")
const FRAME_SHADE := Color(0.75, 0.75, 0.75)
const EDGE_SHADE := Color(0.45, 0.42, 0.42)
const RIM := 0.25 # the frame's width, in squares

var visible_area := Rect2():
	set(value):
		if value != visible_area:
			visible_area = value
			queue_redraw()
var origin := Vector2.ZERO
var cell := 0.0
var turns := 0
var _walnut: Texture2D


func _ready() -> void:
	_walnut = load("res://shared/wood/walnut.webp")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func place(at: Vector2, size: float, quarter_turns: int) -> void:
	if at != origin or size != cell or quarter_turns != turns:
		origin = at
		cell = size
		turns = quarter_turns
		queue_redraw()


func _draw() -> void:
	Wood.table(self, visible_area)
	var board := Rect2(origin, Vector2.ONE * cell * Geometry.SIZE)
	var frame := board.grow(cell * RIM)
	var front := Rect2(Vector2(frame.position.x, frame.end.y), Vector2(frame.size.x, maxf(3.0, cell * 0.12)))
	Wood.shadow(self, frame.merge(front), 7.0)
	draw_texture_rect_region(_walnut, front, Rect2(Vector2.ZERO, front.size / cell * 64.0), EDGE_SHADE)
	draw_texture_rect_region(_walnut, frame, Rect2(Vector2.ZERO, frame.size / cell * 64.0), FRAME_SHADE)
	draw_rect(board, CELL_FILL)
	for colour in 4:
		_yard(colour)
		_home(colour)
	for index in Geometry.TRACK_CELLS:
		_track_cell(index)
	_centre()
	draw_rect(board, LINE, false, 1.5)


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
	draw_rect(inner, LINE, false, 1.5)
	# A large pale sign behind the discs that wait there.
	Art.symbol(self, rect.get_center(), cell * 2.0, colour, Color(Art.COLOURS[colour], 0.22))


func _home(colour: int) -> void:
	for pos in range(Geometry.HOME, Geometry.CENTRE):
		var rect := _rect(Geometry.cell(colour, pos))
		draw_rect(rect, Art.COLOURS[colour])
		draw_rect(rect, LINE, false, 1.0)
		Art.symbol(self, rect.get_center(), cell * 0.2, colour, Color(CELL_FILL, 0.8))


func _track_cell(index: int) -> void:
	var rect := _rect(Geometry.track(index))
	var start := index % 13 == 0
	draw_rect(rect, Art.COLOURS[index / 13] if start else CELL_FILL)
	draw_rect(rect, LINE, false, 1.0)
	if start:
		# Where a colour comes out: its sign, and it is safe like the ringed cells.
		Art.symbol(self, rect.get_center(), cell * 0.3, index / 13, CELL_FILL)
	elif Geometry.SAFE.has(index):
		draw_circle(rect.get_center(), cell * 0.32, LINE, false, cell * 0.09, true)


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
