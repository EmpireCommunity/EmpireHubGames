extends Node2D
## The die (die.png), SIDE units wide before scaling. It tumbles for TUMBLE seconds and rests as baked. Before a roll it
## shows nothing: the table puts a block or the player's disc in its place.

const SIDE := 60.0
const CELL := Vector2(160, 200) # die.png, two pixels to a unit
const FOOT := Vector2(80, 124)
const SHADE := Vector2(180, 160) # die-shadow.png, one and a half pixels to a unit
const SHADE_FOOT := Vector2(60, 60)
const TUMBLE := 0.7
const FACES := [3, 5, 1, 6, 2, 4] # what shows while it tumbles

var value := 0: # 0 before anything was rolled
	set(next):
		if next != value:
			value = next
			queue_redraw()
var _high := 0.0
var _sheet: Texture2D
var _shade: Texture2D


func _ready() -> void:
	_sheet = load("res://ludo/die.png")
	_shade = load("res://ludo/die-shadow.png")


## One moment of a roll that ends on `result`: t from 0 to 1. `size` is the scale at rest.
func tumble(t: float, result: int, size: float) -> void:
	value = result if t >= 1.0 else FACES[int(t * 11.0) % FACES.size()]
	rotation = sin(t * PI * 5.0) * 0.35 * (1.0 - t)
	scale = Vector2.ONE * size
	_high = absf(sin(t * PI * 2.0)) * 30.0 * (1.0 - t)
	queue_redraw()


func _draw() -> void:
	if value == 0:
		_high = 0.0
		return
	draw_texture_rect(_shade, Rect2(-SHADE_FOOT / 1.5 + Vector2(0.65, 0.61) * _high, SHADE / 1.5), false)
	draw_texture_rect_region(_sheet, Rect2(-FOOT / 2.0 - Vector2(0, 0.42 * _high), CELL / 2.0),
			Rect2(Vector2(CELL.x * (value - 1), 0), CELL))
