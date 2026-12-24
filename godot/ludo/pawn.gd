extends Node2D
## One piece on the ludo board: the classic pawn with its colour's sign on the head (pawns.png) and, under every other
## pawn, its shadow. Drawn with a radius of RADIUS and scaled to the room it has; `lift` raises it while it moves.

const SQUARE := 80.0 # picture pixels to one board square
const SIZE := Vector2(96, 128)
const FOOT := Vector2(48, 92)
const SHADE_SIZE := Vector2(96, 72) # pawn-shadow.png is at half the resolution
const SHADE_FOOT := Vector2(28, 24)
const COLUMN := [2, 0, 1, 3] # pawns.png: green, orange, red, blue; here by the game's colour
const RADIUS := 41.6 # of a disc alone on a square, which is what the table's radius of 0.52 square means
const RISE := 16.0 # table units a disc on its way stands off the board

# Loaded when the ludo table opens (main.gd preloads every table's script).
static var _sheet: Texture2D
static var _shade_art: Texture2D

var colour := 0:
	set(value):
		if value != colour:
			colour = value
			queue_redraw()
var lift := 0.0:
	set(value):
		if value != lift:
			lift = value
			_redraw()
var _shade := Node2D.new()


func _init() -> void:
	# Every shadow lies under every disc: z 0, the discs above it.
	_shade.z_as_relative = false
	_shade.draw.connect(func() -> void: draw_shade(_shade, Vector2.ZERO, SQUARE, _high()))
	add_child(_shade)


static func load_art() -> void:
	if _sheet == null:
		_sheet = load("res://ludo/pawns.png")
		_shade_art = load("res://ludo/pawn-shadow.png")


## One step of a flight: up and down again.
func hop(t: float) -> void:
	lift = sin(PI * t)


## The shadow of a disc on a square of side `square` centred on `center`.
static func draw_shade(canvas: CanvasItem, center: Vector2, square: float, high := 0.0) -> void:
	var unit := square / SQUARE
	canvas.draw_texture_rect(_shade_art,
			Rect2(center - SHADE_FOOT * 2.0 * unit + Vector2(0.65, 0.61) * high, SHADE_SIZE * 2.0 * unit), false)


static func draw_body(canvas: CanvasItem, center: Vector2, square: float, which: int, high := 0.0) -> void:
	var unit := square / SQUARE
	var source := Rect2(Vector2(SIZE.x * COLUMN[which], 0), SIZE)
	canvas.draw_texture_rect_region(_sheet, Rect2(center - FOOT * unit - Vector2(0, 0.42 * high), SIZE * unit), source)


func _high() -> float:
	return lift * RISE / maxf(scale.x, 0.01)


func _redraw() -> void:
	queue_redraw()
	_shade.queue_redraw()


func _draw() -> void:
	draw_body(self, Vector2.ZERO, SQUARE, colour, _high())
