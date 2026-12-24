extends Node2D
## The die, SIDE units wide before scaling: thrown, it rolls in from the lower left and rests on the server's face
## (die_film.gd). Before a roll it shows nothing: the table puts a block or the player's disc in its place.

const Film := preload("res://ludo/die_film.gd")

const SIDE := 60.0
const TUMBLE := Film.LIFE
const REST_AT := 0.86 # of the throw: from here the die lies on its face

var value := 0: # 0 before anything was rolled
	set(next):
		if next != value:
			value = next
			queue_redraw()
var _age := Film.LIFE # seconds of the throw gone by
var _spot := Vector2.ZERO # a few units from the middle of its place, another each throw


## The throw of update `seq`: a slightly different spot each time, and the same one for everyone who watches it.
func aim(seq: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seq
	_spot = Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-5.0, 5.0))


## One moment of the throw that ends on `result`: t from 0 to 1. `size` is the scale at rest.
func tumble(t: float, result: int, size: float) -> void:
	value = result
	scale = Vector2.ONE * size
	_age = t * Film.LIFE
	queue_redraw()


## Lies where it rests, as after any throw.
func rest() -> void:
	_age = Film.LIFE
	queue_redraw()


func is_rolling() -> bool:
	return value > 0 and Film.cell(_age, value) >= 0


func _draw() -> void:
	if value > 0:
		Film.paint(self, _spot, value, _age)
