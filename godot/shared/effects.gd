extends Node2D
## The effects every table shares (DESIGN.md, "Moments"). One call shows a moment and plays its sound:
##   _effects.play("capture", at, {"colour": piece_colour, "delay": 0.2})
## Options: delay (seconds), colour, radius (table units), text ("+3", "Bia venceu"; plain, it may hold a name; cut
## the name to a width first, as game_table.gd's _winner does, or the verb is what is lost), and for "win" piece: the
## node of the piece, card or tile that decided it, which hops and lands where it was.
## With reduced motion the same words and marks appear in place, still, without the flying parts; the sound stays.
## Nothing is drawn, nor any frame asked for, at rest.

const Palette := preload("res://shared/palette.gd")
const EMBLEM := preload("res://art/victory.png")
const GOLD := Color("d4af37")
const GOLD_SOFT := Color("f0d77a")

## How long each one is on screen. The three ends fit in the 1.2 s the hub keeps its result window closed: a match
## may end with no move, by time or by someone leaving.
const LIFE := {"turn": 0.6, "capture": 0.3, "points": 0.8, "win": 1.1, "loss": 1.1, "tie": 1.1}
const FADE := 0.25 # the last part of a life, as a share of it
const ENDS := ["win", "loss", "tie"]
const FLECKS := 12
const HOP := 0.45 # seconds of the winning piece in the air
const LEAST_PIXELS := 13 # of the page, not of the canvas: a phone has two or three of the canvas for each

## The hub's light quality, for a weak phone: the lamp and the flying diamonds are not drawn.
static var light := false

var _table: Node2D # a game_table.gd: its reduced motion, its sounds and its font
var _shown: Array[Dictionary] = [] # {moment, at, age, options, rest}; below zero, an age still waits
var _lamp := _radial(Color(1, 0.94, 0.78, 0.42), Color(1, 0.94, 0.78, 0))
var _dusk := _radial(Color(Palette.INK, 0.1), Color(Palette.INK, 0.6))


func _init(table: Node2D) -> void:
	_table = table
	z_index = 15 # over the pieces and the buttons, under the big call of the card tables
	set_process(false)


func _ready() -> void:
	set_process(not _shown.is_empty()) # a script with _process starts processing on its own
	get_viewport().size_changed.connect(_on_resized)


func play(moment: String, at: Vector2, options := {}) -> void:
	assert(LIFE.has(moment), "no effect called " + moment)
	var entry := {"moment": moment, "at": at, "age": -float(options.get("delay", 0.0)),
			"options": options.duplicate()}
	_shown.append(entry)
	if entry["age"] >= 0.0:
		_start(entry)
	set_process(true)


## Drops everything, also what still waits. Call it when the next update arrives.
func stop() -> void:
	for entry in _shown:
		_land(entry)
	_shown.clear()
	set_process(false)
	queue_redraw()


## The places belong to the old layout. An end goes on, as its sound does, from the middle of the new one.
func _on_resized() -> void:
	for entry in _shown:
		_land(entry)
		entry["options"].erase("piece")
		entry["at"] = _area().get_center()
	_shown = _shown.filter(func(entry: Dictionary) -> bool: return entry["moment"] in ENDS)
	set_process(not _shown.is_empty())
	queue_redraw()


func _start(entry: Dictionary) -> void:
	queue_redraw()
	var piece: Variant = entry["options"].get("piece")
	if is_instance_valid(piece) and not _table._reduced:
		entry["rest"] = piece.scale
	if _table._sounds.STREAMS.has(entry["moment"]):
		_table._sounds.play(entry["moment"])


func _process(delta: float) -> void:
	for entry in _shown:
		var waiting: bool = entry["age"] < 0.0
		entry["age"] += delta
		if waiting and entry["age"] >= 0.0:
			_start(entry)
		elif entry["age"] >= LIFE[entry["moment"]] or not waiting and not _table._reduced:
			queue_redraw()
		_hop(entry)
	_shown = _shown.filter(func(entry: Dictionary) -> bool: return entry["age"] < LIFE[entry["moment"]])
	if _shown.is_empty():
		set_process(false)


## The piece that decided the match rises towards the lamp and lands at the size it had.
func _hop(entry: Dictionary) -> void:
	if not entry.has("rest") or not is_instance_valid(entry["options"]["piece"]):
		return
	if entry["age"] >= HOP:
		_land(entry)
	else:
		entry["options"]["piece"].scale = entry["rest"] * (1.0 + 0.5 * sin(PI * entry["age"] / HOP))


