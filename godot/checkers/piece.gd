extends Node2D
## One disc with height: two stacked and a crown when it is a king. disc.gdshader lights it; `lift` raises it above
## the board while it moves. The captured trays draw the same disc.

const Palette := preload("res://shared/palette.gd")
const DISC := preload("res://checkers/disc.gdshader")
const CELL := 140.0 # drawn for a square of this size, then scaled
const SIZE := 0.325 # radius of a disc, in squares
const HIGH := 0.3 # thickness of a disc, in radii (as in the shader)
const REACH := 1.4 # the quad around a disc, in radii
const RISE := 0.6 # how far a lifted piece goes up, in radii
const NEAR := 0.1 # how much larger it looks up there
const FACES := {"w": Color("f4f4f6"), "b": Color("9b72de")}
const SHADOW := Color("1e1210")
const CROWN := [
	Vector2(3, 6.8), Vector2(7.6, 10), Vector2(11, 4.2), Vector2(12, 3.6), Vector2(13, 4.2), Vector2(16.4, 10),
	Vector2(21, 6.8), Vector2(22.5, 7.9), Vector2(20.3, 19), Vector2(3.7, 19), Vector2(1.5, 7.9),
]

static var _material: ShaderMaterial

var side := "w"
var king := false
var ring := Color.TRANSPARENT
var lift := 0.0: # 0 rests on the board, 1 is held above it
	set(value):
		if value != lift:
			lift = value
			_redraw()

var _body := Node2D.new() # the only part the shader draws
var _mark := Node2D.new() # turn ring and crown


func _init() -> void:
	_body.material = disc_material()
	_body.draw.connect(_draw_body)
	add_child(_body)
	_mark.draw.connect(_draw_mark)
	add_child(_mark)


func set_look(next_side: String, next_king: bool, next_ring := Color.TRANSPARENT) -> void:
	if next_side != side or next_king != king or next_ring != ring:
		side = next_side
		king = next_king
		ring = next_ring
		_redraw()


## One step of a flight: up and down again. `from` is how high it already was when it started.
func hop(t: float, from: float) -> void:
	lift = maxf(from * (1.0 - t), sin(PI * t))


static func scale_for(cell: float) -> Vector2:
	return Vector2.ONE * (cell / CELL)


## The material every canvas item that calls draw_disc needs.
static func disc_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = DISC
	return _material


## The shadow on the surface under a piece that covers `center`, further and fainter the higher it is.
static func draw_shadow(canvas: CanvasItem, center: Vector2, radius: float, discs := 1, raised := 0.0) -> void:
	var foot := center + Vector2(0, discs * HIGH * radius / 2.0)
	var away := Vector2(0.16, 0.2) + Vector2(0.3, 0.42) * raised
	_quad(canvas, foot + away * radius, radius * (1.0 + 0.12 * raised), Color(SHADOW, 0.68 - 0.24 * raised))


## `discs` stacked, the whole centred on `center` when it rests.
static func draw_disc(canvas: CanvasItem, center: Vector2, radius: float, side_key: String, discs := 1,
		raised := 0.0) -> void:
	var size := radius * (1.0 + NEAR * raised)
	var step := HIGH * size
	var lowest := center + Vector2(0, discs * step / 2.0 - step - raised * RISE * radius)
	for i in discs:
		_quad(canvas, lowest - Vector2(0, i * step), size, FACES[side_key])


static func _quad(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	var half := radius * REACH
	canvas.draw_polygon(
		PackedVector2Array([at + Vector2(-half, -half), at + Vector2(half, -half), at + Vector2(half, half),
				at + Vector2(-half, half)]),
		PackedColorArray([color, color, color, color]),
		PackedVector2Array([Vector2(-REACH, -REACH), Vector2(REACH, -REACH), Vector2(REACH, REACH),
				Vector2(-REACH, REACH)]))


func _redraw() -> void:
	_body.queue_redraw()
	_mark.queue_redraw()


func _draw_body() -> void:
	var discs := 2 if king else 1
	draw_shadow(_body, Vector2.ZERO, CELL * SIZE, discs, lift)
	draw_disc(_body, Vector2.ZERO, CELL * SIZE, side, discs, lift)


func _draw_mark() -> void:
	var radius := CELL * SIZE
	var raised := Vector2(0, -lift * RISE * radius)
	if ring.a > 0.0:
		_mark.draw_circle(raised, CELL * 0.45, ring, false, CELL * 0.075, true)
	if not king:
		return
	var grown := 1.0 + NEAR * lift
	var top := raised + Vector2(0, -HIGH * radius * grown) # the middle of the upper face
	var points := PackedVector2Array()
	var cast := PackedVector2Array()
	for point: Vector2 in CROWN:
		var at := top + (point - Vector2(12, 12)) * (CELL * 0.0215 * grown)
		points.append(at)
		cast.append(at + Vector2(0.02, 0.028) * CELL)
	_mark.draw_colored_polygon(cast, Color(SHADOW, 0.45))
	_mark.draw_colored_polygon(points, Color("ffe08a"))
	points.append(points[0])
	_mark.draw_polyline(points, SHADOW, CELL * 0.03, true)
