extends Node2D
## The dominoes table. It decides no rule: it draws view, events and secret, and offers only the legal intents.

signal intent(seq: int, intent: Dictionary)
signal animated(seq: int)
signal failed(message: String)

const Model := preload("res://domino/model.gd")
const ChainLayout := preload("res://domino/chain_layout.gd")
const HandLayout := preload("res://domino/hand_layout.gd")
const Palette := preload("res://domino/palette.gd")
const TileView := preload("res://domino/tile_view.gd")

# Safe areas (ux.md): wide when the canvas is at least as wide as it is tall.
const WIDE := {
	"size": Vector2(800, 510), "chain": Rect2(60, 44, 600, 316), "tile": 40.0, "hand_x": 400.0,
	"hand_width": 780.0, "baseline": 444.0, "target": 58.0, "boneyard": Rect2(668, 24, 96, 116),
}
const TALL := {
	"size": Vector2(380, 500), "chain": Rect2(8, 56, 364, 296), "tile": 32.0, "hand_x": 190.0,
	"hand_width": 368.0, "baseline": 438.0, "target": 44.0, "boneyard": Rect2(268, 0, 108, 52),
}
const LIFT := 18.0
const DRAG_START := 8.0
const MOVE := 0.22
const PASS_HOLD := 0.6
const REVEAL_HOLD := 1.1

@onready var _board: Node2D = $Board
@onready var _underlay: Node2D = $Underlay
@onready var _tiles_root: Node2D = $Tiles
@onready var _overlay: Node2D = $Overlay

var _metrics := WIDE
var _view := {}
var _hand: Array = [] # tiles of this seat
var _spectating := true # no secret: hands stay face down
var _legal: Array[Dictionary] = []
var _seq := 0
var _your_seat: Variant = null
var _seats := {} # seat -> {name, connected}
var _turn_seats: Array = []
var _reduced := false

var _order: Array[int] = [] # hand keys, as the person arranged them
var _anchor := -1
var _last_play := -1
var _reveal := {}
var _reveal_shown := false
var _passed: Array[int] = []
var _pending := false
var _pending_key := -1
var _parked: Variant = null # where a dragged tile waits for the server
var _selected := -1
var _press := {}

var _nodes := {} # id -> TileView: tile key, or -1 - index for face-down hand tiles
var _reveal_nodes: Array[Node2D] = []
var _targets := {} # end -> Rect2
var _hits := {} # hand key -> Rect2
var _goals := {} # id -> where each tile rests
var _hand_top := 0.0
var _motion: Tween
var _settle_round := 0
var _bold := FontVariation.new()


func _ready() -> void:
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.8
	_underlay.draw.connect(_draw_underlay)
	_overlay.draw.connect(_draw_overlay)
	get_viewport().size_changed.connect(_resize)
	_resize()


func apply_settings(message: Dictionary) -> void:
	_reduced = message["reducedMotion"]


func apply_table(message: Dictionary) -> void:
	# A table message right after an update must not cut its animation short.
	var moved_seat: bool = typeof(message["yourSeat"]) != typeof(_your_seat) or message["yourSeat"] != _your_seat
	_your_seat = message["yourSeat"]
	_turn_seats = message["turnSeats"]
	_seats = {}
	for entry: Dictionary in message["seats"]:
		_seats[entry["seat"]] = entry
	if moved_seat:
		_relayout(false)
	elif is_node_ready():
		_overlay.queue_redraw()


