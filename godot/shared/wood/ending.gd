extends Node2D
## How a match ends on the wooden table (DESIGN.md, "A mesa de madeira"): weight, not effects.
##   win   the deciding piece is slapped down, its neighbours give way, dust leaves the wood, the paper with the
##         words is thrown over it and a stamp is pressed on the paper
##   loss  the piece comes down without the blow, and the paper is slid in from the other side; no dust, no stamp
##   tie   the pieces are parted by the same distance and the paper is laid flat between them
##
##   add_child(ending); ending.play("win", "Você venceu!", at, {piece, others, small, room, motion, sound})
##   ending.place(at)   after every new layout, also in mid throw, once the table has put its nodes in place
##   ending.stop()      on the next update
## Everything on screen follows from `_age` and the last `place`: there are no tweens to go stale.

const Wood := preload("res://shared/wood/wood.gd")
const STAMP := preload("res://shared/wood/stamp.png")

## Seconds until it rests, from the last move at rest. The hub waits 2 at most.
const LIFE := {"win": 1.25, "loss": 0.95, "tie": 0.8}
const RAISED := 0.12 # the piece is at its highest
const BLOW := 0.26 # and here it is down: the sound goes with it
const THROWN := {"win": 0.36, "loss": 0.40, "tie": BLOW} # the paper leaves the hand
const FLIGHT := {"win": 0.30, "loss": 0.42, "tie": 0.26}
const STAMPED := 0.90 # the stamp touches the paper
const ASIDE := {"win": 30.0, "loss": 8.0, "tie": 14.0} # units the neighbours give way
const TILT := {"win": -0.05, "loss": 0.035, "tie": 0.0}
const DUST := Color(0.95, 0.87, 0.74)
## What is heard and when, by the names of sounds.gd: the moment at the blow, the paper as it lands, the stamp.
const CUES := {"win": [[BLOW, "win"], [0.66, "call"], [STAMPED, "knock"]], "loss": [[BLOW, "loss"], [0.82, "call"]],
		"tie": [[BLOW, "tie"], [0.50, "call"]]}
const PUFFS := 18
const SEAL := 58.0 # units across, and the room it takes on the winner's paper
## In page pixels. On a computer the paper stays behind the hub's result window, which is 440 wide at any size.
const WIDEST := 400.0
const PHONE := 500.0 # a canvas with a side up to this is a phone, upright or sideways: its paper is left as it was
const REACH := 100.0 # how far above or below the middle it may lie on a computer: the window is over the middle

var _moment := "" # "" while the match goes
var _words := ""
var _options := {}
var _at := Vector2.ZERO
var _age := 0.0
var _heard := 0 # how many of the cues have sounded
var _rest := {} # node -> {position, rotation, scale} as the table laid it
var _paper := Node2D.new()
var _puff := GradientTexture2D.new()


func _init() -> void:
	z_index = 22 # over the pieces and the words of the table
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	_puff.gradient = fade
	_puff.fill = GradientTexture2D.FILL_RADIAL
	_puff.fill_from = Vector2(0.5, 0.5)
	_puff.fill_to = Vector2(1.0, 0.5)
	_puff.width = 32
	_puff.height = 32
	_paper.draw.connect(_draw_paper)
	add_child(_paper)
	_paper.hide()


func _ready() -> void:
	set_process(is_running())


func is_running() -> bool:
	return not _moment.is_empty() and _age < LIFE[_moment]


## moment: "win", "loss" or "tie". words: plain, they may hold a name. at: the middle of the paper.
## Options: piece (the node that decided), others (nodes beside it), small (a line under the words), room (the
## widest the paper may be), motion (false: the last frame at once), sound (_sounds.play, or nothing on a
## replay). Without motion only the moment itself is heard.
## Returns the seconds until it rests.
func play(moment: String, words: String, at: Vector2, options := {}) -> float:
	assert(LIFE.has(moment), "no end called " + moment)
	stop()
	_moment = moment
	_words = words
	_options = options
	_heard = 0
	_age = 0.0 if options.get("motion", true) else LIFE[moment]
	place(at)
	if not is_running():
		_hear(BLOW)
	set_process(is_running())
	return LIFE[moment] - _age


