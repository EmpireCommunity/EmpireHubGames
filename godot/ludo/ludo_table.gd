extends "res://shared/board_table.gd"
## The ludo table, the same for both modes. It decides no rule: it draws view and events, and offers to roll or to move
## one of the pawns the server names.

const Model := preload("res://ludo/model.gd")
const Geometry := preload("res://ludo/geometry.gd")
const Art := preload("res://ludo/art.gd")
const Board := preload("res://ludo/board.gd")
const Pawn := preload("res://ludo/pawn.gd")
const Die := preload("res://ludo/die.gd")
const Baked := preload("res://baked.gd")

# Safe areas: the board, the die beside it (wide) or under it (upright), a slip saying why a turn passed, your sheet.
const WIDE := {
	"size": Vector2(800, 510), "origin": Vector2(163, 18), "cell": 31.6, "die": Vector2(724, 244), "side": 64.0,
	"block": Vector2(132, 56), "note": Vector2(724, 332), "sheet": Rect2(656, 420, 140, 80),
}
const TALL := {
	"size": Vector2(380, 540), "cell": 24.0, "side": 52.0, "block": Vector2(160, 52),
}
const STEP := 0.15 # one cell of a move
const LONG_MOVE := 1.2 # a move of many cells shortens its steps
const HOME_AGAIN := 0.62 # a taken disc is lifted and laid back in its yard
const SETTLE := 0.12
const PASS_HOLD := 0.7 # the number that could not be played stays to be read
# The radius of a pawn, in cells: alone, in its yard, two on a cell, more than two, and at the centre.
const ALONE := 0.52
const AT_HOME := 0.70
const PAIR := 0.42
const CROWD := 0.34
const ARRIVED := 0.27
# Where the pawns that arrived wait, in grid units, inside colour 0's triangle of the centre (the left one): three
# along its base and one towards the middle. The other colours are these turned.
const HOMED := [Vector2(6.3, 6.94), Vector2(6.3, 7.5), Vector2(6.3, 8.06), Vector2(6.84, 7.5)]

@onready var _underlay: Node2D = $Underlay
@onready var _pawns: Node2D = $Pawns
@onready var _overlay: Node2D = $Overlay

var _turns := 0
var _die := Die.new()
var _face := 0 # the last number the server sent: where the die rests
var _motion: Tween
var _busy := false # the last update is still being shown
var _note := ""
var _words := "" # what the update being shown will say
var _last := {} # the move of the last update: {seat, pawn, from, to, colour}
var _marked := {} # the move marked on the board: the last one; without motion it stays until another is made
var _again := false # whoever rolled rolls once more, so the die keeps their number
var _sent_pawn := -1 # the pawn whose move waits for the server
var _board := Board.new()
var _board_art: Node2D


func _ready() -> void:
	Pawn.load_art()
	_metrics = WIDE
	_overlay.z_index = 42 # over the pawns, which stand row by row
	add_child(_board)
	_board_art = Baked.new(_board)
	add_child(_board_art)
	move_child(_board_art, 0)
	add_child(_die)
	_die.z_index = 35 # thrown over the pawns
	_underlay.draw.connect(_draw_underlay)
	_overlay.draw.connect(_draw_overlay)
	super()
	_ending.z_index = 50 # the paper over the pawns and the die


## The pieces this person chose; they change at once, in the middle of a match too.
func apply_settings(message: Dictionary) -> void:
	super(message)
	if Pawn.use(message.get("pieces", {}).get("ludo", "")):
		for node: Node2D in _pawns.get_children():
			node.redraw()
		_keyboard.sync() # the mark is as tall as the pawns


func apply_result(message: Dictionary) -> void:
	super(message)
	_redraw()


## Over every neighbour, which stand up to 32 deep.
func _end_depth() -> int:
	return 34


## The pawn whose arrival won.
func _end_piece() -> Node2D:
	if _last.is_empty() or _last["to"] != Geometry.CENTRE or _last["seat"] != _winner_seat():
		return null
	return _nodes.get("%d:%d" % [_last["seat"], _last["pawn"]])


