extends "res://shared/game_table.gd"
## The ludo table, the same for both modes. It decides no rule: it draws view and events, and offers to roll or to move
## one of the pawns the server names.

const Model := preload("res://ludo/model.gd")
const Geometry := preload("res://ludo/geometry.gd")
const Art := preload("res://ludo/art.gd")
const Board := preload("res://ludo/board.gd")
const Pawn := preload("res://ludo/pawn.gd")
const Die := preload("res://ludo/die.gd")
const Baked := preload("res://baked.gd")

# Safe areas: the board, the die beside it (wide) or under it (tall), and a line saying why a turn passed.
const WIDE := {
	"size": Vector2(800, 510), "origin": Vector2(155.5, 10.5), "cell": 32.6, "die": Vector2(724, 244), "side": 80.0,
	"note": Vector2(724, 322), "symbol": Vector2(724, 160),
}
const TALL := {
	"size": Vector2(380, 500), "origin": Vector2(7, 46), "cell": 24.4, "die": Vector2(190, 456), "side": 56.0,
	"note": Vector2(190, 22), "symbol": Vector2(122, 456),
}
const STEP := 0.15 # one cell of a move
const LONG_MOVE := 1.2 # a move of many cells shortens its steps
const HOME_AGAIN := 0.45
const SETTLE := 0.12
const PASSED := {"no_move": "Sem jogada", "three_sixes": "Três 6: passa"}

@onready var _underlay: Node2D = $Underlay
@onready var _pawns: Node2D = $Pawns
@onready var _overlay: Node2D = $Overlay

var _metrics: Dictionary = WIDE
var _view := {}
var _turns := 0
var _nodes := {} # "seat:pawn" -> Pawn
var _die := Die.new()
var _face := 0 # the last number the server sent: where the die rests
var _motion: Tween
var _busy := false # the last update is still being shown
var _cheer := false # the match ended while the winning move was still being shown
var _note := ""
var _board := Board.new()
var _board_art: Node2D


func _ready() -> void:
	add_child(_board)
	_board_art = Baked.new(_board)
	add_child(_board_art)
	move_child(_board_art, 0)
	add_child(_die)
	move_child(_die, _pawns.get_index())
	_underlay.draw.connect(_draw_underlay)
	_overlay.draw.connect(_draw_overlay)
	super()


func apply_result(message: Dictionary) -> void:
	super(message)
	_redraw()


## While the winning move is still being walked, the end waits for it.
func _play_end() -> void:
	_cheer = _busy
	if not _busy:
		super()


func _play_cheer() -> void:
	if _cheer:
		_play_end()


func _design_size() -> Vector2:
	_metrics = WIDE if _wide else TALL
	return _metrics["size"]


func _set_visible_area(area: Rect2) -> void:
	_board.visible_area = area
	_board_art.fit(area, scale.x)


func _accepts_input() -> bool:
	return not _view.is_empty()


func apply_update(message: Dictionary) -> void:
	var view := Model.view(message["view"])
	var secret := {}
	if message["secret"] != null:
		secret = Model.secret(message["secret"])
	if view.is_empty() or (message["secret"] != null and secret.is_empty()):
		failed.emit("malformed ludo update")
		return
	var events := Model.events(message["events"])
	_stop_motion()
	for event: Dictionary in events:
		if event["type"] == "roll":
			_face = event["value"]
	if view["die"] > 0:
		_face = view["die"]
	_seq = message["seq"]
	_forget_result(_seq)
	_cheer = false
	_view = view
	_legal = []
	if not secret.is_empty():
		if secret["roll"]:
			_legal.append("roll")
		_legal.append_array(secret["pawns"])
	_pending = false
	_note = ""
	_settle_round += 1
	_turns = _turns_of_view()
	_place_board()
	_place_die()

	var duration := 0.0
	if message["animate"] and not _reduced:
		duration = _play(events)
	else:
		_arrange(0.0)
		_show_still(events)
		if message["animate"]:
			_sound_still(events)
	_busy = duration > 0.0
	_redraw()
	_settle_after(duration, _seq)


