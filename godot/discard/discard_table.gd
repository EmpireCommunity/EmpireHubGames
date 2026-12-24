extends "res://shared/card_table.gd"
## The table of the discard game. It decides no rule: it draws view, events and secret, and offers only the
## legal intents.

const Model := preload("res://discard/model.gd")
const HandLayout := preload("res://discard/hand_layout.gd")

# Safe areas of the three compositions (card_table.gd, `_shape`). All in table units.
const WIDE := {
	"size": Vector2(800, 500), "heart": Vector2(400, 172), "pile": Vector2(336, 166), "top": Vector2(462, 166),
	"pile_card": 72.0, "top_card": 82.0, "colour": Vector2(400, 260), "status": Vector2(400, 298),
	"hand": Rect2(118, 318, 564, 176), "hand_card": 76.0, "call": Vector2(400, 162), "call_size": 68.0,
	"chips": {"top": Rect2(318, 8, 164, 66), "left": Rect2(14, 140, 140, 78), "right": Rect2(646, 140, 140, 78),
			"bottom": Rect2(318, 372, 164, 66)},
	"draw": Rect2(8, 420, 104, 60), "pass": Rect2(688, 420, 104, 60),
}
const SQUARE := {
	"size": Vector2(500, 500), "heart": Vector2(250, 150), "pile": Vector2(200, 146), "top": Vector2(302, 146),
	"pile_card": 60.0, "top_card": 70.0, "colour": Vector2(250, 230), "status": Vector2(250, 266),
	"hand": Rect2(6, 282, 488, 150), "hand_card": 64.0, "call": Vector2(250, 146), "call_size": 58.0,
	"chips": {"top": Rect2(177, 6, 146, 66), "left": Rect2(6, 108, 100, 96), "right": Rect2(394, 108, 100, 96),
			"bottom": Rect2(177, 326, 146, 66)},
	"draw": Rect2(6, 438, 240, 58), "pass": Rect2(254, 438, 240, 58),
}
const TALL := {
	"size": Vector2(390, 640), "heart": Vector2(195, 214), "pile": Vector2(146, 208), "top": Vector2(248, 208),
	"pile_card": 66.0, "top_card": 80.0, "colour": Vector2(195, 300), "status": Vector2(195, 340),
	"hand": Rect2(6, 366, 378, 208), "hand_card": 72.0, "call": Vector2(195, 208), "call_size": 58.0,
	"chips": {"top": Rect2(122, 8, 146, 74), "left": Rect2(4, 110, 82, 96), "right": Rect2(304, 110, 82, 96),
			"bottom": Rect2(122, 434, 146, 74)},
	"draw": Rect2(6, 582, 186, 54), "pass": Rect2(198, 582, 186, 54),
}
const PLAY_HOLD := 0.3
const DRAW_STEP := 0.12
const SAY_HOLD := 0.75
const END_HOLD := 1.5 # with rules/discard END_MS
const STRIP_TO_TAP := 40.0 # a card showing less than this is chosen by a first tap and played by a second

var _metrics: Dictionary = WIDE
var _shown := {}
var _hits: Array[Dictionary] = [] # {rect, index}
var _rests := {} # hand index -> where that card sits
var _strip := 100.0
var _selected := -1
var _picking := "" # the wild waiting for its colour
var _plays := 0 # cards put on the pile since the table opened: the newest has its own node, so that it flies in
var _under_top := "" # the card below the top one
var _flying_to_top: Variant = null
var _end := {} # {seq, reveal, winner} of the match that ended on this board


# --- messages -----------------------------------------------------------------

