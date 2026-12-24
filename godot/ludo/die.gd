extends Node2D
## The die (die.png, die-roll.png), SIDE units wide before scaling. A throw tumbles it in from the left in three hops
## and ends on the server's face (ludo/README.md). Before a roll it shows nothing: the table puts a block or the
## player's disc in its place.

const SIDE := 60.0
const CELL := Vector2(160, 200) # die.png, two pixels to a unit
const FOOT := Vector2(80, 124)
const ROLL_CELL := Vector2(200, 228) # die-roll.png, two pixels to a unit
const ROLL_FOOT := Vector2(100, 156)
const SHADE := Vector2(180, 160) # die-shadow.png, one and a half pixels to a unit
const SHADE_FOOT := Vector2(60, 60)
const TUMBLE := 0.78
const REST_AT := 0.88 # of the throw: from here the die lies on its face
const HOPS := [[0.0, 0.42, 46.0], [0.42, 0.72, 20.0], [0.72, 0.88, 6.0]] # from, to, how high

var value := 0: # 0 before anything was rolled
	set(next):
		if next != value:
			value = next
			queue_redraw()
var _p := 1.0 # how far the throw has gone
var _from := Vector2(-160, 0) # where it was thrown from, seen from where it rests
var _sheet: Texture2D
var _roll: Texture2D
var _shade: Texture2D


func _ready() -> void:
	_sheet = load("res://ludo/die.png")
	_roll = load("res://ludo/die-roll.png")
	_shade = load("res://ludo/die-shadow.png")


## The throw of update `seq`: a slightly different way each time, and the same one for everyone who watches it.
func aim(seq: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seq
	_from = Vector2(rng.randf_range(-185.0, -140.0), rng.randf_range(-55.0, 55.0))


## One moment of the throw that ends on `result`: t from 0 to 1. `size` is the scale at rest.
func tumble(t: float, result: int, size: float) -> void:
	value = result
	scale = Vector2.ONE * size
	_p = t
	queue_redraw()


## Lies where it rests, as after any throw.
func rest() -> void:
	_p = 1.0
	queue_redraw()


func is_rolling() -> bool:
	return _p < REST_AT


func _draw() -> void:
	if value == 0:
		return
	var way := 1.0 - pow(1.0 - _p, 2.2)
	var at := _from * (1.0 - way)
	var high := 0.0
	for hop: Array in HOPS:
		if _p >= hop[0] and _p < hop[1]:
			var q: float = (_p - hop[0]) / (hop[1] - hop[0])
			high = hop[2] * 4.0 * q * (1.0 - q)
	draw_texture_rect(_shade, Rect2(at - SHADE_FOOT / 1.5 + Vector2(0.65, 0.61) * high, SHADE / 1.5), false,
			Color(1, 1, 1, lerpf(1.0, 0.55, high / HOPS[0][2])))
	at.y -= 0.42 * high
	if is_rolling():
		draw_texture_rect_region(_roll, Rect2(at - ROLL_FOOT / 2.0, ROLL_CELL / 2.0),
				Rect2(Vector2(ROLL_CELL.x * (int(way * 13.0) % 8), 0), ROLL_CELL))
	else:
		draw_texture_rect_region(_sheet, Rect2(at - FOOT / 2.0, CELL / 2.0),
				Rect2(Vector2(CELL.x * (value - 1), 0), CELL))