func apply_update(message: Dictionary) -> void:
	var view := Model.view(message["view"])
	var secret := {}
	if message["secret"] != null:
		secret = Model.secret(message["secret"])
	if view.is_empty() or (message["secret"] != null and secret.is_empty()):
		failed.emit("malformed domino update")
		return
	var events := Model.events(message["events"])
	var moving: bool = message["animate"] and not _reduced

	_seq = message["seq"]
	_view = view
	_spectating = secret.is_empty()
	_hand = secret.get("hand", [])
	_legal.assign(secret.get("legal", []))
	_pending = false
	_pending_key = -1
	_parked = null
	_selected = -1
	_press = {}
	_reveal = {}
	_passed.clear()

	var chain_keys: Array = _view["chain"].map(Model.key)
	for event in events:
		match event["type"]:
			"play":
				_last_play = Model.key(event["tile"])
			"pass":
				if message["animate"]:
					_passed.append(event["seat"])
			"round_end":
				_reveal = event
	if not chain_keys.has(_last_play):
		_last_play = -1
	if not chain_keys.has(_anchor):
		_anchor = chain_keys[chain_keys.size() / 2] if not chain_keys.is_empty() else -1
	var held: Array = _hand.map(Model.key)
	_order = _order.filter(func(key: int) -> bool: return held.has(key))
	for key: int in held:
		if not _order.has(key):
			_order.append(key)

	_settle_round += 1
	_reveal_shown = not moving
	var none: Array[Dictionary] = []
	_relayout(moving, events if moving else none)
	if moving and not _reveal.is_empty():
		get_tree().create_timer(MOVE).timeout.connect(_show_reveal.bind(_settle_round))

	var hold := MOVE if moving else 0.0
	if message["animate"]:
		if not _passed.is_empty():
			hold = PASS_HOLD
		if not _reveal.is_empty():
			hold = MOVE + REVEAL_HOLD
	if hold > 0.0:
		get_tree().create_timer(hold).timeout.connect(_settle.bind(_settle_round, _seq))
	else:
		_settle.call_deferred(_settle_round, _seq)


func apply_rejected(message: Dictionary) -> void:
	if not _pending or message["seq"] != _seq:
		return
	var key := _pending_key
	_pending = false
	_pending_key = -1
	_parked = null
	_relayout(not _reduced)
	if not _reduced and _goals.has(key):
		# The tile goes back and shakes once.
		var rest: Vector2 = _goals[key]["position"]
		var shake: Tween = _nodes[key].create_tween()
		shake.tween_interval(MOVE)
		for offset: float in [-6.0, 6.0, -3.0, 0.0]:
			shake.tween_property(_nodes[key], "position", rest + Vector2(offset, 0), 0.04)


func apply_result(_message: Dictionary) -> void:
	# The hub shows the result; the table only stops offering moves.
	_press = {}
	_selected = -1
	if not _legal.is_empty():
		_legal.clear()
		_relayout(false)


func _settle(round_id: int, seq: int) -> void:
	if round_id != _settle_round:
		return
	_passed.clear()
	_overlay.queue_redraw()
	animated.emit(seq)


func _show_reveal(round_id: int) -> void:
	if round_id != _settle_round:
		return
	_reveal_shown = true
	_clear_reveal()
	_build_reveal()
	_overlay.queue_redraw()


# --- layout -----------------------------------------------------------------

func _resize() -> void:
	var canvas := get_viewport_rect().size
	if canvas.x <= 0.0 or canvas.y <= 0.0:
		return
	_metrics = WIDE if canvas.x >= canvas.y else TALL
	var design: Vector2 = _metrics["size"]
	var unit := minf(canvas.x / design.x, canvas.y / design.y)
	scale = Vector2.ONE * unit
	position = (canvas - design * unit) / 2.0
	_board.visible_area = Rect2(-position / unit, canvas / unit)
	_press = {}
	_relayout(false)


func _is_wide() -> bool:
	return _metrics == WIDE


func _can_act() -> bool:
	return not _pending and not _legal.is_empty()


func _offers(type: String) -> bool:
	return _can_act() and _legal.any(func(entry: Dictionary) -> bool: return entry["type"] == type)


func _plays_of(key: int) -> Array:
	if not _can_act():
		return []
	return _legal.filter(func(entry: Dictionary) -> bool:
		return entry["type"] == "play" and Model.key(entry["tile"]) == key)


## Seats from the bottom one (this person's, or the first for spectators), in turn order.
func _seating() -> Array:
	var players: Array = _view.get("players", [])
	for i in players.size():
		if players[i]["seat"] == _your_seat:
			return players.slice(i) + players.slice(0, i)
	return players


## seat -> {center, upright}: where each other seat's tile count sits, matching the hub's plates.
func _chips() -> Dictionary:
	var others := _seating().slice(1)
	var places: Array = []
	if _is_wide():
		var left := [Vector2(30, 210), true]
		var top := [Vector2(360, 22), false]
		var right := [Vector2(770, 210), true]
		places = [[top], [left, right], [left, top, right]][clampi(others.size() - 1, 0, 2)]
	else:
		var xs: Array = [[190.0], [70.0, 200.0], [42.0, 128.0, 214.0]][clampi(others.size() - 1, 0, 2)]
		places = xs.map(func(x: float) -> Array: return [Vector2(x, 26), false])
	var chips := {}
	for i in mini(others.size(), places.size()):
		chips[others[i]["seat"]] = {"center": places[i][0], "upright": places[i][1], "player": others[i]}
	return chips