func apply_update(message: Dictionary) -> void:
	var view := Model.view(message["view"])
	var secret := {}
	if message["secret"] != null:
		secret = Model.secret(message["secret"])
	if view.is_empty() or (message["secret"] != null and secret.is_empty()):
		failed.emit("malformed discard update")
		return
	var events := Model.events(message["events"])
	var after := view.duplicate(true)
	after["hand"] = secret.get("hand", [])
	after["drawn_card"] = secret.get("drawn", "")
	after["seated"] = not secret.is_empty()
	after["reveal"] = []
	for event in events:
		if event["type"] == "end":
			after["reveal"] = event["hands"]
			after["winner"] = event["winner"]
	# The hands stay on the final board, also when it is sent again without its events.
	if not after["reveal"].is_empty():
		_end = {"seq": message["seq"], "reveal": after["reveal"], "winner": after["winner"]}
	elif message["seq"] == _end.get("seq"):
		after.merge({"reveal": _end["reveal"], "winner": _end["winner"]}, true)
	else:
		_end = {} # another board: a number that comes round again must not bring the hands back
	var legal: Dictionary = secret.get("legal", {})

	_cancel_input() # a press began on the hand that was: its index means nothing now
	_seq = message["seq"]
	_forget_result(_seq)
	_settle_round += 1
	_pending = false
	_selected = -1
	_picking = ""
	_hide_call()
	_sounds.hush()
	if not message["animate"] or _shown.is_empty():
		_under_top = ""
		_arrive(after, legal, false)
		_settle_after(0.0, _seq)
		return
	_legal = []
	_shown["turn"] = -1
	_refresh(false)
	var at := 0.0
	var forced := false
	# At the end only the winning card and the hands are shown: the hub opens its window 1.5 s after.
	var ended: bool = events.any(func(event: Dictionary) -> bool: return event["type"] == "end")
	for event in events:
		if ended and not event["type"] in ["play", "end"]:
			continue
		at = _stage(event, at, after, forced)
		forced = event["type"] == "draw" and event["forced"]
	_later(at, _arrive.bind(after, legal, not _reduced))
	_settle_after(at + (0.0 if _reduced else MOVE), _seq)


func apply_result(message: Dictionary) -> void:
	_picking = ""
	_selected = -1
	super(message)
	_refresh(false)


func _arrive(state: Dictionary, legal: Dictionary, motion: bool) -> void:
	if not _shown.is_empty() and state["top"] != _shown["top"]:
		# The pile changed by something no event told: show the card, without a flight.
		_put_on_top(state["top"])
	_shown = state
	var offers: bool = not legal.is_empty() and (not legal["play"].is_empty() or legal["draw"] or legal["pass"])
	_legal = [legal] if offers else []
	_refresh(motion)
	if not _shown["reveal"].is_empty() and _call_text.is_empty():
		_title_winner(motion) # an end that arrived without its animation still says who won


func _put_on_top(card: String) -> void:
	_under_top = _shown.get("top", "")
	_shown["top"] = card
	_plays += 1


func _stage(event: Dictionary, at: float, after: Dictionary, after_forced: bool) -> float:
	match event["type"]:
		"deal":
			_later(at, _show_deal.bind(after))
			return at + MOVE
		"play":
			_later(at, _show_play.bind(event["seat"], event["card"], event["colour"]))
			return at + PLAY_HOLD
		"draw":
			_later(at, _show_draw.bind(event["seat"], event["count"], event["forced"], after))
			return at + DRAW_STEP * event["count"] + (SAY_HOLD if event["forced"] else MOVE)
		"skip":
			if after_forced:
				return at # the cards to draw already said who loses the turn
			_later(at, _say.bind("Pulou!", _who(event["seat"], "perde a vez"), GOLD_SOFT))
			return at + SAY_HOLD
		"reverse":
			_later(at, _show_reverse.bind(event["direction"]))
			return at + SAY_HOLD
		"pass":
			_later(at, _say.bind("Passou", _who(event["seat"], "passa a vez"), MUTED))
			return at + SAY_HOLD * 0.6
		"shuffle":
			_later(at, _say.bind("Embaralhou", "o monte foi refeito", MUTED))
			return at + SAY_HOLD
		"last_card":
			_later(at, _show_last.bind(event["seat"]))
			return at + SAY_HOLD
		"eliminated":
			_later(at, _say.bind("Saiu", _who(event["seat"], "saiu da partida"), MUTED))
			return at + SAY_HOLD
		"end":
			_later(at, _show_end.bind(after))
			return at + END_HOLD
	return at


func _who(seat: int, what: String) -> String:
	return "%s %s" % ["Você" if _is_you(seat) else _name_of(seat, 20.0, 150.0), what]