func _decided_at() -> Vector2:
	return Vector2.INF if _last.is_empty() else _cell_center(_last["colour"], mini(_last["to"], Geometry.CENTRE - 1))


## This board is fifteen squares a side: the paper takes the half away from where the last move landed.
func _end_at() -> Vector2:
	var cell: float = _metrics["cell"]
	var centre: Vector2 = _metrics["origin"] + Vector2.ONE * cell * Geometry.SIZE / 2.0
	var decided := _decided_at()
	if not decided.is_finite():
		return centre
	return centre + Vector2(0, cell * (3.5 if decided.y <= centre.y else -3.5))


func _end_reason() -> String:
	if _result.get("reason") == "normal" and _winner_seat() >= 0:
		return "Todas chegaram"
	return super()


func _design_size() -> Vector2:
	if _wide:
		_metrics = WIDE
		return _metrics["size"]
	var canvas := get_viewport_rect().size
	var high := clampf(380.0 * canvas.y / maxf(canvas.x, 1.0), TALL_HIGH[0], TALL_HIGH[1])
	_metrics = TALL.duplicate()
	_metrics["size"] = Vector2(380, high)
	var board: float = _metrics["cell"] * Geometry.SIZE
	var top := maxf(58.0, roundf((high - board) / 2.0) - 40.0)
	_metrics["origin"] = Vector2(10, top)
	_metrics["note"] = Vector2(190, top - 34.0)
	_metrics["die"] = Vector2(190, top + board + 60.0) # the die stands clear of the frame
	var sheet := 60.0 if high >= 640.0 else 44.0
	_metrics["sheet"] = Rect2(6, high - sheet - 4.0, 368, sheet)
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
	# A step of the same match, not another board: its first snapshot, a rematch or a reconnection.
	var goes_on: bool = message["animate"] or message["seq"] == _seq
	for event: Dictionary in events:
		if event["type"] == "roll":
			_face = event["value"]
	if view["die"] > 0:
		_face = view["die"]
	_seq = message["seq"]
	_forget_result(_seq)
	_view = view
	_legal = []
	if not secret.is_empty():
		if secret["roll"]:
			_legal.append("roll")
		_legal.append_array(secret["pawns"])
	_pending = false
	_sent_pawn = -1
	_note = ""
	_read_move(events)
	# With motion the pawn was seen to go; without it the mark is all there is, and a roll must not wipe it.
	if not _last.is_empty() or not (_reduced and goes_on):
		_marked = _last
	_settle_round += 1
	_turns = _turns_of_view()
	_place_board()
	_place_die()

	_words = _words_of(events)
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
	_place_die()
	_die_at_rest()
	_redraw()


func _refresh(_animate: bool) -> void:
	if not is_node_ready():
		return
	var showing := _busy # cut short by a turned phone: the words still say what was rolled
	_stop_motion()
	_place_die()
	if not _view.is_empty():
		_turns = _turns_of_view()
		_busy = false
		if showing:
			_note = _words
		_die_at_rest()
		_arrange(0.0)
	_place_board()
	_redraw()


func _place_die() -> void:
	_die.position = _metrics["die"]
	_die.scale = Vector2.ONE * _die_scale()
	_die.rest()


func _on_table_changed() -> void:
	_redraw()


func _on_rejected() -> void:
	var pawn := _sent_pawn
	_sent_pawn = -1
	_sounds.play("refused")
	_redraw()
	if _reduced:
		return
	var key := "%s:%d" % [str(_your_seat), pawn]
	if pawn >= 0 and _nodes.has(key):
		_shake(_nodes[key], _nodes[key].position, 0.0)
	else:
		_shake(_die, _metrics["die"], 0.0)


func _place_board() -> void:
	_board.place(_metrics["origin"], _metrics["cell"], _turns)


