extends Node2D
## One piece on the ludo board: the classic pawn with its colour's sign on the head, or the piece of another chosen set, and,
## under every other one, its shadow. Drawn with a radius of RADIUS and scaled to the room it has; `lift` raises it while it moves.

const SQUARE := 80.0 # picture pixels to one board square
# The sets a person may choose, by the numbers of the pictures in Ajustes. Each has a sheet (green, orange, red,
# blue), its shadow at half the resolution, the cell and the foot of both, and how far the head stands over the foot,
# in radii.
const SETS := {
	"1": {"art": "res://ludo/discs.png", "size": Vector2(96, 112), "foot": Vector2(48, 64), "head": 0.0,
			"shade": "res://ludo/disc-shadow.png", "shade_size": Vector2(72, 64), "shade_foot": Vector2(28, 28)},
	"2": {"art": "res://ludo/pawns.png", "size": Vector2(96, 128), "foot": Vector2(48, 92), "head": 1.6,
			"shade": "res://ludo/pawn-shadow.png", "shade_size": Vector2(96, 72), "shade_foot": Vector2(28, 24)},
	"3": {"art": "res://ludo/pawns-3.png", "size": Vector2(96, 128), "foot": Vector2(48, 92), "head": 1.6,
			"shade": "res://ludo/pawn-shadow.png", "shade_size": Vector2(96, 72), "shade_foot": Vector2(28, 24)},
}
const DEFAULT := "2"
const COLUMN := [2, 0, 1, 3] # the sheet's green, orange, red, blue; here by the game's colour
const RADIUS := 41.6 # of a disc alone on a square, which is what the table's radius of 0.52 square means
const RISE := 16.0 # table units a disc on its way stands off the board

# Only the chosen set is held. Loaded when the ludo table opens (main.gd preloads every table's script).
static var _chosen := ""
static var _look: Dictionary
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
			redraw()
var _shade := Node2D.new()


func _init() -> void:
	# Every shadow lies under every disc: z 0, the discs above it.
	_shade.z_as_relative = false
	_shade.draw.connect(func() -> void: draw_shade(_shade, Vector2.ZERO, SQUARE, _high()))
	add_child(_shade)


static func load_art() -> void:
	if _chosen.is_empty():
		use(DEFAULT)


## Takes a set; an unknown one means today's. True when what is drawn changed.
static func use(id: String) -> bool:
	var next := id if SETS.has(id) else DEFAULT
	if next == _chosen:
		return false
	_chosen = next
	_look = SETS[next]
	_sheet = load(_look["art"])
	_shade_art = load(_look["shade"])
	return true


## How far the head stands over the foot, in radii.
static func head() -> float:
	return _look["head"]


## One step of a flight: up and down again.
func hop(t: float) -> void:
	lift = sin(PI * t)


## The shadow of a disc on a square of side `square` centred on `center`.
static func draw_shade(canvas: CanvasItem, center: Vector2, square: float, high := 0.0) -> void:
	var unit := square / SQUARE
	canvas.draw_texture_rect(_shade_art, Rect2(center - _look["shade_foot"] * 2.0 * unit + Vector2(0.65, 0.61) * high,
			_look["shade_size"] * 2.0 * unit), false)


static func draw_body(canvas: CanvasItem, center: Vector2, square: float, which: int, high := 0.0) -> void:
	var unit := square / SQUARE
	var size: Vector2 = _look["size"]
	canvas.draw_texture_rect_region(_sheet, Rect2(center - _look["foot"] * unit - Vector2(0, 0.42 * high), size * unit),
			Rect2(Vector2(size.x * COLUMN[which], 0), size))


func _high() -> float:
	return lift * RISE / maxf(scale.x, 0.01)


func redraw() -> void:
	queue_redraw()
	_shade.queue_redraw()


func _draw() -> void:
	draw_body(self, Vector2.ZERO, SQUARE, colour, _high())