func _show_deal(after: Dictionary) -> void:
	_hide_call()
	_clear_cards()
	_under_top = ""
	_plays += 1
	for key: String in ["top", "colour", "pile", "players", "hand", "drawn_card", "seated", "direction", "reveal"]:
		_shown[key] = after[key].duplicate(true) if after[key] is Array else after[key]
	var from := {}
	for i in _shown["hand"].size():
		from[_hand_id(i)] = _metrics["pile"]
	_sounds.play("draw")
	_refresh(not _reduced, from)


func _show_play(seat: int, card: String, colour: int) -> void:
	_hide_call()
	var from: Variant = null
	if seat == _your_seat:
		var hand: Array = _shown["hand"].duplicate()
		var index := hand.find(card)
		if index >= 0:
			from = _rests.get(index)
			hand.remove_at(index)
			_shown["hand"] = hand
			_shown["drawn_card"] = ""
	if from == null:
		from = _seat_spot(seat)
	_put_on_top(card)
	_shown["colour"] = colour
	for player: Dictionary in _shown["players"]:
		if player["seat"] == seat:
			player["cards"] = maxi(0, player["cards"] - 1)
	_sounds.play("draw")
	_refresh(not _reduced, {"t%d" % _plays: from})


func _show_draw(seat: int, count: int, forced: bool, after: Dictionary) -> void:
	for player: Dictionary in _shown["players"]:
		if player["seat"] == seat:
			player["cards"] += count
	_shown["pile"] = after["pile"]
	var from := {}
	if seat == _your_seat:
		var held: Array = _shown["hand"].duplicate()
		_shown["hand"] = after["hand"].duplicate()
		_shown["drawn_card"] = after["drawn_card"]
		for i in _shown["hand"].size():
			var at := held.find(_shown["hand"][i])
			if at >= 0:
				held.remove_at(at)
			else:
				from[_hand_id(i)] = _metrics["pile"]
	elif not _reduced:
		for i in count:
			_fly("", _metrics["pile"], _seat_spot(seat), _metrics["pile_card"], i * DRAW_STEP)
	if forced:
		_show_call("+%d" % count, ("Você compra %d" % count) if _is_you(seat)
				else "%s compra %d" % [_name_of(seat, 20.0, 150.0), count], GOLD_SOFT, _metrics["call"],
				_metrics["call_size"], not _reduced)
		_later(SAY_HOLD + DRAW_STEP * count - 0.05, _hide_call)
		_sounds.play("knock")
	for i in count:
		_sounds.play("draw", i * DRAW_STEP)
	_refresh(not _reduced, from)


func _say(title: String, sub: String, color: Color) -> void:
	_show_call(title, sub, color, _metrics["call"], _metrics["call_size"] * 0.7, not _reduced)
	_later(SAY_HOLD - 0.05, _hide_call)
	_sounds.play("tile")


func _show_reverse(direction: int) -> void:
	_shown["direction"] = direction
	_say("Inverteu!", "o sentido mudou", GOLD_SOFT)
	_refresh(false)


func _show_last(seat: int) -> void:
	_show_call("Última carta!", "Você só tem uma" if _is_you(seat)
			else "%s só tem uma" % _name_of(seat, 20.0, 150.0), GOLD_SOFT, _metrics["call"],
			_metrics["call_size"] * 0.75, not _reduced)
	_later(SAY_HOLD - 0.05, _hide_call)
	_sounds.play("knock")
	_sounds.play("knock", 0.16)
	if not _reduced:
		_jolt()


## The final board at once: what was drawn or skipped on the way is in the hands and the counts.
func _show_end(after: Dictionary) -> void:
	_shown = after.duplicate(true)
	_title_winner(not _reduced)
	_sounds.play("points")
	_refresh(not _reduced)


func _title_winner(motion: bool) -> void:
	var winner: int = _shown["winner"]
	# The banner shrinks to fit (down to 24), so the name is only cut when even that is not enough.
	var room := _design_size().x - 48.0 - _text_width(" venceu!", 24.0)
	var title := "Você venceu!" if _is_you(winner) else "%s venceu!" % _name_of(winner, 24.0, room)
	_show_call(title, "", GOLD_SOFT, _metrics["call"], _metrics["call_size"] * 0.7, motion)