## The yard of who played stands at the bottom left; who watches sees the board as it is.
func _turns_of_view() -> int:
	var mine := Model.player(_view["players"], _match_seat)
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
	return _point(Geometry.turned_point(HOMED[pawn], colour))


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
				pawns[key] = {"at": _yard_spot(colour, i), "radius": cell * AT_HOME, "colour": colour}
			elif pos == Geometry.CENTRE:
				pawns[key] = {"at": _centre_spot(colour, i), "radius": cell * ARRIVED, "colour": colour}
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
			var radius := cell * ALONE
			if places.size() == 2:
				offset = Vector2(-0.27, -0.27) if i == 0 else Vector2(0.27, 0.27)
				radius = cell * PAIR
			elif places.size() > 2:
				offset = Vector2(-0.27 if i % 2 == 0 else 0.27, -0.27 if i < 2 else 0.27)
				radius = cell * CROWD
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


## Who stands nearer lies over who stands farther, two on one square included.
func _depth(at: Vector2) -> int:
	return 1 + clampi(int((at.y - _metrics["origin"].y) / _metrics["cell"] * 2.0), 0, 31)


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
		node.z_index = _depth(place["at"])
		node.lift = 0.0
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
	_die.value = _face # a throw cut short still lies on the server's face
	_die.rest()


func _die_scale() -> float:
	return _metrics["side"] / Die.SIDE


## The colour of whoever plays now. A number shows only while it is theirs: before a roll the die shows the colour's
## symbol, never what someone else rolled.
func _die_at_rest() -> void:
	_die.value = 0 if _view["phase"] == "roll" and not _again else _face


## What the update's move was, for its mark, and whether the same person rolls again.
func _read_move(events: Array) -> void:
	_last = {}
	_again = false
	for event: Dictionary in events:
		var player := Model.player(_view["players"], event["seat"])
		if event["type"] == "move" and not player.is_empty():
			_last = event.merged({"colour": player["colour"]})
			_again = _view["phase"] == "roll" and _view["turn"] == event["seat"]


## "Você", the name of who played there, or their chair.
func _who(seat: int) -> String:
	var shown := _seat_label(seat, 16.0, 100.0)
	return shown if shown != "" else "Cadeira %d" % (seat + 1)


## What the board says of these events: why a turn passed, who captured whom, who goes again or left.
func _words_of(events: Array) -> String:
	var said := ""
	for event: Dictionary in events:
		match event["type"]:
			"pass":
				if event["reason"] == "three_sixes":
					said = "Três 6: %s passa" % ("você" if _is_you(event["seat"]) else _who(event["seat"]))
				else:
					said = "%s tirou %d: sem jogada" % [_who(event["seat"]), _face]
			"capture":
				said = "%s capturou %s" % [_who(event["seat"]),
						"você" if _is_you(event["victim"]) else _who(event["victim"])]
			"eliminated":
				said = "%s saiu" % _who(event["seat"])
	if _again:
		var go := "jogue de novo" if _is_you(_last["seat"]) else "%s joga de novo" % _who(_last["seat"])
		if said.is_empty():
			said = "Chegou" if _last["to"] == Geometry.CENTRE else "Tirou %d" % _face
		return "%s: %s" % [said, go]
	if said.is_empty() and not _last.is_empty() and _last["auto"]:
		said = "%s só tinha uma jogada" % _who(_last["seat"])
	return said


## Without motion: the number rolled, what happened in words, and a ring where a pawn was taken.
func _show_still(events: Array) -> void:
	_die_at_rest()
	_note = _words_of(events)