func _on_settled() -> void:
	_busy = false
	_play_cheer()
	_place_die()
	_die_at_rest()
	_redraw()


func _refresh(_animate: bool) -> void:
	if not is_node_ready():
		return
	_stop_motion()
	_place_die()
	if not _view.is_empty():
		_turns = _turns_of_view()
		_busy = false
		_die_at_rest()
		_arrange(0.0)
	_place_board()
	_redraw()


func _place_die() -> void:
	_die.position = _metrics["die"]
	_die.scale = Vector2.ONE * _die_scale()
	_die.rotation = 0.0


func _on_table_changed() -> void:
	_redraw()


func _on_rejected() -> void:
	_redraw()
	if not _reduced:
		_shake(_die, _metrics["die"], 0.0)


func _place_board() -> void:
	_board.place(_metrics["origin"], _metrics["cell"], _turns)


## This person's yard stands at the bottom left; who watches sees the board as it is.
func _turns_of_view() -> int:
	var mine := Model.player(_view["players"], _your_seat)
	return 0 if mine.is_empty() else Geometry.turns_for(mine["colour"])


# --- places -------------------------------------------------------------------

func _point(grid: Vector2) -> Vector2:
	return _metrics["origin"] + Geometry.turned_point(grid, _turns) * _metrics["cell"]


func _cell_center(colour: int, pos: int) -> Vector2:
	return _point(Vector2(Geometry.cell(colour, pos)) + Vector2(0.5, 0.5))


## Yards turn with the board; what is inside one stays upright.
func _yard_center(colour: int) -> Vector2:
	return _point(Vector2(Geometry.yard(colour)) + Vector2(3, 3))


func _yard_spot(colour: int, pawn: int) -> Vector2:
	return _yard_center(colour) + Vector2(-1.0 if pawn % 2 == 0 else 1.0, -1.2 if pawn < 2 else 0.5) * _metrics["cell"]


## Where a pawn that got there waits, in its colour's triangle of the centre.
func _centre_spot(colour: int, pawn: int) -> Vector2:
	return _point(Geometry.turned_point(Vector2(6.42, 6.66 + 0.56 * pawn), colour))


## {pawns: {key -> {at, radius, colour}}, piles: [{at, count}]} for every pawn on the board and the piled ones.
func _layout() -> Dictionary:
	var cell: float = _metrics["cell"]
	var pawns := {}
	var shared := {} # grid cell -> {colour -> [keys]}
	for player: Dictionary in _view["players"]:
		if player["out"]:
			continue
		var colour: int = player["colour"]
		for i in player["pawns"].size():
			var key := "%d:%d" % [player["seat"], i]
			var pos: int = player["pawns"][i]
			if pos < 0:
				pawns[key] = {"at": _yard_spot(colour, i), "radius": cell * 0.62, "colour": colour}
			elif pos == Geometry.CENTRE:
				pawns[key] = {"at": _centre_spot(colour, i), "radius": cell * 0.3, "colour": colour}
			else:
				var grid := Geometry.cell(colour, pos)
				if not shared.has(grid):
					shared[grid] = {}
				if not shared[grid].has(colour):
					shared[grid][colour] = []
				shared[grid][colour].append(key)
				pawns[key] = {"colour": colour, "grid": grid}
	var piles: Array = []
	for grid: Vector2i in shared:
		var colours: Array = shared[grid].keys()
		colours.sort()
		# Up to four pawns each have their own place; more than that stand by colour, with a count.
		var places: Array = []
		for colour: int in colours:
			places.append_array(shared[grid][colour].map(func(key: String) -> Array: return [key]))
		if places.size() > 4:
			places = colours.map(func(colour: int) -> Array: return shared[grid][colour])
		var middle := _point(Vector2(grid) + Vector2(0.5, 0.5))
		for i in places.size():
			var offset := Vector2.ZERO
			var radius := cell * 0.44
			if places.size() == 2:
				offset = Vector2(-0.2, -0.2) if i == 0 else Vector2(0.2, 0.2)
				radius = cell * 0.34
			elif places.size() > 2:
				offset = Vector2(-0.23 if i % 2 == 0 else 0.23, -0.23 if i < 2 else 0.23)
				radius = cell * 0.29
			for key: String in places[i]:
				pawns[key].merge({"at": middle + offset * cell, "radius": radius})
			if places[i].size() > 1:
				piles.append({"at": middle + offset * cell * 1.85, "count": places[i].size()})
	return {"pawns": pawns, "piles": piles}