func _set_visible_area(area: Rect2) -> void:
	super(area)
	if not _shown.is_empty() and not _shown["reveal"].is_empty():
		_title_winner(false)


func _on_rejected() -> void:
	_picking = ""
	_refresh(not _reduced)
	if _reduced:
		return
	for i: int in _rests:
		if i == _selected and _nodes.has(_hand_id(i)):
			_shake(_nodes[_hand_id(i)], _rests[i], MOVE)


# --- layout -------------------------------------------------------------------

func _design_size() -> Vector2:
	_metrics = {"wide": WIDE, "square": SQUARE, "tall": TALL}[_shape()]
	return _metrics["size"]


func _heart() -> Vector2:
	return _metrics["heart"]


func _on_table_changed() -> void:
	_under.queue_redraw()
	_over.queue_redraw()


func _accepts_input() -> bool:
	return not _shown.is_empty()


func _seat_list() -> Array:
	return _shown["players"].map(func(player: Dictionary) -> int: return player["seat"])


## Where a seat's cards come from and go back to.
func _seat_spot(seat: int) -> Vector2:
	var side := _side_of(seat, _seat_list())
	if side == "bottom" and _your_seat != null:
		return _metrics["hand"].get_center()
	var chip: Rect2 = _metrics["chips"][side]
	return chip.get_center()


## A node of its own for each card held, also for two equal ones.
func _hand_id(index: int) -> String:
	var hand: Array = _shown["hand"]
	var card: String = hand[index]
	var before := 0
	for i in index:
		if hand[i] == card:
			before += 1
	return "%s#%d" % [card, before]


func _offer() -> Dictionary:
	return _legal[0] if _can_act() else {}


func _refresh(animate: bool, from: Dictionary = {}) -> void:
	if not is_node_ready():
		return
	_buttons.clear()
	_hits.clear()
	_rests.clear()
	if _shown.is_empty():
		return
	var goals := {}
	var offer := _offer()
	var top: Vector2 = _metrics["top"]
	if not _under_top.is_empty():
		goals["t%d" % (_plays - 1)] = {"card": _under_top, "position": top, "width": _metrics["top_card"],
				"rotation": -0.14, "z": 1}
	goals["t%d" % _plays] = {"card": _shown["top"], "position": top, "width": _metrics["top_card"],
			"rotation": 0.05 if _plays % 2 == 0 else -0.04, "z": 2}

	var hand: Array = _shown["hand"]
	var order := HandLayout.order(hand)
	var placed := HandLayout.layout(hand.size(), _metrics["hand"], _metrics["hand_card"])
	_strip = placed["strip"]
	var width: float = placed["width"]
	var playable: Array = offer.get("play", [])
	for slot in order.size():
		var index := order[slot]
		var card: String = hand[index]
		var at: Vector2 = placed["spots"][slot]
		var can := playable.has(card)
		if can:
			at.y -= 9.0
		if index == _selected:
			at.y -= 16.0
		_rests[index] = at
		goals[_hand_id(index)] = {"card": card, "position": at, "width": width,
				"ring": TURN if can else Color.TRANSPARENT, "dim": not offer.is_empty() and not can, "z": 3,
				"lift": 1.0 if index == _selected else 0.0}
		var size := CardView.size_of(width)
		# the chosen card is lifted: the spot it left is still its own, or the second tap falls on its neighbour
		var below := 22.0 if index == _selected else 6.0
		_hits.append({"rect": Rect2(at - size / 2.0, size).grow_individual(2, 4, 2, below), "index": index})

	_build_buttons(offer)
	_place(goals, animate and not _reduced, from)
	# Cards are drawn in the order they are held, row over row.
	for slot in order.size():
		_cards_root.move_child(_nodes[_hand_id(order[slot])], -1)
	_drop_unused_art()
	_under.queue_redraw()
	_over.queue_redraw()