func _relayout(animate: bool, events: Array[Dictionary] = []) -> void:
	if not is_node_ready():
		return
	_targets = {}
	_hits = {}
	_goals = {}
	_clear_reveal()
	if _view.is_empty():
		return
	var goals := {} # id -> {position, width, rotation, values, ring, dim}
	var wide := _is_wide()
	var seating := _seating()

	var hand_keys: Array = _order.duplicate()
	var backs := 0
	if _spectating and not seating.is_empty() and not seating[0]["out"]:
		backs = seating[0]["tiles"]
	var count := hand_keys.size() if not _spectating else backs
	var hand := HandLayout.layout(count, wide, _metrics["hand_x"], _metrics["hand_width"], _metrics["baseline"])
	_hand_top = hand["top"]

	var faces := {}
	for tile: Array in _hand:
		faces[Model.key(tile)] = tile
	var my_plays := _offers("play")
	for i in count:
		var slot: Vector2 = hand["slots"][i]
		var width: float = hand["width"]
		if _spectating:
			goals[-1 - i] = _goal(slot, width, 0.0, [], Color.TRANSPARENT, false)
			continue
		var key: int = hand_keys[i]
		var lift := _lift_of(key)
		var playable := not _plays_of(key).is_empty()
		var goal := _goal(slot - Vector2(0, lift), width, 0.0, faces[key],
				Palette.TURN if playable else Color.TRANSPARENT, my_plays and not playable)
		if key == _pending_key and _parked != null:
			goal["position"] = _parked["position"]
			goal["rotation"] = _parked["rotation"]
			goal["width"] = _parked["width"]
		goals[key] = goal
		var reach := maxf(width, minf(_metrics["target"], width + 2.0))
		_hits[key] = Rect2(slot.x - reach / 2.0, slot.y - width - lift, reach, 2.0 * width + lift)

	var chain: Array = _view["chain"]
	var area: Rect2 = _metrics["chain"]
	area.size.y = minf(area.size.y, _hand_top - LIFT - 8.0 - area.position.y)
	var anchor := 0
	for i in chain.size():
		if Model.key(chain[i]) == _anchor:
			anchor = i
	var layout := ChainLayout.layout(chain, anchor, area, _metrics["tile"])
	_targets = {"left": layout["left"], "right": layout["right"]}
	for i in chain.size():
		var piece: Dictionary = layout["tiles"][i]
		var key := Model.key(chain[i])
		goals[key] = _goal(piece["center"], piece["width"], piece["axis"].angle() - PI / 2.0, chain[i],
				Palette.LAST if key == _last_play else Color.TRANSPARENT, false)

	_goals = goals
	_move_tiles(goals, events, animate)
	_build_reveal()
	_underlay.queue_redraw()
	_overlay.queue_redraw()


func _lift_of(key: int) -> float:
	if key == _selected:
		return LIFT + 8.0
	return LIFT if not _plays_of(key).is_empty() else 0.0


static func _goal(at: Vector2, width: float, angle: float, values: Array, ring: Color, dim: bool) -> Dictionary:
	return {"position": at, "width": width, "rotation": angle, "values": values, "ring": ring, "dim": dim}