func _node(key: String, colour: int) -> Node2D:
	if not _nodes.has(key):
		var node := Pawn.new()
		node.colour = colour
		_pawns.add_child(node)
		_nodes[key] = node
	_nodes[key].colour = colour
	return _nodes[key]


## Puts every pawn where the view has it, in `seconds`.
func _arrange(seconds: float) -> void:
	var places: Dictionary = _layout()["pawns"]
	for key: String in _nodes.keys():
		if not places.has(key):
			_nodes[key].queue_free()
			_nodes.erase(key)
	for key: String in places:
		var place: Dictionary = places[key]
		var fresh := not _nodes.has(key)
		var node := _node(key, place["colour"])
		var size: Vector2 = Vector2.ONE * (place["radius"] / Pawn.RADIUS)
		node.z_index = 0
		node.modulate.a = 1.0
		if seconds > 0.0 and not fresh:
			var tween := _feedback_tween(node)
			tween.tween_property(node, "position", place["at"], seconds)
			tween.parallel().tween_property(node, "scale", size, seconds)
		else:
			node.position = place["at"]
			node.scale = size


# --- showing an update ----------------------------------------------------------

func _stop_motion() -> void:
	_stop_feedback()
	if _motion:
		_motion.kill()
		_motion = null
	_sounds.hush()
	_die.value = _face # a roll cut short must not leave a passing face


func _die_scale() -> float:
	return _metrics["side"] / Die.SIDE


## The colour of whoever plays now, showing the last number.
func _die_at_rest() -> void:
	var turn := Model.player(_view["players"], _view["turn"])
	if not turn.is_empty():
		_die.colour = turn["colour"]
	_die.value = _face


## Without motion: the last number rolled and why a turn passed.
func _show_still(events: Array) -> void:
	_die_at_rest()
	for event: Dictionary in events:
		if event["type"] == "pass":
			_note = PASSED[event["reason"]]


func _sound_still(events: Array) -> void:
	for event: Dictionary in events:
		var sound: String = {"roll": "dice", "move": "tile", "capture": "capture", "pass": "knock"}.get(event["type"], "")
		if sound != "":
			_sounds.play(sound)


## Shows the events one after another and returns how long that takes. The pawns start where they stood.
func _play(events: Array) -> float:
	var duration := 0.0
	var places: Dictionary = _layout()["pawns"]
	# A pawn that was not on screen yet has nowhere to come from.
	for key: String in places:
		if not _nodes.has(key):
			var node := _node(key, places[key]["colour"])
			node.position = places[key]["at"]
			node.scale = Vector2.ONE * (places[key]["radius"] / Pawn.RADIUS)
	if events.is_empty():
		_arrange(SETTLE)
		_die_at_rest()
		return SETTLE
	_motion = create_tween()
	var catching := false # the pawns taken by one move fly home together
	for event: Dictionary in events:
		var player := Model.player(_view["players"], event["seat"])
		if player.is_empty():
			continue
		var colour: int = player["colour"]
		match event["type"]:
			"roll":
				_motion.tween_callback(func() -> void: _die.colour = colour)
				_motion.tween_method(_die.tumble.bind(event["value"], _die_scale()), 0.0, 1.0, Die.TUMBLE)
				_sounds.play("dice", duration)
				duration += Die.TUMBLE
			"move":
				duration += _walk("%d:%d" % [event["seat"], event["pawn"]], colour, event, duration)
			"capture":
				var key := "%d:%d" % [event["victim"], event["pawn"]]
				var victim := Model.player(_view["players"], event["victim"])
				if not _nodes.has(key) or victim.is_empty():
					continue
				var node: Node2D = _nodes[key]
				node.z_index = 4
				var flight := _motion.parallel() if catching else _motion
				flight.tween_property(node, "position", _yard_spot(victim["colour"], event["pawn"]), HOME_AGAIN) \
						.set_trans(Tween.TRANS_QUAD)
				_motion.parallel().tween_property(node, "scale",
						Vector2.ONE * (_metrics["cell"] * 0.62 / Pawn.RADIUS), HOME_AGAIN)
				if not catching:
					_sounds.play("capture", duration)
					duration += HOME_AGAIN
				catching = true
			"pass":
				_motion.tween_callback(_say.bind(PASSED[event["reason"]]))
				_sounds.play("knock", duration)
			"eliminated":
				for key: String in _nodes:
					if key.begins_with("%d:" % event["seat"]):
						_motion.tween_property(_nodes[key], "modulate:a", 0.0, 0.1)
				duration += 0.4
	_motion.tween_callback(_arrange.bind(SETTLE))
	_motion.tween_interval(SETTLE)
	return duration + SETTLE