func _build_buttons(offer: Dictionary) -> void:
	if not _picking.is_empty():
		var middle: Vector2 = _design_size() / 2.0
		for i in 4:
			var at := middle + Vector2(-156.0 + 160.0 * (i % 2), -78.0 + 74.0 * (i / 2))
			_button("colour%d" % i, Rect2(at, Vector2(152, 66)), Cards.COLOUR_NAMES[i], "colour%d" % i)
		_button("back", Rect2(middle + Vector2(-76, 78), Vector2(152, 56)), "Voltar", "stop")
		return
	if offer.is_empty():
		return
	if offer["draw"]:
		_button("draw", _metrics["draw"], "Comprar", "go" if offer["play"].is_empty() else "quiet")
	if offer["pass"]:
		_button("pass", _metrics["pass"], "Passar", "go" if offer["play"].is_empty() else "stop")


# --- input --------------------------------------------------------------------

func _press_at(at: Vector2) -> void:
	super(at)
	if not _pressed.is_empty() or not _can_act() or not _picking.is_empty():
		return
	var index := _card_at(at)
	if index >= 0:
		_pressed = "card%d" % index
		return
	if _offer()["draw"] and _pile_rect().has_point(at):
		_pressed = "pile"


## The hand index of the card on top at `at`, -1 where there is none.
func _card_at(at: Vector2) -> int:
	for i in range(_hits.size() - 1, -1, -1):
		if _hits[i]["rect"].has_point(at):
			return _hits[i]["index"]
	return -1


func _release_at(at: Vector2, canceled: bool) -> void:
	if _pressed == "pile":
		_pressed = ""
		if not canceled and _can_act() and _pile_rect().has_point(at):
			_on_button("draw")
		return
	if not _pressed.begins_with("card"):
		super(at, canceled)
		return
	var index := _pressed.substr(4).to_int()
	_pressed = ""
	if canceled or not _can_act() or _card_at(at) != index:
		return # dragged away: the person backed out
	var card: String = _shown["hand"][index]
	if not _offer()["play"].has(card):
		return
	if _strip < STRIP_TO_TAP and _selected != index:
		_selected = index
		_refresh(not _reduced)
		return
	_selected = index
	if card.begins_with("wild"):
		_picking = card
		_refresh(not _reduced)
	else:
		_send({"type": "play", "card": card})


func _on_button(id: String) -> void:
	if id == "back":
		_picking = ""
		_selected = -1
		_refresh(not _reduced)
		return
	if not _can_act():
		return
	match id:
		"draw", "pass":
			_send({"type": id})
		_:
			if id.begins_with("colour") and not _picking.is_empty():
				var card := _picking
				_picking = ""
				_send({"type": "play", "card": card, "colour": id.substr(6).to_int()})


func _send(move: Dictionary) -> void:
	_emit_intent(move)
	_refresh(not _reduced)


func _pile_rect() -> Rect2:
	var size := CardView.size_of(_metrics["pile_card"])
	return Rect2(_metrics["pile"] - size / 2.0, size).grow(8.0)


# --- drawing ------------------------------------------------------------------