func _move_tiles(goals: Dictionary, events: Array[Dictionary], animate: bool) -> void:
	if _motion:
		_motion.kill()
		_motion = null
	for id: int in _nodes.keys():
		if not goals.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)

	var chips := _chips()
	var deck: Vector2 = _metrics["boneyard"].get_center()
	var sources := {} # tile key -> seat that played it
	for event in events:
		if event["type"] == "play":
			sources[Model.key(event["tile"])] = event["seat"]
		elif event["type"] == "draw" and chips.has(event["seat"]):
			_fly_back(deck, chips[event["seat"]]["center"])

	for id: int in goals:
		var goal: Dictionary = goals[id]
		var node: Node2D = _nodes.get(id)
		var fresh := node == null
		if fresh:
			node = TileView.new()
			_tiles_root.add_child(node)
			_nodes[id] = node
		node.set_values(goal["values"])
		node.ring = goal["ring"]
		node.modulate = Color(0.66, 0.66, 0.66) if goal["dim"] else Color.WHITE
		node.z_index = 0
		var size := TileView.scale_for(goal["width"])
		# The nearest equivalent angle, so that a tile never spins the long way round.
		var angle: float = node.rotation + angle_difference(node.rotation, goal["rotation"])
		if fresh and animate:
			var from: Variant = null
			if sources.has(id):
				var seat: int = sources[id]
				from = chips[seat]["center"] if chips.has(seat) else Vector2(_metrics["hand_x"], _metrics["baseline"])
			elif _hits.has(id) and events.any(func(event: Dictionary) -> bool: return event["type"] == "draw"):
				from = deck
			if from != null:
				node.position = from
				node.rotation = 0.0
				node.scale = size * 0.5
				fresh = false
				angle = goal["rotation"]
		if fresh or not animate:
			node.position = goal["position"]
			node.rotation = goal["rotation"]
			node.scale = size
		elif not (node.position.is_equal_approx(goal["position"]) and node.scale.is_equal_approx(size)
				and is_equal_approx(node.rotation, angle)):
			if not _motion:
				_motion = create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_motion.tween_property(node, "position", goal["position"], MOVE)
			_motion.tween_property(node, "rotation", angle, MOVE)
			_motion.tween_property(node, "scale", size, MOVE)


## A face-down tile going from the boneyard to another seat.
func _fly_back(from: Vector2, to: Vector2) -> void:
	var node: Node2D = TileView.new()
	node.position = from
	node.scale = TileView.scale_for(24.0)
	_overlay.add_child(node)
	var tween := node.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(node, "position", to, MOVE)
	tween.tween_callback(node.queue_free)


func _clear_reveal() -> void:
	for node in _reveal_nodes:
		node.queue_free()
	_reveal_nodes.clear()


func _reveal_panel() -> Rect2:
	var area: Rect2 = _metrics["chain"]
	var width := minf(560.0 if _is_wide() else 364.0, area.size.x)
	var height: float = 48.0 + 52.0 * _reveal["hands"].size()
	return Rect2(area.get_center() - Vector2(width, height) / 2.0, Vector2(width, height))


func _reveal_row(panel: Rect2, index: int) -> Rect2:
	return Rect2(panel.position.x + 6, panel.position.y + 42 + 52 * index, panel.size.x - 12, 48)


func _build_reveal() -> void:
	if _reveal.is_empty() or not _reveal_shown:
		return
	var panel := _reveal_panel()
	var names := 124.0 if _is_wide() else 84.0
	for i in _reveal["hands"].size():
		var row := _reveal_row(panel, i)
		var held: Array = _reveal["hands"][i]["tiles"]
		var room := row.size.x - names - 64.0
		var step := minf(24.0, room / maxi(held.size(), 1))
		for j in held.size():
			var node: Node2D = TileView.new()
			node.set_values(held[j])
			node.position = Vector2(row.position.x + names + step * (j + 0.5), row.get_center().y)
			node.scale = TileView.scale_for(minf(step - 2.0, 20.0))
			_overlay.add_child(node)
			_reveal_nodes.append(node)


# --- drawing ----------------------------------------------------------------

## Text is rasterized at its on-screen size, so that it stays sharp at any scale.
func _text(canvas: CanvasItem, at: Vector2, text: String, size: float, color: Color, align := 0) -> void:
	var pixels := maxi(1, roundi(size * scale.x))
	var width := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	canvas.draw_set_transform(at, 0.0, Vector2.ONE / scale.x)
	var start := Vector2(-width / 2.0 * (1 + align), (_bold.get_ascent(pixels) - _bold.get_descent(pixels)) / 2.0)
	canvas.draw_string(_bold, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)
	canvas.draw_set_transform(Vector2.ZERO)


func _panel(canvas: CanvasItem, rect: Rect2, fill: Color, border := Color.TRANSPARENT, border_width := 0) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(6)
	canvas.draw_style_box(box, rect)


func _back(canvas: CanvasItem, center: Vector2, width: float, alpha := 1.0) -> void:
	var rect := Rect2(center - Vector2(width / 2.0, width), Vector2(width, width * 2.0))
	_panel(canvas, rect, Color(Palette.BACK, alpha), Color(Palette.BACK_LINE, alpha), 2)