func _land(entry: Dictionary) -> void:
	if entry.has("rest") and is_instance_valid(entry["options"]["piece"]):
		entry["options"]["piece"].scale = entry["rest"]
	entry.erase("rest")


## How far a mark has come and how much of it shows, both 0..1; there and whole with reduced motion.
func _phase(entry: Dictionary, seconds: float) -> Vector2:
	if _table._reduced:
		return Vector2.ONE
	var life: float = LIFE[entry["moment"]]
	return Vector2(ease_out(entry["age"] / seconds), clampf((life - entry["age"]) / (life * FADE), 0.0, 1.0))


## The hub's curve, cubic-bezier(.16, 1, .3, 1), near enough.
static func ease_out(t: float) -> float:
	return 1.0 if t >= 1.0 else 1.0 - pow(2.0, -10.0 * maxf(t, 0.0))


# --- drawing ------------------------------------------------------------------

func _draw() -> void:
	for entry in _shown:
		if entry["age"] >= 0.0:
			call("_draw_" + entry["moment"], entry["at"], entry["options"], entry)


## A line of the turn's yellow opens from the middle of this person's side.
func _draw_turn(at: Vector2, options: Dictionary, entry: Dictionary) -> void:
	var phase := _phase(entry, 0.42)
	var half: float = options.get("radius", 120.0) * phase.x
	draw_line(at - Vector2(half, 0), at + Vector2(half, 0), Color(Palette.INK, 0.6 * phase.y), 10.0)
	draw_line(at - Vector2(half, 0), at + Vector2(half, 0), Color(Palette.TURN, phase.y), 6.0)


## A ring in the colour of what was taken, and six short strokes thrown out of it.
func _draw_capture(at: Vector2, options: Dictionary, entry: Dictionary) -> void:
	var phase := _phase(entry, 0.3)
	var radius: float = options.get("radius", 28.0)
	var colour := Color(options.get("colour", Palette.TEXT), phase.y)
	# The dark edge keeps the ring in sight on a square of its own colour.
	draw_arc(at, radius * lerpf(0.5, 1.0, phase.x), 0.0, TAU, 40, Color(Palette.INK, 0.6 * phase.y), 9.0, true)
	draw_arc(at, radius * lerpf(0.5, 1.0, phase.x), 0.0, TAU, 40, colour, 4.0, true)
	for i in 0 if _table._reduced else 6:
		var way := Vector2.from_angle(TAU * (i + 0.5) / 6.0)
		draw_line(at + way * radius * lerpf(0.7, 1.3, phase.x), at + way * radius * lerpf(0.9, 1.6, phase.x),
				colour, 4.0, true)


## What was scored rises from where it was scored.
func _draw_points(at: Vector2, options: Dictionary, entry: Dictionary) -> void:
	var phase := _phase(entry, 0.42)
	var colour: Color = options.get("colour", GOLD_SOFT)
	if options.has("text"):
		_words(at - Vector2(0, 28.0 * phase.x), options["text"], 26.0, colour, phase.y)
	else:
		_diamond(at, 12.0 * phase.x, Color(colour, phase.y))


## The lamp over the table opens on the winner, and brass diamonds like those set in the frames fly off.
func _draw_win(at: Vector2, options: Dictionary, entry: Dictionary) -> void:
	var phase := _phase(entry, 0.6)
	var area := _area()
	var reach := minf(area.size.x, area.size.y)
	var pool := Vector2.ONE * reach * 1.4 * lerpf(0.5, 1.0, phase.x)
	if not light:
		draw_texture_rect(_lamp, Rect2(at - pool / 2.0, pool), false, Color(1, 1, 1, phase.y))
	draw_arc(at, reach * 0.2 * phase.x, 0.0, TAU, 64, Color(GOLD, phase.y), 4.0, true)
	if not _table._reduced and not light:
		_flecks(at, entry["age"], reach, phase.y)
		_flecks(at, entry["age"] - 0.18, reach * 1.5, phase.y)
	if not light and options.has("text"):
		_emblem(entry["age"], phase.y)
	_banner(options, GOLD_SOFT, phase, 1.0 if _table._reduced else lerpf(1.6, 1.0, ease_out(entry["age"] / 0.2)))