func _sound_still(events: Array) -> void:
	for event: Dictionary in events:
		var sound: String = {"roll": "dice", "move": "piece", "pass": "knock"}.get(event["type"], "")
		if event["type"] == "move" and event["to"] == Geometry.CENTRE and not _turn_seats.is_empty():
			sound = "points"
		if sound != "":
			_sounds.play(sound)
		if event["type"] == "capture":
			_sounds.play("capture")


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
				_die.aim(_seq)
				_motion.tween_method(_die.tumble.bind(event["value"], _die_scale()), 0.0, 1.0, Die.TUMBLE)
				_sounds.play("dice", duration)
				_sounds.play("piece", duration + Die.TUMBLE * Die.REST_AT) # it comes to rest
				duration += Die.TUMBLE
			"move":
				duration += _walk("%d:%d" % [event["seat"], event["pawn"]], colour, event, duration)
			"capture":
				var key := "%d:%d" % [event["victim"], event["pawn"]]
				var victim := Model.player(_view["players"], event["victim"])
				if not _nodes.has(key) or victim.is_empty():
					continue
				var node: Node2D = _nodes[key]
				node.z_index = 33
				var flight := _motion.parallel() if catching else _motion
				flight.tween_property(node, "position", _yard_spot(victim["colour"], event["pawn"]), HOME_AGAIN) \
						.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
				_motion.parallel().tween_method(node.hop, 0.0, 1.0, HOME_AGAIN)
				_motion.parallel().tween_property(node, "scale",
						Vector2.ONE * (_metrics["cell"] * AT_HOME / Pawn.RADIUS), HOME_AGAIN)
				if not catching:
					_sounds.play("capture", duration)
					duration += HOME_AGAIN
				catching = true
			"pass":
				_sounds.play("knock", duration)
				_motion.tween_interval(PASS_HOLD)
				duration += PASS_HOLD
			"eliminated":
				for key: String in _nodes:
					if key.begins_with("%d:" % event["seat"]):
						_motion.tween_property(_nodes[key], "modulate:a", 0.0, 0.1)
				duration += 0.4
	_motion.tween_callback(_say.bind(_words_of(events)))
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
	var size: Vector2 = Vector2.ONE * (_metrics["cell"] * ALONE / Pawn.RADIUS)
	_motion.tween_callback(func() -> void: node.z_index = 34)
	for i in cells.size():
		var pos: int = cells[i]
		var to := _centre_spot(colour, event["pawn"]) if pos == Geometry.CENTRE else _cell_center(colour, pos)
		_motion.tween_property(node, "position", to, step).set_trans(Tween.TRANS_SINE)
		_motion.parallel().tween_method(node.hop, 0.0, 1.0, step)
		_motion.parallel().tween_property(node, "scale", size, step)
	# The winning arrival lands like any other: the end speaks alone.
	if event["to"] == Geometry.CENTRE and not _turn_seats.is_empty():
		_sounds.play("points", start + step * cells.size())
	else:
		_sounds.play("piece", start + step * cells.size())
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
	var over: bool = not _result.is_empty() or _view["phase"] == "over"
	for player: Dictionary in _view["players"]:
		var colour: int = player["colour"]
		# Whose colour this is. A name is typed by a person: it is drawn as plain text.
		var size := cell * 0.62
		var gone := " (saiu)" if player["out"] else ""
		var label := _seat_label(player["seat"], size, cell * 4.6 - _text_width(gone, size))
		label = "Saiu" if player["out"] and label.is_empty() else label + gone
		if label.is_empty():
			continue
		var at := _yard_center(colour) + Vector2(0, cell * 2.05)
		var half := Vector2(_text_width(label, size) / 2.0 + 8.0, maxf(cell * 0.55, _pixels(size) / scale.x * 0.7))
		Wood.slip(_underlay, Rect2(at - half, half * 2.0), -0.02)
		if player["seat"] == _view["turn"] and not over:
			_underlay.draw_rect(Rect2(at - half, half * 2.0).grow(1.0), Wood.CHOICE, false, 3.0)
		_text(_underlay, at, label, size, Wood.INK)
	_draw_rings()
	_draw_die_place(over)
	if over:
		return # the paper of the end says it
	if _note != "":
		_draw_said(_note, 17.0 if _wide else 16.0, 140.0 if _wide else 340.0)
	var choose: bool = _view["phase"] == "move" and _view["turn"] == _your_seat and _can_act() and not _busy
	_draw_sheet(_underlay, [_turn_words(), "Escolha o peão" if choose else ""], [], false)