func _draw_underlay() -> void:
	if _view.is_empty():
		return
	if _view["mode"] == "draw":
		var spot: Rect2 = _metrics["boneyard"]
		var left: int = _view["boneyard"]
		# Backs above the count, both centred in the spot.
		var width := 28.0 if _is_wide() else 12.0
		var center := Vector2(spot.get_center().x, spot.position.y + width + 6.0)
		for i in mini(left, 4):
			_back(_underlay, center + Vector2((i - 1.5) * width / 4.0, 0), width)
		var label := Vector2(center.x, spot.end.y - (14.0 if _is_wide() else 11.0))
		_text(_underlay, label, "Monte: %d" % left, 18.0 if _is_wide() else 14.0, Palette.TEXT)
		if _offers("draw"):
			_panel(_underlay, spot.grow(-1), Color(Palette.TURN, 0.12), Palette.TURN, 4)
	if _offers("pass"):
		var button := _pass_rect()
		_panel(_underlay, button, Palette.TURN)
		_text(_underlay, button.get_center(), "Passar", 18.0, Palette.INK)
	if _offers("play"):
		var dragged: int = _press["key"] if _press.get("dragging", false) else _selected
		for end: String in _targets:
			var usable := _legal.any(func(entry: Dictionary) -> bool:
				return entry["type"] == "play" and entry["end"] == end \
						and (dragged < 0 or Model.key(entry["tile"]) == dragged))
			if usable:
				_dashed(_underlay, _targets[end])


func _dashed(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, Color(Palette.TURN, 0.18))
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		canvas.draw_dashed_line(corners[i], corners[(i + 1) % 4], Palette.TURN, 3.0, 9.0, true, true)


func _pass_rect() -> Rect2:
	var spot: Rect2 = _metrics["boneyard"]
	var height := 58.0 if _is_wide() else 46.0
	return Rect2(spot.get_center() - Vector2(spot.size.x - 8, height) / 2.0, Vector2(spot.size.x - 8, height))


func _draw_overlay() -> void:
	if _view.is_empty():
		return
	var chips := _chips()
	for seat: int in chips:
		_draw_chip(seat, chips[seat])
	for seat in _passed:
		var at := Vector2(_metrics["hand_x"], _hand_top - LIFT - 20.0)
		if chips.has(seat):
			var chip: Dictionary = chips[seat]
			var beside := Vector2(70 if chip["center"].x < 100 else -70, 0)
			at = chip["center"] + (beside if chip["upright"] else Vector2(0, 40))
		_panel(_overlay, Rect2(at - Vector2(36, 14), Vector2(72, 28)), Palette.TEXT)
		_text(_overlay, at, "Passou", 17.5, Palette.INK)
	if not _reveal.is_empty() and _reveal_shown:
		_draw_reveal()


func _draw_chip(seat: int, chip: Dictionary) -> void:
	var player: Dictionary = chip["player"]
	var center: Vector2 = chip["center"]
	var upright: bool = chip["upright"]
	var connected: bool = _seats.get(seat, {}).get("connected", true)
	var alpha := 1.0 if connected and not player["out"] else 0.45
	var size := Vector2(52, 84) if upright else Vector2(78, 44)
	var turn := _turn_seats.has(seat)
	_panel(_overlay, Rect2(center - size / 2.0, size), Color(Palette.INK, 0.82 * alpha),
			Palette.TURN if turn else Color.TRANSPARENT, 4 if turn else 0)
	var label := "saiu" if player["out"] else "×%d" % player["tiles"]
	var color := Color(Palette.TEXT, alpha)
	if upright:
		_back(_overlay, center + Vector2(0, -15), 22.0, alpha)
		_text(_overlay, center + Vector2(0, 24), label, 18.0, color)
	else:
		_back(_overlay, center + Vector2(-22, 0), 15.0, alpha)
		_text(_overlay, center + Vector2(13, 0), label, 18.0, color)


func _draw_reveal() -> void:
	var panel := _reveal_panel()
	_panel(_overlay, panel, Color(Palette.INK, 0.94))
	var title := "Mesa fechada" if _reveal["reason"] == "blocked" else "Fim da rodada"
	_text(_overlay, Vector2(panel.get_center().x, panel.position.y + 21), title, 18.0, Palette.TEXT)
	for i in _reveal["hands"].size():
		var hand: Dictionary = _reveal["hands"][i]
		var row := _reveal_row(panel, i)
		if _reveal["winners"].has(hand["seat"]):
			_panel(_overlay, row, Color(Palette.GOLD, 0.14), Palette.GOLD, 2)
		_text(_overlay, Vector2(row.position.x + 8, row.get_center().y), _name_of(hand["seat"]), 17.5, Palette.TEXT, -1)
		var pips: int = hand["pips"]
		_text(_overlay, Vector2(row.end.x - 8, row.get_center().y), "%d pts" % pips, 17.5, Palette.TEXT, 1)