## One pawn cell by cell. Returns how long it takes.
func _walk(key: String, colour: int, event: Dictionary, start: float) -> float:
	if not _nodes.has(key):
		return 0.0
	var node: Node2D = _nodes[key]
	var cells: Array = [0] if event["from"] < 0 else range(event["from"] + 1, event["to"] + 1)
	if cells.is_empty():
		return 0.0
	var step := minf(STEP, LONG_MOVE / cells.size())
	var size: Vector2 = Vector2.ONE * (_metrics["cell"] * 0.44 / Pawn.RADIUS)
	_motion.tween_callback(func() -> void: node.z_index = 5)
	for i in cells.size():
		var pos: int = cells[i]
		var to := _centre_spot(colour, event["pawn"]) if pos == Geometry.CENTRE else _cell_center(colour, pos)
		_motion.tween_property(node, "position", to, step).set_trans(Tween.TRANS_SINE)
		_motion.parallel().tween_property(node, "scale", size * 1.25, step / 2.0)
		_motion.parallel().tween_property(node, "scale", size, step / 2.0).set_delay(step / 2.0)
	_sounds.play("points" if event["to"] == Geometry.CENTRE else "tile", start + step * cells.size())
	return step * cells.size()


func _say(text: String) -> void:
	_note = text
	_underlay.queue_redraw()


# --- drawing ------------------------------------------------------------------

func _redraw() -> void:
	_underlay.queue_redraw()
	_overlay.queue_redraw()


func _draw_underlay() -> void:
	if _view.is_empty():
		return
	var cell: float = _metrics["cell"]
	for player: Dictionary in _view["players"]:
		var colour: int = player["colour"]
		var middle := _yard_center(colour)
		var marked: int = _winner_seat() if not _result.is_empty() else (_view["turn"] if _view["phase"] != "over" else -1)
		if player["seat"] == marked:
			_underlay.draw_rect(Rect2(middle - Vector2.ONE * cell * 3.0, Vector2.ONE * cell * 6.0).grow(-2.0),
					Palette.TURN, false, maxf(3.0, cell * 0.18))
		# Whose colour this is. A name is typed by a person: it is drawn as plain text.
		var name_text: String = _names.get(player["seat"], "")
		if player["out"]:
			name_text = "Saiu" if name_text.is_empty() else "%s (saiu)" % name_text.left(10)
		var size := cell * 0.62
		while name_text.length() > 1 and _text_width(name_text, size) > cell * 4.6:
			name_text = name_text.left(-2) + "…"
		_text(_underlay, middle + Vector2(0, cell * 1.95), name_text, size, Art.INK)
	if _can_act() and not _busy and _legal.has("roll"):
		var side: float = _metrics["side"]
		_underlay.draw_circle(_metrics["die"], side * 0.82, Color(Palette.TURN, 0.3), true, -1.0, true)
		_underlay.draw_circle(_metrics["die"], side * 0.82, Palette.TURN, false, 4.0, true)
	var turn := Model.player(_view["players"], _view["turn"])
	if not turn.is_empty():
		Art.symbol(_underlay, _metrics["symbol"], 13.0, turn["colour"], Art.COLOURS[turn["colour"]], Art.PAPER)
	if _wide and not _busy and not _result.is_empty():
		var lines := _winner_lines(17.0, 140.0) # beside the board: a line for the name
		for i in lines.size():
			_text(_underlay, _metrics["note"] + Vector2(0, 21.0 * i), lines[i], 17, Palette.TEXT)
		return
	var said := _note if _busy or _result.is_empty() else _winner(17.0, 200.0)
	if said != "":
		_text(_underlay, _metrics["note"], said, 17 if _wide else 16, Palette.TEXT)


