extends Node2D
## One chess piece standing on the wood: a picture of the baked set (pieces.png) and, under every other piece, its
## shadow (piece-shadows.png). `lift` raises it while it moves: the picture goes up, the shadow right and down. The
## captured pieces and the promotion choice draw the same pictures.

const SQUARE := 136.0 # picture pixels to one square
const SIZE := Vector2(160, 272)
const FOOT := Vector2(80, 212) # the middle of the foot in its cell
const SHADE_SIZE := Vector2(136, 102) # piece-shadows.png is at half the resolution
const SHADE_FOOT := Vector2(40, 51)
const ORDER := "kqrbnp" # the columns; white in the first row, black in the second
const SINK := 0.02 # of a square: the foot below the middle
const RISE := 18.0 # table units a piece in hand stands off the wood

# Loaded when the chess table opens (main.gd preloads every table's script).
static var _sheet: Texture2D
static var _shades: Texture2D

var piece := "P": # as in the board: upper case is white
	set(value):
		if value != piece:
			piece = value
			_redraw()
var lift := 0.0: # 0 rests on the board, 1 is held above it
	set(value):
		if value != lift:
			lift = value
			_redraw()
var _shade := Node2D.new()


func _init() -> void:
	# Every shadow lies under every piece: z 0, the pieces above it.
	_shade.z_as_relative = false
	_shade.draw.connect(func() -> void: draw_shade(_shade, Vector2.ZERO, SQUARE, piece, _high()))
	add_child(_shade)


static func load_art() -> void:
	if _sheet == null:
		_sheet = load("res://chess/pieces.png")
		_shades = load("res://chess/piece-shadows.png")


## One step of a flight: up and down again, one arc. `from` is how high it already was when it started.
func hop(t: float, from: float) -> void:
	lift = maxf(from * (1.0 - t), sin(PI * t))


static func scale_for(cell: float) -> Vector2:
	return Vector2.ONE * (cell / SQUARE)


## The shadow of a piece on the square of side `cell` centred on `center`, the piece `high` units off the wood.
static func draw_shade(canvas: CanvasItem, center: Vector2, cell: float, which: String, high := 0.0) -> void:
	var unit := cell / SQUARE
	var at := center + Vector2(0, SINK * cell) - SHADE_FOOT * 2.0 * unit + Vector2(0.65, 0.61) * high
	var source := Rect2(Vector2(SHADE_SIZE.x * ORDER.find(which.to_lower()), 0), SHADE_SIZE)
	canvas.draw_texture_rect_region(_shades, Rect2(at, SHADE_SIZE * 2.0 * unit), source)


static func draw_body(canvas: CanvasItem, center: Vector2, cell: float, which: String, high := 0.0) -> void:
	var unit := cell / SQUARE
	var at := center + Vector2(0, SINK * cell) - FOOT * unit - Vector2(0, 0.42 * high)
	var row := 0.0 if which == which.to_upper() else SIZE.y
	var source := Rect2(Vector2(SIZE.x * ORDER.find(which.to_lower()), row), SIZE)
	canvas.draw_texture_rect_region(_sheet, Rect2(at, SIZE * unit), source)


## Shadow and picture at once, for a piece that is not a node.
static func draw_piece(canvas: CanvasItem, center: Vector2, cell: float, which: String) -> void:
	draw_shade(canvas, center, cell, which)
	draw_body(canvas, center, cell, which)


# The height in this node's own units, which its scale shrinks.
func _high() -> float:
	return lift * RISE / maxf(scale.x, 0.01)


func _redraw() -> void:
	queue_redraw()
	_shade.queue_redraw()


func _draw() -> void:
	draw_body(self, Vector2.ZERO, SQUARE, piece, _high())