## Whose turn it is, in words.
func _turn_words() -> String:
	var seat: int = _view["turn"]
	if _match_seat != null and seat == _match_seat:
		return "Sua vez"
	return "Vez de " + _who(seat)


## Before a roll the die shows no number: whoever is to roll gets a block in its place, the others nothing (a pawn
## there read as one off the board; the sheet and the framed name say whose turn it is).
func _offers_roll() -> bool:
	return _die.value == 0 and _your_seat == _view["turn"] and (_legal.has("roll") or _pending)


func _draw_die_place(over: bool) -> void:
	if over or _busy or not _offers_roll():
		return
	var size: Vector2 = _metrics["block"]
	var face := Wood.block(_underlay, Rect2(_metrics["die"] - size / 2.0, size), "violet", _pending)
	_text(_underlay, face.get_center(), "Jogar o dado", 20.0, Wood.ON_BLOCK)


## The sentence on a slip by the die, broken between words into as many lines as its column asks, three at most.
func _draw_said(said: String, size: float, room: float) -> void:
	var fitted := _fit_said(said, size, room)
	var lines: PackedStringArray = fitted["lines"]
	size = fitted["size"]
	var line := maxf(size, _pixels(size) / scale.x) + 4.0
	var width := 0.0
	for text: String in lines:
		width = maxf(width, _text_width(text, size))
	var box := Vector2(width + 24.0, line * lines.size() + 12.0)
	Wood.slip(_underlay, Rect2(_metrics["note"] - box / 2.0, box), 0.012)
	for i in lines.size():
		_text(_underlay, _metrics["note"] + Vector2(0, (i - (lines.size() - 1) / 2.0) * line), lines[i], size, Wood.INK)


## {lines, size}: the largest size, from `size` down, at which the sentence takes no more than three lines.
func _fit_said(said: String, size: float, room: float) -> Dictionary:
	var lines := _wrap(said, size, room)
	while lines.size() > 3 and size > 13.0:
		size -= 0.5
		lines = _wrap(said, size, room)
	return {"lines": lines, "size": size}