## The brass emblem behind the words: the crown stands over them and the branches hold them. It grows into place.
func _emblem(age: float, alpha: float) -> void:
	var area := _area()
	var grown := 1.0 if _table._reduced else lerpf(0.6, 1.0, ease_out(age / 0.42))
	var size := EMBLEM.get_size() * minf(area.size.x, area.size.y) * 0.62 / EMBLEM.get_width() * grown
	draw_texture_rect(EMBLEM, Rect2(area.get_center() - size * Vector2(0.5, 0.72), size), false, Color(1, 1, 1, alpha))


## One throw of brass diamonds, turning as they go.
func _flecks(from: Vector2, age: float, reach: float, alpha: float) -> void:
	var gone := ease_out(age / 0.8)
	for i in FLECKS if age > 0.0 else 0:
		var way := Vector2.from_angle(TAU * i / FLECKS + reach)
		draw_set_transform(from + way * reach * (0.26 + 0.05 * (i % 3)) * gone, gone * (3.0 + i % 3))
		_diamond(Vector2.ZERO, 6.0 + 3.0 * (i % 2), Color(GOLD if i % 3 else GOLD_SOFT, alpha))
	draw_set_transform(Vector2.ZERO)


## The lamp goes down: the table darkens from its edges.
func _draw_loss(_at: Vector2, options: Dictionary, entry: Dictionary) -> void:
	var phase := _phase(entry, 0.42)
	draw_texture_rect(_dusk, _area(), false, Color(1, 1, 1, phase.x * phase.y))
	_banner(options, Palette.TEXT, phase)


## Two equal bars, as in an equals sign, open to both sides at once, with a dark band between them for the words.
func _draw_tie(at: Vector2, options: Dictionary, entry: Dictionary) -> void:
	var phase := _phase(entry, 0.42)
	var middle := _area().get_center() if options.has("text") else at
	var half := Vector2(_area().size.x * 0.4 * phase.x, 34.0)
	draw_rect(Rect2(middle - half, half * 2.0), Color(Palette.INK, 0.8 * phase.y))
	for side: float in [-1.0, 1.0]:
		var line := middle + Vector2(0, half.y * side)
		draw_line(line - Vector2(half.x, 0), line + Vector2(half.x, 0), Color(Palette.LAST, phase.y), 6.0)
	_banner(options, Palette.LAST, phase)


# --- parts --------------------------------------------------------------------

## What the canvas shows, in table units.
func _area() -> Rect2:
	return get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()


func _diamond(at: Vector2, size: float, colour: Color) -> void:
	if size > 0.5: # smaller has no area to fill
		draw_colored_polygon(PackedVector2Array([at - Vector2(0, size), at + Vector2(size, 0), at + Vector2(0, size),
				at - Vector2(size, 0)]), colour)


## The outcome in words, in the middle of the table.
func _banner(options: Dictionary, colour: Color, phase: Vector2, grown := 1.0) -> void:
	if options.has("text"):
		_words(_area().get_center(), options["text"], 34.0, colour, phase.y, grown)


## Words on a dark panel, at their size on screen so that they stay sharp; smaller when the table is too narrow.
func _words(at: Vector2, text: String, size: float, colour: Color, alpha: float, grown := 1.0) -> void:
	var line := text.replace("\n", " ")
	var unit := get_global_transform_with_canvas().get_scale().x
	var least := ceili(LEAST_PIXELS * DisplayServer.screen_get_scale())
	var pixels := maxi(least, roundi(size * unit))
	var room := get_viewport_rect().size.x - 48.0
	while pixels > least and _width(line, pixels) > room:
		pixels -= 1
	while line.length() > 2 and _width(line, pixels) > room:
		line = line.trim_suffix("…").left(-1) + "…"
	draw_set_transform(at, 0.0, Vector2.ONE * grown / unit)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Palette.INK, 0.9 * alpha)
	box.set_corner_radius_all(6)
	var panel := Vector2(_width(line, pixels) + pixels, pixels * 1.6)
	draw_style_box(box, Rect2(-panel / 2.0, panel))
	draw_string(_table._bold, Vector2(-_width(line, pixels) / 2.0, (_table._bold.get_ascent(pixels) - _table._bold.get_descent(pixels)) / 2.0),
			line, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color(colour, alpha))
	draw_set_transform(Vector2.ZERO)


func _width(text: String, pixels: int) -> float:
	return _table._bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x


static func _radial(middle: Color, edge: Color) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([middle, edge])
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
