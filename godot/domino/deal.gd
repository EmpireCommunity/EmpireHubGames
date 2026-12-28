extends Node2D
## A new hand in the open middle: the 28 tiles come together face down, are stirred with two hands and are dealt one
## at a time. It decides nothing: the table says where each tile was and where it goes. One clock moves them all.

signal finished

const TileView := preload("res://domino/tile_view.gd")

const TILES := 28
const GATHER := 0.35
const SHUFFLE := 0.9 # as the card tables' pile: long enough to be seen
const FLIGHT := 0.3
const GAP := 0.07 # the most between two tiles of a deal
const SPAN := 0.8 # from the first tile to the last: the server holds 5 s after a hand of pairs
const FLIP := 0.12 # a tile of your hand turning up where it lands

var art: Node # tile_art.gd of the table
var _plan: Array = [] # per tile, the top of the heap last: {from, to, rotation, width, node, fade}
var _backs: Array[Node2D] = []
var _middle := Vector2.ZERO
var _width := 0.0
var _gather := 0.0
var _tween: Tween


func _init(tile_art: Node) -> void:
	art = tile_art


static func gap(tiles: int) -> float:
	return minf(GAP, SPAN / maxf(tiles - 1, 1.0))


## From the first move to the last tile turned up, so many of them dealt to hands.
static func length(dealt: int, gathered: bool) -> float:
	return (GATHER if gathered else 0.0) + SHUFFLE + gap(dealt) * maxi(dealt - 1, 0) + FLIGHT + FLIP


## Whose each dealt tile is, one at a time around the table. counts: [[seat, tiles]] in playing order.
static func turns(counts: Array) -> Array:
	var out := []
	for i in TILES:
		for entry: Array in counts:
			if i < entry[1]:
				out.append(entry[0])
	return out


## `deals` go first, in their order; `rest` leave together with the last of them. Each is {to, rotation, width, node,
## fade}: node is the table's own tile, shown when this one lands on it. `from` are the poses of the hand that was on
## the table, as {position, rotation}; empty when there was none. Returns how long it takes.
func play(deals: Array, rest: Array, from: Array, middle: Vector2, width: float) -> float:
	stop()
	_middle = middle
	_width = width
	_gather = 0.0 if from.is_empty() else GATHER
	var every := gap(deals.size())
	var plan := []
	for k in deals.size():
		plan.append(deals[k].merged({"leaves": every * k}))
	for entry: Dictionary in rest:
		plan.append(entry.merged({"leaves": every * maxi(deals.size() - 1, 0)}))
	plan.reverse() # the first dealt lies on top
	_plan = plan
	for i in _plan.size():
		var back := TileView.new(art)
		back.rest_width = width
		add_child(back)
		_backs.append(back)
		if _plan[i]["node"]:
			_plan[i]["node"].visible = false
		if i < from.size():
			_plan[i]["from"] = from[i]
	var total := length(deals.size(), _gather > 0.0)
	_at(0.0)
	_tween = create_tween()
	_tween.tween_method(_at, 0.0, total, total)
	_tween.tween_callback(func() -> void:
		stop()
		finished.emit())
	return total


func running() -> bool:
	return _tween != null


## Over or cut short: the table's own tiles are all there, and these are gone.
func stop() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	for i in _backs.size():
		var node: Node2D = _plan[i]["node"]
		if is_instance_valid(node):
			node.visible = true
			node.scale = TileView.scale_for(_plan[i]["width"])
		_backs[i].queue_free()
	_backs.clear()
	_plan = []


func _at(time: float) -> void:
	var dealing := time - _gather - SHUFFLE
	for i in _backs.size():
		var entry: Dictionary = _plan[i]
		var back := _backs[i]
		var size := TileView.scale_for(_width)
		back.lift = 0.0
		if time < _gather:
			var t := smoothstep(0.0, 1.0, time / _gather)
			var lay := _slot(i)
			var start: Dictionary = entry.get("from", lay)
			back.position = start["position"].lerp(lay["position"], t)
			back.rotation = lerp_angle(start["rotation"], lay["rotation"], t)
			back.scale = size
		elif dealing < entry["leaves"]:
			var lay := _wash(i, clampf((time - _gather) / SHUFFLE, 0.0, 1.0))
			back.position = lay["position"]
			back.rotation = lay["rotation"]
			back.scale = size
		else:
			var t := ease(clampf((dealing - entry["leaves"]) / FLIGHT, 0.0, 1.0), 0.4)
			var lay := _wash(i, 1.0)
			back.position = lay["position"].lerp(entry["to"], t)
			back.rotation = lerp_angle(lay["rotation"], entry["rotation"], t)
			back.scale = size.lerp(TileView.scale_for(entry["width"]), t)
			back.lift = sin(PI * t) * 0.6
			back.modulate.a = 1.0 - (smoothstep(0.6, 1.0, t) if entry["fade"] else 0.0)
			var turned: float = (dealing - entry["leaves"] - FLIGHT) / FLIP
			var node: Node2D = entry["node"]
			if node and turned >= 0.0:
				back.hide()
				node.visible = true
				var full := TileView.scale_for(entry["width"])
				# A face of your hand turns up across its short side; a back only comes to rest.
				node.scale = full if node.values.is_empty() else Vector2(full.x * clampf(turned, 0.05, 1.0), full.y)


## A place in the loose heap: seven across, four down, none quite straight.
func _slot(index: int) -> Dictionary:
	var at := Vector2(index % 7 - 3, index / 7 - 1.5) * _width * 1.7
	at += Vector2(_random(index, 1) - 0.5, _random(index, 2) - 0.5) * _width * 0.9
	return {"position": _middle + at, "rotation": _random(index, 3) * TAU}


## Two passes of two hands: every tile goes to another place in the heap, each half of it turning its own way.
func _wash(index: int, t: float) -> Dictionary:
	var places := [index, (index * 11 + 5) % TILES, (index * 17 + 3) % TILES]
	var pass_at := mini(int(t * 2.0), 1)
	var u := smoothstep(0.0, 1.0, t * 2.0 - pass_at)
	var a := _slot(places[pass_at])
	var b := _slot(places[pass_at + 1])
	var way := -1.0 if a["position"].x < _middle.x else 1.0
	var from: Vector2 = a["position"] - _middle
	var to: Vector2 = b["position"] - _middle
	return {
		"position": _middle + from.lerp(to, u).rotated(way * 1.3 * sin(PI * u)),
		"rotation": lerp_angle(a["rotation"], b["rotation"], u) + way * PI * u,
	}


static func _random(index: int, salt: int) -> float:
	return fposmod(sin(index * 12.9898 + salt * 78.233) * 43758.5453, 1.0)
