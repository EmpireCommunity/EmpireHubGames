extends Node2D
## One checkers piece standing on the wood: a picture of the baked set (men.png) and, under every other piece, its
## shadow (men-shadows.png). A king is two men high. `lift` raises it while it moves: the picture goes up, the shadow
## right and down. The taken pieces and the slips draw the same pictures.

const SQUARE := 136.0 # picture pixels to one square
const SIZE := Vector2(160, 176)
const FOOT := Vector2(80, 108) # the middle of the foot in its cell
const SHADE_SIZE := Vector2(104, 88) # men-shadows.png is at half the resolution
const SHADE_FOOT := Vector2(44, 40)
const SINK := 0.02 # of a square: the foot below the middle
const RISE := 18.0 # table units a piece in hand stands off the wood

# The sets a person may choose, by the numbers of the pictures in Ajustes: a sheet (light man, light king, dark man,
# dark king), its shadows, and the word for the dark side, which follows its colour.
const SETS := {
	"1": {"art": "res://checkers/men.png", "shades": "res://checkers/men-shadows.png", "dark": "pretas"},
	"2": {"art": "res://checkers/men-2.png", "shades": "res://checkers/men-shadows-2.png", "dark": "vermelhas"},
	"3": {"art": "res://checkers/men-3.png", "shades": "res://checkers/men-shadows-3.png", "dark": "cinza"},
}
const DEFAULT := "1"

# Only the chosen set is held. Loaded when the checkers table opens (main.gd preloads every table's script).
static var _chosen := ""
static var _sheet: Texture2D
static var _shades: Texture2D

var side := "w" # "w" light, "b" dark
var king := false
var lift := 0.0: # 0 rests on the board, 1 is held above it
	set(value):
		if value != lift:
			lift = value
			redraw()
var _shade := Node2D.new()


func _init() -> void:
	# Every shadow lies under every piece: z 0, the pieces above it.
	_shade.z_as_relative = false
	_shade.draw.connect(func() -> void: draw_shade(_shade, Vector2.ZERO, SQUARE, king, _high()))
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
	_shades = load(SETS[next]["shades"])
	return true


## What this set's dark side is called.
static func dark_word() -> String:
	return SETS[_chosen]["dark"]


func set_look(next_side: String, next_king: bool) -> void:
	if next_side != side or next_king != king:
		side = next_side
		king = next_king
		redraw()


## One step of a flight: up and down again, one arc. `from` is how high it already was when it started.
func hop(t: float, from: float) -> void:
	lift = maxf(from * (1.0 - t), sin(PI * t))


static func scale_for(cell: float) -> Vector2:
	return Vector2.ONE * (cell / SQUARE)


## The shadow of a piece on the square of side `cell` centred on `center`, the piece `high` units off the wood.
static func draw_shade(canvas: CanvasItem, center: Vector2, cell: float, crowned: bool, high := 0.0) -> void:
	var unit := cell / SQUARE
	var at := center + Vector2(0, SINK * cell) - SHADE_FOOT * 2.0 * unit + Vector2(0.65, 0.61) * high
	var source := Rect2(Vector2(SHADE_SIZE.x if crowned else 0.0, 0), SHADE_SIZE)
	canvas.draw_texture_rect_region(_shades, Rect2(at, SHADE_SIZE * 2.0 * unit), source)


static func draw_body(canvas: CanvasItem, center: Vector2, cell: float, which: String, crowned: bool,
		high := 0.0) -> void:
	var unit := cell / SQUARE
	var at := center + Vector2(0, SINK * cell) - FOOT * unit - Vector2(0, 0.42 * high)
	var column := (0 if which == "w" else 2) + (1 if crowned else 0)
	canvas.draw_texture_rect_region(_sheet, Rect2(at, SIZE * unit), Rect2(Vector2(SIZE.x * column, 0), SIZE))


# The height in this node's own units, which its scale shrinks.
func _high() -> float:
	return lift * RISE / maxf(scale.x, 0.01)


func redraw() -> void:
	queue_redraw()
	_shade.queue_redraw()


func _draw() -> void:
	draw_body(self, Vector2.ZERO, SQUARE, side, king, _high())
