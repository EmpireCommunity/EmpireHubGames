extends RefCounted
## The throw of the die, 0.93 s: a real one, recorded from the physics of dice-3d (CC0) and baked, 30 frames a second.
## It falls, rolls over its own edges, rocks back once and rests on the server's face. Pictures: die-film.png (the
## fast part for all faces, then the last frames for each) and die.png at rest.

const FILM := preload("res://ludo/die-film.png")
const REST := preload("res://ludo/die.png")
const SHADOW := preload("res://ludo/die-shadow.png")
const RATE := 30.0
const LIFE := 28.0 / RATE
const SHARED := 14 # frames that serve every face: it turns 38 degrees in each
const LAST := [14, 15, 16, 17, 18, 19, 20, 21, 22, 24, 26] # the frames of its own that each face has
const COLUMNS := 10
## Where the die is in each frame, from its place at rest, in units of which it is 60 wide: right, down, up.
const WAY: PackedVector3Array = [
	Vector3(-343.6, -2.6, 104.4), Vector3(-324.4, -3.6, 101.7), Vector3(-305.1, -4.5, 93.9), Vector3(-286, -5.5, 81.2),
	Vector3(-266.9, -6.5, 63.6), Vector3(-247.9, -7.4, 41), Vector3(-228.9, -8.4, 13.5), Vector3(-203.1, -8.4, 11.9),
	Vector3(-180.9, -3.7, 17.3), Vector3(-162.8, 0.7, 27.8), Vector3(-144.8, 5.1, 33.2), Vector3(-126.8, 9.4, 33.6),
	Vector3(-108.9, 13.7, 29), Vector3(-91, 18.1, 19.4), Vector3(-72.8, 20.6, 8.2), Vector3(-55.9, 16.3, 5.7),
	Vector3(-47, 8.4, 11.4), Vector3(-39.1, 2.7, 16.1), Vector3(-30.9, -2.5, 17.5), Vector3(-22.2, -6.8, 16.7),
	Vector3(-13, -10.4, 13.3), Vector3(-4.5, -12.1, 9.6), Vector3(-0.2, -9.5, 10.4), Vector3(3.6, -5.9, 7.9),
	Vector3(5.5, -1.4, 4.9), Vector3(3.2, 1.5, 4), Vector3(0.6, 1.9, 2.7), Vector3(-0.3, 0.1, 1),
	Vector3(0, 0, 0),
]


static func frame(age: float) -> int:
	return clampi(floori(age * RATE), 0, WAY.size() - 1)


## Which cell of die-film.png, or -1 for die.png at rest.
static func cell(age: float, face: int) -> int:
	var now := frame(age)
	if now >= WAY.size() - 1:
		return -1
	if now < SHARED:
		return now
	var near := 0
	for i in LAST.size():
		if LAST[i] <= now:
			near = i
	return SHARED + (face - 1) * LAST.size() + near


## Draws it with its shadow; `at` is the middle of its foot at rest, `unit` the caller's units for one of its own.
static func paint(canvas: CanvasItem, at: Vector2, face: int, age := LIFE, unit := 1.0) -> void:
	var way := WAY[frame(age)]
	var foot := at + Vector2(way.x, way.y) * unit
	var up := maxf(way.z, 0.0)
	# High up the shadow is far away, wide and pale; it closes in as the die comes down.
	var wide := 1.0 + up * 0.003
	canvas.draw_set_transform(foot + Vector2(0.65, 0.61) * up * unit, 0.0, Vector2.ONE * unit * wide / 1.5)
	canvas.draw_texture(SHADOW, Vector2(-60, -60), Color(1, 1, 1, 1.0 / (1.0 + up * 0.012)))
	var index := cell(age, face)
	canvas.draw_set_transform(foot - Vector2(0, way.z * 0.42 * unit), 0.0, Vector2.ONE * unit / (2.0 if index < 0 else 1.5))
	if index < 0:
		canvas.draw_texture_rect_region(REST, Rect2(-80, -124, 160, 200), Rect2(160 * (face - 1), 0, 160, 200))
	else:
		canvas.draw_texture_rect_region(FILM, Rect2(-75, -97, 150, 156),
				Rect2(150 * (index % COLUMNS), 156 * (index / COLUMNS), 150, 156))
	canvas.draw_set_transform(Vector2.ZERO)