## A new layout: the table has just put its nodes where they rest, and the paper goes here.
func place(at: Vector2) -> void:
	if _moment.is_empty():
		return
	_at = at
	_rest.clear()
	for node: Variant in [_options.get("piece")] + _options.get("others", []):
		if is_instance_valid(node):
			_rest[node] = {"position": node.position, "rotation": node.rotation, "scale": node.scale}
	_paper.show()
	_paper.queue_redraw()
	_pose()


func stop() -> void:
	for node: Variant in _rest:
		if is_instance_valid(node):
			for property: String in _rest[node]:
				node.set(property, _rest[node][property])
			if "lift" in node:
				node.lift = 0.0
	_rest.clear()
	_moment = ""
	_options = {}
	_paper.hide()
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	_age = minf(_age + delta, LIFE[_moment])
	_hear(_age)
	_pose()
	set_process(is_running())


func _hear(age: float) -> void:
	while _heard < CUES[_moment].size() and age >= CUES[_moment][_heard][0]:
		if _options.has("sound"):
			_options["sound"].call(CUES[_moment][_heard][1])
		_heard += 1


# --- the movement -------------------------------------------------------------

static func _part(age: float, from: float, seconds: float) -> float:
	return clampf((age - from) / seconds, 0.0, 1.0)


static func _slows(p: float) -> float: # it was thrown and the wood holds it
	return 1.0 - pow(1.0 - p, 3.0)


static func _falls(p: float) -> float: # it has weight
	return p * p * p


func _pose() -> void:
	var piece: Variant = _options.get("piece")
	var middle: Vector2 = _rest[piece]["position"] if _rest.has(piece) else _at
	var gives := _slows(_part(_age, BLOW, 0.2)) * float(ASIDE[_moment])
	for node: Variant in _rest:
		if not is_instance_valid(node):
			continue
		var rest: Dictionary = _rest[node]
		if node == piece:
			var high := _slows(_part(_age, 0.0, RAISED)) - _falls(_part(_age, RAISED, BLOW - RAISED))
			node.scale = rest["scale"] * (1.0 + high * (0.42 if _moment == "win" else 0.12))
			if "lift" in node: # a card's shadow runs away from it as it goes up
				node.lift = high
		else:
			var way: Vector2 = rest["position"] - middle
			way = Vector2.RIGHT if way.length() < 1.0 else way.normalized()
			node.position = rest["position"] + way * gives
			node.rotation = rest["rotation"] + signf(way.x + 0.01) * gives * 0.008
	_pose_paper()
	queue_redraw()


func _pose_paper() -> void:
	var p := _slows(_part(_age, THROWN[_moment], FLIGHT[_moment]))
	var from := {"win": Vector2(-60, 190), "loss": Vector2(0, -210), "tie": Vector2.ZERO}
	_paper.visible = p > 0.0
	_paper.position = _spot() + from[_moment] * (1.0 - p)
	_paper.rotation = TILT[_moment] + (1.0 - p) * (-0.35 if _moment == "win" else 0.0)
	var size := 1.0 + (1.0 - p) * (0.0 if _moment == "loss" else 0.25)
	if _moment == "win": # the stamp pushes the paper into the wood and lets go
		size -= 0.035 * sin(PI * _part(_age, STAMPED - 0.01, 0.14))
	_paper.scale = Vector2.ONE * size * _fit()
	if _moment == "win" and _age >= STAMPED - 0.1:
		_paper.queue_redraw()


static func computer(canvas: Vector2) -> bool:
	return minf(canvas.x, canvas.y) > PHONE


## The widest the paper may be, in design units: what the table gave, and on a computer no more than WIDEST.
static func capped(room: float, page_per_unit: float, canvas: Vector2) -> float:
	return minf(room, WIDEST / page_per_unit) if computer(canvas) else room


## Where the paper lies: where the table asked, and on a computer within reach of the window over the middle.
func _spot() -> Vector2:
	var ratio := DisplayServer.screen_get_scale()
	var canvas := get_viewport_rect().size
	if not computer(canvas / ratio):
		return _at
	var unit := global_scale.x / ratio # page px in a unit of the table
	var half := Vector2(maxf(0.0, WIDEST - _paper_size().x * _fit() * unit) / 2.0, REACH) / unit
	var middle := to_local(canvas / 2.0)
	return _at.clamp(middle - half, middle + half)