## Names are user input: drawn as plain text, on one line, shortened.
func _name_of(seat: int) -> String:
	if seat == _your_seat:
		return "Você"
	var shown: String = _seats.get(seat, {}).get("name", "Lugar %d" % (seat + 1))
	shown = shown.replace("\n", " ")
	var limit := 12 if _is_wide() else 8
	return shown if shown.length() <= limit else shown.left(limit - 1) + "…"


# --- input (touch arrives as emulated mouse events) -------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _view.is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = (event.position - position) / scale.x
		if event.pressed:
			_press_at(at)
		else:
			_release_at(at, event.canceled)
	elif event is InputEventMouseMotion and not _press.is_empty():
		_drag_to((event.position - position) / scale.x)


func _press_at(at: Vector2) -> void:
	if not _press.is_empty():
		_press = {}
		_relayout(false)
	for key: int in _hits:
		if _hits[key].has_point(at):
			if key != _pending_key:
				_press = {"key": key, "start": at, "dragging": false}
			return
	if _offers("draw") and _metrics["boneyard"].has_point(at):
		_send({"type": "draw"}, -1)
	elif _offers("pass") and _pass_rect().has_point(at):
		_send({"type": "pass"}, -1)
	elif _selected >= 0:
		var play := _play_at(_selected, at)
		if not play.is_empty():
			_send(play, _selected)


func _drag_to(at: Vector2) -> void:
	var key: int = _press["key"]
	if not _press["dragging"]:
		if at.distance_to(_press["start"]) < DRAG_START:
			return
		_press["dragging"] = true
		if _motion:
			_motion.kill()
			_motion = null
		_underlay.queue_redraw()
	if _nodes.has(key):
		_nodes[key].position = at
		_nodes[key].z_index = 5


func _release_at(at: Vector2, canceled: bool) -> void:
	if _press.is_empty():
		return
	var key: int = _press["key"]
	var dragged: bool = _press["dragging"]
	_press = {}
	if canceled:
		_relayout(not _reduced)
	elif dragged:
		var play := _play_at(key, at)
		if not play.is_empty():
			var target: Rect2 = _targets[play["end"]]
			var across := target.size.x > target.size.y
			_parked = {"position": target.get_center(), "rotation": PI / 2.0 if across else 0.0,
					"width": minf(target.size.x, target.size.y)}
			_send(play, key)
			return
		if at.y >= _hand_top - LIFT:
			_reorder(key, at)
		_relayout(not _reduced)
	else:
		var plays := _plays_of(key)
		if plays.size() == 1:
			_send(plays[0], key)
		elif plays.size() > 1:
			_selected = -1 if _selected == key else key
			_relayout(not _reduced)


## The legal play of this tile whose end target is under the point, or {}.
func _play_at(key: int, at: Vector2) -> Dictionary:
	var best := {}
	var distance := INF
	var minimum: float = _metrics["target"]
	for play: Dictionary in _plays_of(key):
		var rect: Rect2 = _targets[play["end"]]
		rect = rect.grow_individual(
				maxf(0.0, minimum - rect.size.x) / 2.0 + 8.0, maxf(0.0, minimum - rect.size.y) / 2.0 + 8.0,
				maxf(0.0, minimum - rect.size.x) / 2.0 + 8.0, maxf(0.0, minimum - rect.size.y) / 2.0 + 8.0)
		var gap: float = at.distance_to(_targets[play["end"]].get_center())
		if rect.has_point(at) and gap < distance:
			best = play
			distance = gap
	return best


func _reorder(key: int, at: Vector2) -> void:
	var nearest := key
	var distance := INF
	for other: int in _hits:
		var gap := at.distance_to(_hits[other].get_center())
		if gap < distance:
			nearest = other
			distance = gap
	var to := _order.find(nearest)
	_order.erase(key)
	_order.insert(to, key)


func _send(play: Dictionary, key: int) -> void:
	_pending = true
	_pending_key = key
	_selected = -1
	intent.emit(_seq, play.duplicate(true))
	_relayout(not _reduced)
