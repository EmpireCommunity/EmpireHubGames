extends Node2D
## The wooden board of chess and checkers: maple and walnut squares in a walnut frame, lying on the table under the one
## window (upper left). The pictures are in res://shared/wood.

const Wood := preload("res://shared/wood/wood.gd")

const TILE := 128.0 # picture pixels to one square
const FRAME_SHADE := Color(0.75, 0.75, 0.75)
const EDGE_SHADE := Color(0.45, 0.42, 0.42)
const THICK := 0.07 # squares
const LIT := Color(1, 0.95, 0.85, 0.35)
const SHADE := Color(0.08, 0.04, 0.02, 0.45)

var visible_area := Rect2(): # what is on screen, for the table under the board
	set(value):
		if value != visible_area:
			visible_area = value
			queue_redraw()
var origin := Vector2.ZERO
var cell := 0.0
var _rim := 0.0 # the frame's width, in squares
var _maple: Texture2D
var _walnut: Texture2D


func _ready() -> void:
	# Loaded when the table opens (main.gd preloads every table's script).
	_maple = load("res://shared/wood/maple.webp")
	_walnut = load("res://shared/wood/walnut.webp")
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func place(at: Vector2, size: float, rim: float) -> void:
	if at != origin or size != cell or rim != _rim:
		origin = at
		cell = size
		_rim = rim
		queue_redraw()


## The frame's outer edge, for what lies beside the board.
func frame() -> Rect2:
	return Rect2(origin, Vector2.ONE * cell * 8.0).grow(cell * _rim)


func _draw() -> void:
	Wood.table(self, visible_area)
	if cell <= 0.0:
		return
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var squares := Rect2(origin, Vector2.ONE * cell * 8.0)
	var outer := frame()
	# The board has thickness: its front face shows under the frame, away from the window.
	var front := Rect2(outer.position + Vector2(0, outer.size.y), Vector2(outer.size.x, maxf(3.0, cell * THICK)))
	Wood.shadow(self, outer.merge(front), 7.0)
	draw_texture_rect_region(_walnut, front, Rect2(Vector2.ZERO, front.size / cell * TILE), EDGE_SHADE)
	draw_texture_rect_region(_walnut, outer, Rect2(Vector2.ZERO, outer.size / cell * TILE), FRAME_SHADE)
	_bevel(outer, LIT, SHADE, 1.5)
	for row in 8:
		for column in 8:
			# The square at the bottom left of each person is dark, seen from either side.
			var dark := (row + column) % 2 == 1
			var cut := Vector2((row * 37 + column * 61) % 384, (row * 53 + column * 29) % 384)
			draw_texture_rect_region(_walnut if dark else _maple,
					Rect2(origin + Vector2(column, row) * cell, Vector2.ONE * cell), Rect2(cut, Vector2.ONE * TILE))
	_bevel(squares.grow(0.75), SHADE, LIT, 1.5) # the squares are set into the frame


func _bevel(rect: Rect2, top_left: Color, bottom_right: Color, width: float) -> void:
	var a := rect.position
	var b := Vector2(rect.end.x, a.y)
	var c := rect.end
	var d := Vector2(a.x, rect.end.y)
	draw_line(a, b, top_left, width)
	draw_line(a, d, top_left, width)
	draw_line(b, c, bottom_right, width)
	draw_line(d, c, bottom_right, width)