func _room() -> float:
	var ratio := DisplayServer.screen_get_scale()
	return capped(_options.get("room", 340.0), global_scale.x / ratio, get_viewport_rect().size / ratio)


## The letters shrink first, so the line under them keeps its size; words still past WIDEST at the smallest shrink
## whole on a computer, whatever room the table gave.
func _fit() -> float:
	var ratio := DisplayServer.screen_get_scale()
	if not computer(get_viewport_rect().size / ratio):
		return 1.0
	return minf(1.0, WIDEST * ratio / (_paper_size().x * global_scale.x))


# --- drawing ------------------------------------------------------------------

## Dust off the wood: out from under what fell, low and gone in a moment.
func _draw() -> void:
	if _moment != "win" or not is_running():
		return
	var piece: Variant = _options.get("piece")
	if _rest.has(piece):
		_dust(_rest[piece]["position"], _options.get("reach", Vector2(46, 64)), _age - BLOW, 1.0)
	else: # nobody slapped anything: the paper itself comes down
		_dust(_spot(), _paper_size() * _fit() / 2.0, _age - THROWN["win"] - 0.2, 0.7)


func _dust(at: Vector2, reach: Vector2, age: float, much: float) -> void:
	var p := age / 0.5
	if p <= 0.0 or p >= 1.0:
		return
	for i in PUFFS:
		var way := Vector2.from_angle(TAU * (i + 0.35 * (i % 3)) / PUFFS)
		# From the edge of the thing, not from its middle.
		var edge := way * minf(reach.x / maxf(absf(way.x), 0.01), reach.y / maxf(absf(way.y), 0.01))
		var size := (13.0 + 6.0 * (i % 4)) * (1.0 + 1.9 * _slows(p))
		var spot := at + edge + way * _slows(p) * (30.0 + 14.0 * (i % 3))
		draw_texture_rect(_puff, Rect2(spot - Vector2(size, size * 0.75), Vector2(size, size * 0.75) * 2.0), false,
				Color(DUST, 0.85 * much * (1.0 - p) * (1.0 - p)))


func _seal_room() -> float:
	return SEAL - 6.0 if _moment == "win" else 0.0


func _letter_size() -> int:
	var room := _room() - 44.0 - _seal_room()
	var wide := Wood.HEAVY.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
	return clampi(floori(56.0 * room / maxf(wide, 1.0)), 24, 56)


func _paper_size() -> Vector2:
	var letters := _letter_size()
	var small: String = _options.get("small", "")
	var wide := Wood.HEAVY.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	if small:
		wide = maxf(wide, Wood.FACE.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
	return Vector2(wide + 44.0 + _seal_room(), letters * 1.5 + (24.0 if small else 0.0))


func _draw_paper() -> void:
	if _moment.is_empty():
		return
	var size := _paper_size()
	var letters := _letter_size()
	var small: String = _options.get("small", "")
	Wood.slip(_paper, Rect2(-size / 2.0, size))
	var wide := Wood.HEAVY.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var base := letters * 0.33 - (12.0 if small else 0.0)
	_paper.draw_string(Wood.HEAVY, Vector2(-wide / 2.0 - _seal_room() / 2.0, base), _words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters,
			Wood.CHOICE if _moment == "win" else Wood.INK)
	if small:
		wide = Wood.FACE.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_paper.draw_string(Wood.FACE, Vector2(-wide / 2.0 - _seal_room() / 2.0, size.y / 2.0 - 14.0), small, HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
				Wood.INK)
	if _moment == "win" and _age >= STAMPED - 0.1:
		var p := _falls(_part(_age, STAMPED - 0.1, 0.1))
		_paper.draw_set_transform(Vector2(size.x / 2.0 - SEAL * 0.62, 2.0), 0.1,
				Vector2.ONE * lerpf(1.9, 1.0, p) * SEAL / STAMP.get_width())
		_paper.draw_texture(STAMP, -STAMP.get_size() / 2.0, Color(Wood.BRICK, 0.92 * p))
		_paper.draw_set_transform(Vector2.ZERO)