## The pawns that can move, where each would land, and how many stand on one cell.
func _draw_overlay() -> void:
	if _view.is_empty() or _busy:
		return
	var cell: float = _metrics["cell"]
	var layout := _layout()
	for offer: Dictionary in _offers():
		var place: Dictionary = layout["pawns"][offer["key"]]
		_overlay.draw_circle(place["at"], place["radius"] + cell * 0.1, Art.INK, false, cell * 0.22, true)
		_overlay.draw_circle(place["at"], place["radius"] + cell * 0.1, Palette.TURN, false, cell * 0.13, true)
		if offer["to"] >= 0:
			_target(offer["at"], cell * 0.38)
	for pile: Dictionary in layout["piles"]:
		_overlay.draw_circle(pile["at"], cell * 0.19, Art.INK, true, -1.0, true)
		_text(_overlay, pile["at"], str(pile["count"]), cell * 0.32, Palette.TEXT)


## A dashed ring on the cell a pawn would reach.
func _target(at: Vector2, radius: float) -> void:
	for i in 8:
		var from := TAU * i / 8.0
		_overlay.draw_arc(at, radius, from, from + TAU / 14.0, 6, Art.INK, 5.0, true)
		_overlay.draw_arc(at, radius, from, from + TAU / 14.0, 6, Palette.TURN, 2.5, true)


## [{pawn, key, to: destination position, at: its place}] for the pawns this person may move now.
func _offers() -> Array:
	var found: Array = []
	var mine := Model.player(_view["players"], _your_seat)
	if not _can_act() or mine.is_empty() or mine["out"]:
		return found
	var colour: int = mine["colour"]
	for pawn: Variant in _legal:
		if not pawn is int or pawn >= mine["pawns"].size():
			continue
		var to := Model.destination(mine["pawns"][pawn], _view["die"])
		var at := Vector2.ZERO
		if to >= 0:
			at = _centre_spot(colour, pawn) if to == Geometry.CENTRE else _cell_center(colour, to)
		found.append({"pawn": pawn, "key": "%d:%d" % [_your_seat, pawn], "to": to, "at": at})
	return found


# --- input --------------------------------------------------------------------

## The die rolls; a pawn, or the place it would reach, moves it.
func _press_at(at: Vector2) -> void:
	if not _can_act() or _busy:
		return
	var side: float = _metrics["side"]
	if _legal.has("roll"):
		if Rect2(_metrics["die"], Vector2.ZERO).grow(maxf(side * 0.85, 36.0)).has_point(at):
			_emit_intent({"type": "roll"})
			_redraw()
		return
	var best := _pawn_at(at)
	if best >= 0:
		_emit_intent({"type": "move", "pawn": best})
		_redraw()


## The pawn a tap means, or -1. Cells are small on a phone, so the nearest wins; but a tap on a pawn that can move is
## that pawn, even when another one would land there.
func _pawn_at(at: Vector2) -> int:
	var cell: float = _metrics["cell"]
	var places: Dictionary = _layout()["pawns"]
	var offers := _offers()
	var best := -1
	var nearest := cell * 0.75
	for offer: Dictionary in offers:
		var away: float = at.distance_to(places[offer["key"]]["at"])
		if away < nearest:
			nearest = away
			best = offer["pawn"]
	if best >= 0:
		return best
	nearest = cell * 1.4
	for offer: Dictionary in offers:
		var away: float = at.distance_to(places[offer["key"]]["at"])
		if offer["to"] >= 0:
			away = minf(away, at.distance_to(offer["at"]))
		if away < nearest:
			nearest = away
			best = offer["pawn"]
	return best
