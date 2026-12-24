extends RefCounted
## The throw of the die, 0.8 s: thrown, two turns over its own edges, one small rock of weight, rest on the server's
## face. Pictures: die-film.png (a tumble for all faces, then four frames for each) and die.png at rest.

const FILM := preload("res://ludo/die-film.png")
const REST := preload("res://ludo/die.png")
const SHADOW := preload("res://ludo/die-shadow.png")
const LIFE := 0.8
const WAY := Vector2(0.970, -0.242) # where it rolls, up to its place from the lower left
const LAST := [75.0, 52.0, 30.0, 12.0] # degrees still to roll in the four frames of a face
const HOPS := [[0.0, 0.3, 40.0], [0.3, 0.52, 14.0]] # from, to (parts of LIFE), units high


## Degrees still to roll.
static func left(age: float) -> float:
	var p := clampf(age / LIFE, 0.0, 1.0)
	if p < 0.86:
		return 720.0 * pow(1.0 - p / 0.86, 1.7)
	return 12.0 if p > 0.89 and p < 0.96 else 0.0 # it rocks back once


## Where it is, from its place at rest, in units: on the wood it covers just what its edges roll.
static func offset(degrees: float) -> Vector2:
	if degrees > 90.0:
		return WAY * (-60.0 - (degrees - 90.0) * 0.36) # still flying more than rolling
	var turn := deg_to_rad(degrees)
	return WAY * 30.0 * (cos(turn) - sin(turn) - 1.0)


static func high(age: float) -> float:
	for hop: Array in HOPS:
		var q: float = (age / LIFE - hop[0]) / (hop[1] - hop[0])
		if q >= 0.0 and q < 1.0:
			return hop[2] * 4.0 * q * (1.0 - q)
	return 0.0


## Which cell of die-film.png, or -1 for die.png at rest.
static func cell(age: float, face: int) -> int:
	var degrees := left(age)
	if degrees < 6.0:
		return -1
	if degrees > 82.0:
		return posmod(roundi((degrees - 90.0) / 45.0), 8)
	var near := 0
	for i in LAST.size():
		if absf(LAST[i] - degrees) < absf(LAST[near] - degrees):
			near = i
	return 8 + (face - 1) * 4 + near


## Draws it with its shadow; `at` is the middle of its foot at rest, `unit` the caller's units for one of its own.
static func paint(canvas: CanvasItem, at: Vector2, face: int, age := LIFE, unit := 1.0) -> void:
	var foot := at + offset(left(age)) * unit
	var up := high(age)
	canvas.draw_set_transform(foot + Vector2(0.65, 0.61) * up * unit, 0.0, Vector2.ONE * unit / 1.5)
	canvas.draw_texture(SHADOW, Vector2(-60, -60), Color(1, 1, 1, 1.0 - up * 0.011))
	var index := cell(age, face)
	canvas.draw_set_transform(foot - Vector2(0, up * 0.42 * unit), 0.0, Vector2.ONE * unit / (2.0 if index < 0 else 1.5))
	if index < 0:
		canvas.draw_texture_rect_region(REST, Rect2(-80, -124, 160, 200), Rect2(160 * (face - 1), 0, 160, 200))
	else:
		canvas.draw_texture_rect_region(FILM, Rect2(-78, -122, 156, 176), Rect2(156 * (index % 8), 176 * (index / 8), 156, 176))
	canvas.draw_set_transform(Vector2.ZERO)
