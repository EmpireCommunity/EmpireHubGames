extends Node2D
## One piece on the ludo board: the classic pawn with its colour's sign on the head, or the piece of another chosen set, and,
## under every other one, its shadow. Drawn with a radius of RADIUS and scaled to the room it has; `lift` raises it while it moves.

const SQUARE := 80.0 # picture pixels to one board square
const SIZE := Vector2(96, 128)
const FOOT := Vector2(48, 92)
const SHADE_SIZE := Vector2(96, 72) # the shadow is at half the resolution
const SHADE_FOOT := Vector2(28, 24)
# The sets a person may choose, by the numbers of the pictures in Ajustes, all on the same cell: the sheet (green,
# orange, red, blue), its shadow, and how far the head stands over the foot, in radii (none on a flat piece).
const SETS := {
	"1": {"art": "res://ludo/pawns-1.png", "shade": "res://ludo/pawn-shadow-1.png", "head": 0.0},
	"2": {"art": "res://ludo/pawns.png", "shade": "res://ludo/pawn-shadow.png", "head": 1.6},
	"3": {"art": "res://ludo/pawns-3.png", "shade": "res://ludo/pawn-shadow.png", "head": 1.6},
	"4": {"art": "res://ludo/pawns-4.png", "shade": "res://ludo/pawn-shadow-4.png", "head": 1.6},
	"5": {"art": "res://ludo/pawns-5.png", "shade": "res://ludo/pawn-shadow-5.png", "head": 0.0},
}
const DEFAULT := "2"
const COLUMN := [2, 0, 1, 3] # the sheet's green, orange, red, blue; here by the game's colour
const RADIUS := 41.6 # of a disc alone on a square, which is what the table's radius of 0.52 square means
const RISE := 16.0 # table units a disc on its way stands off the board

# Only the chosen set is held. Loaded when the ludo table opens (main.gd preloads every table's script).
static var _chosen := ""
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
	_sheet = load(SETS[next]["art"])
	_shade_art = load(SETS[next]["shade"])
	return true


## How far the head stands over the foot, in radii.
static func head() -> float:
	return SETS[_chosen]["head"]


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


func redraw() -> void:
	queue_redraw()
	_shade.queue_redraw()


func _draw() -> void:
	draw_body(self, Vector2.ZERO, SQUARE, colour, _high())