func _draw_under(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	_draw_direction(canvas)
	_draw_pile(canvas)
	var seats := _seat_list()
	for player: Dictionary in _shown["players"]:
		var side := _side_of(player["seat"], seats)
		if side == "bottom" and _your_seat != null:
			continue
		_draw_chip(canvas, player, _metrics["chips"][side])
	_draw_colour(canvas)


func _draw_pile(canvas: Node2D) -> void:
	var at: Vector2 = _metrics["pile"]
	var width: float = _metrics["pile_card"]
	var size := CardView.size_of(width)
	var left: int = _shown["pile"]
	var baked: Dictionary = _art.face("", width)
	for i in clampi(ceili(left / 20.0), 0, 4):
		var spot := at + Vector2(-i * 2.0, -i * 2.0)
		canvas.draw_texture_rect(baked["texture"], Rect2(spot - size / 2.0, size), false)
	if not _offer().is_empty() and _offer()["draw"]:
		_panel(canvas, Rect2(at - size / 2.0, size).grow(6.0), Color(TURN, 0.1), TURN, 3)
	if _shown["reveal"].is_empty(): # the hands of the end lie over it
		_tag(canvas, at + Vector2(0, size.y / 2.0 + 8.0), "Monte %d" % left, PANEL, TEXT)


## The colour in force, by its symbol and its name: it is not always the colour of the card on top.
func _draw_colour(canvas: Node2D) -> void:
	var at: Vector2 = _metrics["colour"]
	var colour: int = _shown["colour"]
	var name: String = Cards.COLOUR_NAMES[colour]
	var width := _text_width("Cor: " + name, 20.0) + 56.0
	var box := Rect2(at - Vector2(width / 2.0, 19), Vector2(width, 38))
	_panel(canvas, box, Cards.COLOURS[colour], TEXT, 2)
	var ink: Color = INK if colour == 2 else TEXT
	Cards.colour_symbol(canvas, colour, Vector2(box.position.x + 24, at.y), 28.0, ink, Cards.COLOURS[colour])
	_text(canvas, Vector2(box.position.x + 44, at.y), "Cor: " + name, 20.0, ink, -1)


## Two arrows round the middle, the way play goes: 1 goes to the right first, which is counterclockwise. With
## two players it makes no difference and nothing is drawn.
func _draw_direction(canvas: Node2D) -> void:
	if _shown["players"].filter(func(player: Dictionary) -> bool: return not player["out"]).size() < 3:
		return
	var middle: Vector2 = _metrics["heart"]
	var radius: float = absf(_metrics["top"].x - _metrics["pile"].x) / 2.0 + _metrics["top_card"] * 0.7
	var turn := -1.0 if _shown["direction"] == 1 else 1.0
	# Both arcs reach higher than low: their lower tips stay clear of the pile's label.
	for arc: Vector2 in [Vector2(-0.7, 0.2), Vector2(PI - 0.2, PI + 0.7)]:
		var from := arc.x if turn > 0.0 else arc.y
		var to := arc.y if turn > 0.0 else arc.x
		canvas.draw_arc(middle, radius, from, to, 24, Color(GOLD, 0.65), 4.0, true)
		var tip := middle + Vector2(cos(to), sin(to)) * radius
		var along := Vector2(-sin(to), cos(to)) * turn
		var across := along.orthogonal()
		canvas.draw_colored_polygon(PackedVector2Array(
				[tip + along * 14.0, tip + across * 8.0, tip - across * 8.0]), Color(GOLD, 0.85))


func _draw_chip(canvas: Node2D, player: Dictionary, box: Rect2) -> void:
	var seat: int = player["seat"]
	var turn: bool = _shown["turn"] == seat and not player["out"] and _result.is_empty()
	var alpha := 1.0 if _connected(seat) and not player["out"] else 0.5
	_panel(canvas, box, Color(INK, 0.86 * alpha), TURN if turn else Color.TRANSPARENT, 3 if turn else 0)
	var middle := box.get_center().x
	var room := box.size.x - 8.0
	var lines := _name_lines(seat, 17.0, room) if box.size.x <= 100.0 \
			else PackedStringArray([_name_of(seat, 17.0, room)])
	for i in lines.size():
		_text(canvas, Vector2(middle, box.position.y + 14.0 + NAME_STEP * i), lines[i], 17.0, Color(TEXT, alpha))
	var below := NAME_STEP * (lines.size() - 1) # what a second line pushes down
	var note := ""
	if player["out"]:
		note = "saiu"
	elif not _connected(seat):
		note = "sem conexão"
	elif player["cards"] == 1:
		note = "ÚLTIMA!"
	if not player["out"]:
		var low := box.size.y - below < 80.0 # the note below needs the room
		var width := 16.0 if low else 20.0
		var size := CardView.size_of(width)
		var spot := Vector2(middle - 24.0, box.position.y + (24.0 if low else 28.0) + below)
		var baked: Dictionary = _art.face("", width)
		canvas.draw_texture_rect(baked["texture"], Rect2(spot, size), false, Color(1, 1, 1, alpha))
		_text(canvas, Vector2(middle + 14.0, spot.y + size.y / 2.0), str(player["cards"]), 24.0,
				Color(GOLD_SOFT, alpha))
	if not note.is_empty():
		var y := minf(box.end.y - 10.0, box.position.y + 66.0 + below)
		if note == "ÚLTIMA!":
			_tag(canvas, Vector2(middle, y), note, DANGER, TEXT, 12.0)
		else:
			_text(canvas, Vector2(middle, y), note, 14.0, Color(MUTED, alpha))


func _draw_over(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	if not _offer().is_empty() and not _shown["drawn_card"].is_empty():
		for i: int in _rests:
			if _shown["hand"][i] == _shown["drawn_card"]:
				_tag(canvas, _rests[i] - Vector2(0, CardView.size_of(_nodes[_hand_id(i)].width).y / 2.0 + 4.0),
						"comprada", GOLD, INK, 14.0)
				break
	var said := _status()
	_status_pill(canvas, _metrics["status"], said[0], said[1])
	_draw_reveal(canvas)
	if not _picking.is_empty():
		var middle: Vector2 = _design_size() / 2.0
		canvas.draw_rect(_visible, Color(INK, 0.6))
		_panel(canvas, Rect2(middle - Vector2(172, 126), Vector2(344, 272)), Color(INK, 0.96), GOLD, 3)
		_text(canvas, middle - Vector2(0, 102), "Escolha a cor", 24.0, GOLD_SOFT)
	_draw_buttons(canvas)


## When the match ends, what the others still held.
func _draw_reveal(canvas: Node2D) -> void:
	var reveal: Array = _shown["reveal"]
	if reveal.is_empty():
		return
	var rows := reveal.filter(func(hand: Dictionary) -> bool: return not hand["cards"].is_empty())
	if rows.is_empty():
		return
	var design := _design_size()
	var width := minf(design.x - 16.0, 420.0)
	var box := Rect2(Vector2((design.x - width) / 2.0, _metrics["call"].y + 56.0), Vector2(width, 54.0 * rows.size() + 10.0))
	_panel(canvas, box, Color(INK, 0.95))
	var mini := 30.0
	var size := CardView.size_of(mini)
	var most: int = rows.map(func(hand: Dictionary) -> int: return hand["cards"].size()).max()
	var names := _reveal_names(width, mini, most)
	for row in rows.size():
		var y := box.position.y + 9.0 + 54.0 * row
		_text(canvas, Vector2(box.position.x + 10, y + size.y / 2.0), _name_of(rows[row]["seat"], 17.0, names), 17.0,
				TEXT, -1)
		var cards: Array = rows[row]["cards"]
		var room := box.size.x - names - 30.0 - mini
		var step := minf(mini + 3.0, room / maxi(cards.size() - 1, 1))
		for i in cards.size():
			var baked: Dictionary = _art.face(cards[i], mini)
			canvas.draw_texture_rect(baked["texture"],
					Rect2(Vector2(box.position.x + names + 16.0 + i * step, y), size), false)


## The width for the names in the revealed hands: what the longest hand leaves.
static func _reveal_names(width: float, card: float, most: int) -> float:
	return clampf(width - 30.0 - card - (card + 3.0) * (most - 1), 90.0, 220.0)


## The sentence that says whose turn it is and what is asked.
func _status() -> Array:
	var offer := _offer()
	if not _picking.is_empty():
		return ["", false]
	if not offer.is_empty():
		if offer["pass"]:
			return ["Jogue a carta comprada ou passe", true] if not offer["play"].is_empty() \
					else ["A carta não serve: passe", true]
		if offer["play"].is_empty():
			return ["Sem carta que sirva: compre", true]
		if _selected >= 0:
			return ["Toque de novo para jogar", true]
		return ["Sua vez: jogue %s" % _wanted(), true]
	if not _shown["reveal"].is_empty():
		return ["", false] # the title and the hands say it
	if not _result.is_empty():
		return [_winner(19.0, 180.0), false]
	var turn: int = _shown["turn"]
	if turn < 0 or _pending:
		return ["", false]
	if turn == _your_seat:
		return ["Sua vez", true]
	return ["Vez de " + _name_of(turn, 19.0, 180.0), false]


## What can be matched: the colour in force, or the value on top.
func _wanted() -> String:
	var colour: String = Cards.COLOUR_NAMES[_shown["colour"]]
	var what := Cards.parse(_shown["top"])
	if what["kind"] != "discard":
		return colour
	var value: String = {"skip": "Pula", "reverse": "Inverte", "draw2": "+2"}.get(what["value"], what["value"])
	return "%s ou %s" % [colour, value]