func _wrap(said: String, size: float, room: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word: String in said.split(" ", false):
		var longer := word if line.is_empty() else line + " " + word
		if line.is_empty() or _text_width(longer, size) <= room:
			line = longer
		else:
			lines.append(line)
			line = word
	lines.append(line)
	return lines


## Where the last move left from, and the pawn that made it, in orange, on the board under the pawns.
func _draw_last(layout: Dictionary) -> void:
	if _marked.is_empty():
		return
	var cell: float = _metrics["cell"]
	var from := _yard_spot(_marked["colour"], _marked["pawn"]) if _marked["from"] < 0 \
			else _cell_center(_marked["colour"], _marked["from"])
	_underlay.draw_circle(from, cell * 0.2, LAST, true, -1.0, true)
	var key := "%d:%d" % [_marked["seat"], _marked["pawn"]]
	if layout["pawns"].has(key):
		var place: Dictionary = layout["pawns"][key]
		_underlay.draw_circle(place["at"], place["radius"] + cell * 0.08, LAST, false, cell * 0.11, true)


## The rings under the pawns: the last move, the one sent, and the ones that can move when some cannot.
func _draw_rings() -> void:
	if _busy:
		return
	var cell: float = _metrics["cell"]
	var layout := _layout()
	_draw_last(layout)
	var key := "%s:%d" % [str(_your_seat), _sent_pawn]
	if _pending and layout["pawns"].has(key):
		var sent: Dictionary = layout["pawns"][key]
		_underlay.draw_circle(sent["at"], sent["radius"] + cell * 0.1, Wood.CHOICE, false, cell * 0.14, true)
	var offers := _offers()
	var mine := Model.player(_view["players"], _your_seat)
	var standing: int = 0 if mine.is_empty() else mine["pawns"].filter(func(pos: int) -> bool:
		return pos != Geometry.CENTRE).size()
	if offers.size() < standing:
		for offer: Dictionary in offers:
			var place: Dictionary = layout["pawns"][offer["key"]]
			_underlay.draw_circle(place["at"], place["radius"] + cell * 0.1, Wood.CHOICE, false, cell * 0.14, true)


## Over the pawns: where each would land, and how many stand on one square.
func _draw_overlay() -> void:
	if not _metrics.is_empty():
		_draw_notice(_overlay, _metrics["origin"] + Vector2.ONE * _metrics["cell"] * 7.5)
	if _view.is_empty() or _busy:
		return
	var cell: float = _metrics["cell"]
	var mine := Model.player(_view["players"], _your_seat)
	for offer: Dictionary in _offers():
		if offer["to"] >= 0:
			_target(offer["at"], cell * 0.38)
			if _would_capture(mine["colour"], offer["to"]):
				_cross(offer["at"], cell * 0.24)
	for pile: Dictionary in _layout()["piles"]:
		var half := Vector2.ONE * maxf(cell * 0.26, _pixels(cell * 0.32) / scale.x * 0.6)
		_chip(_overlay, Rect2(pile["at"] - half, half * 2.0))
		_text(_overlay, pile["at"], str(pile["count"]), cell * 0.32, Wood.INK)


## A violet dot on the square a disc would reach.
func _target(at: Vector2, radius: float) -> void:
	_overlay.draw_circle(at, radius * 0.55, Wood.CHOICE, true, -1.0, true)
	_overlay.draw_circle(at, radius, Wood.CHOICE, false, 2.0, true)


## Whether a pawn of `colour` arriving at `to` sends one home: another colour's on that cell of the track, which is
## not a safe one. It only marks what the server offers; the server decides what happens.
func _would_capture(colour: int, to: int) -> bool:
	if to < 0 or to >= Geometry.HOME:
		return false
	var cell := Geometry.track_index(colour, to)
	if Geometry.SAFE.has(cell):
		return false
	return _view["players"].any(func(player: Dictionary) -> bool:
		return not player["out"] and player["colour"] != colour and player["pawns"].any(func(pos: int) -> bool:
			return pos >= 0 and pos < Geometry.HOME and Geometry.track_index(player["colour"], pos) == cell))


func _cross(at: Vector2, reach: float) -> void:
	for flip: Vector2 in [Vector2.ONE, Vector2(-1, 1)]:
		var arm := Vector2.ONE * reach * flip
		_overlay.draw_line(at - arm, at + arm, Wood.PAPER, 6.0, true)
		_overlay.draw_line(at - arm, at + arm, Wood.BRICK, 3.0, true)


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


# --- keyboard -----------------------------------------------------------------

## The die (or the block in its place), or the pawns that can move with the number rolled.
func _key_targets() -> Array:
	if not _can_act() or _busy:
		return []
	if _legal.has("roll"):
		var size: Vector2 = _metrics["block"] if _offers_roll() else Vector2.ONE * float(_metrics["side"])
		return [{"id": "die", "rect": Rect2(_metrics["die"] - size / 2.0, size)}]
	var places: Dictionary = _layout()["pawns"]
	return _offers().map(func(offer: Dictionary) -> Dictionary:
		var place: Dictionary = places[offer["key"]]
		# Room for the ring of the offer, which the brackets must stand clear of, and for the head of a tall pawn.
		var radius: float = place["radius"]
		var ring: float = radius + _metrics["cell"] * 0.18
		var top := maxf(ring, radius * (Pawn.head() + 0.5))
		return {"id": offer["pawn"], "rect": Rect2(place["at"] - Vector2(ring, top), Vector2(ring * 2.0, top + ring))})


func _key_choose(id: Variant) -> void:
	if id is String:
		_roll()
	else:
		_move_pawn(id)


func _key_words() -> String:
	return "Enter joga o dado" if _legal.has("roll") else ""


func _notice_canvas() -> CanvasItem:
	return _overlay


## A sentence on paper for a moment: what the keys do, at the first one used.
func _draw_notice(canvas: CanvasItem, at: Vector2) -> void:
	if _notice.is_empty():
		return
	var size := 19.0
	while size > 13.0 and _text_width(_notice, size) > _design_size().x - 48.0:
		size -= 1.0
	var half := Vector2(_text_width(_notice, size) / 2.0 + 16.0, 20.0)
	Wood.slip(canvas, Rect2(at - half, half * 2.0), -0.02)
	_text(canvas, at, _notice, size, Wood.INK)


func _roll() -> void:
	_emit_intent({"type": "roll"})
	_redraw()


func _move_pawn(pawn: int) -> void:
	_sent_pawn = pawn
	_emit_intent({"type": "move", "pawn": pawn})
	_redraw()


# --- input --------------------------------------------------------------------

## The die rolls; a pawn, or the place it would reach, moves it.
func _press_at(at: Vector2) -> void:
	if _holding():
		_too_early_here(at)
		return
	if not _can_act() or _busy:
		return
	var side: float = _metrics["side"]
	if _legal.has("roll"):
		if Rect2(_metrics["die"], Vector2.ZERO).grow(maxf(side * 0.85, 36.0)).has_point(at):
			_roll()
		return
	var best := _pawn_at(at)
	if best >= 0:
		_move_pawn(best)
		return
	# One of this person's pawns that cannot move answers too.
	var places: Dictionary = _layout()["pawns"]
	for key: String in places:
		if key.begins_with("%s:" % str(_your_seat)) and at.distance_to(places[key]["at"]) < _metrics["cell"] * 0.75:
			_sounds.play("refused")
			if not _reduced and _nodes.has(key):
				_shake(_nodes[key], places[key]["at"], 0.0)
			return


## A tap while a step still waits: heard, and the die or the pawn under it shakes. The base's squares are not ludo's.
func _too_early_here(at: Vector2) -> void:
	if _match_seat == null: # who only watches taps at nothing
		return
	_sounds.play("refused")
	if _reduced:
		return
	for key: String in _nodes:
		var node: Node2D = _nodes[key]
		if at.distance_to(node.position) < _metrics["cell"] * 0.75:
			_shake(node, node.position, 0.0)
			return
	if _die.value != 0 and not _die.is_rolling() and at.distance_to(_metrics["die"]) < float(_metrics["side"]):
		_shake(_die, _metrics["die"], 0.0)


## The pawn a tap means, or -1. Cells are small on a phone, so the nearest wins, measured to the pawn as it stands (foot
## to head), the front one first where two overlap. A tap on a pawn that can move is that pawn, even when another one
## would land there.
func _pawn_at(at: Vector2) -> int:
	var cell: float = _metrics["cell"]
	var places: Dictionary = _layout()["pawns"]
	var offers := _offers()
	offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return places[a["key"]]["at"].y > places[b["key"]]["at"].y)
	var away := {} # pawn -> distance from the tap to its body
	for offer: Dictionary in offers:
		var place: Dictionary = places[offer["key"]]
		var foot: Vector2 = place["at"]
		var head := foot - Vector2(0, place["radius"] * Pawn.head())
		away[offer["pawn"]] = at.distance_to(Geometry2D.get_closest_point_to_segment(at, foot, head))
	# A tap on the body of a pawn is that pawn; a tap on the dot it would reach counts almost as much, so that a pawn
	# standing just below a dot does not take the tap meant for it.
	var best := -1
	var nearest := cell * 1.4
	for offer: Dictionary in offers:
		var far: float = away[offer["pawn"]]
		if offer["to"] >= 0:
			far = minf(far, at.distance_to(offer["at"]) + 1.0)
		if far < nearest - 0.5:
			nearest = far
			best = offer["pawn"]
	return best
