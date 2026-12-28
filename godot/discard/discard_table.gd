extends "res://shared/wood/card_table.gd"
## The table of the discard game. It decides no rule: it draws view, events and secret, and offers only the
## legal intents.

const Model := preload("res://discard/model.gd")
const HandLayout := preload("res://discard/hand_layout.gd")
const DunoCards := preload("res://discard/wood_cards.gd")

# The three compositions (`_shape`), in table units: the canvas is what the hub's plates leave (sheet B of HUB-84),
# so nothing of a person is drawn here. `sheet` holds the blocks, with the sentence over them when one is needed.
const WIDE := {
	"size": Vector2(928, 590), "heart": Vector2(464, 196), "pile": Vector2(400, 196), "top": Vector2(534, 196),
	"pile_card": 84.0, "top_card": 96.0, "colour": Vector2(534, 298), "status": Vector2(464, 312),
	"hand": Rect2(60, 356, 808, 222), "hand_card": 96.0, "call": Vector2(196, 196), "call_size": 36.0,
	"sheet": Rect2(656, 214, 262, 110),
}
const SQUARE := {
	"size": Vector2(600, 450), "heart": Vector2(300, 92), "pile": Vector2(244, 92), "top": Vector2(356, 92),
	"pile_card": 58.0, "top_card": 68.0, "colour": Vector2(356, 160), "status": Vector2(300, 160),
	"hand": Rect2(10, 278, 580, 166), "hand_card": 70.0, "call": Vector2(300, 214), "call_size": 30.0,
	"sheet": Rect2(110, 182, 380, 92),
}
const TALL := {
	"size": Vector2(390, 500), "heart": Vector2(195, 96), "pile": Vector2(132, 96), "top": Vector2(256, 96),
	"pile_card": 64.0, "top_card": 76.0, "colour": Vector2(256, 176), "status": Vector2(195, 176),
	"hand": Rect2(6, 298, 378, 198), "hand_card": 70.0, "call": Vector2(195, 240), "call_size": 38.0,
	"sheet": Rect2(6, 196, 378, 96),
}
const HAND := 7 # dealt to each at the start (the rules)
const PLAY_HOLD := 0.3
const DRAW_STEP := 0.12
const GATHER_MAX := 12
const FINAL_STAY := 0.48 # leave room for the 1.25 s paper inside the hub’s 2 s wait
const SAY_HOLD := 0.75
const RESHUFFLE_HOLD := Wood.GATHER + Deck.SHUFFLE + 0.05 # inside the server's wait for it (SHUFFLE_MS)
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
var _end := {} # {seq, reveal} of the match that ended on this board
var _arrival := {} # last authoritative view and offer while events are in flight
var _resting := true # the last moment of the update is on the table
var _untold := false # a new match is being shuffled and dealt: the colour in force is not said yet


func _init() -> void:
	_art.free()
	_art = DunoCards.new()


func _ready() -> void:
	super()
	_deck.per_layer = 8 # 108 cards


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
	var deals := events.any(func(event: Dictionary) -> bool: return event["type"] == "deal")
	if deals:
		_end = {}
		_result = {}
		_result_seq = -1
		_put_paper_away()
	var after := view.duplicate(true)
	after["hand"] = secret.get("hand", [])
	after["drawn_card"] = secret.get("drawn", "")
	after["seated"] = not secret.is_empty()
	after["reveal"] = []
	for event in events:
		if event["type"] == "end":
			after["reveal"] = event["hands"]
	# The hands stay on the final board, also when it is sent again without its events.
	if not after["reveal"].is_empty():
		_end = {"seq": message["seq"], "reveal": after["reveal"]}
	elif message["seq"] == _end.get("seq") and after["top"] == _shown.get("top"):
		after["reveal"] = _end["reveal"]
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
	_untold = false
	_hide_call()
	_sounds.hush()
	_stop_feedback()
	_deck.still(_deck.left)
	_drop_leaving()
	for node: Node2D in _nodes.values():
		node.face_up = 1.0
	if not message["animate"] or (_shown.is_empty() and not deals):
		_under_top = ""
		_shown = after
		_arrive(after, legal, false)
		_settle_view(0.0)
		return
	if _reduced:
		if deals:
			_under_top = ""
			_shown = after
		_arrive(after, legal, false)
		_reduced_cues(events, after)
		_settle_view(0.0)
		return
	_arrival = {"state": after, "legal": legal}
	_resting = false
	_legal = []
	if not _shown.is_empty():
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
	_later(at, _arrive.bind(after, legal, true))
	_settle_view(at + MOVE)


func apply_result(message: Dictionary) -> void:
	if _ending_due and _result_seq == _seq and _result == message["result"]:
		return
	var chosen := not _picking.is_empty() or _selected >= 0
	_picking = ""
	_selected = -1
	super(message)
	if chosen:
		_refresh(false)
	else: # placing again would end the winning card's flight
		_on_table_changed()


func apply_settings(message: Dictionary) -> void:
	var snap: bool = message["reducedMotion"] and not _reduced
	super(message)
	if snap:
		_deck.still(_deck.left)
		_untold = false
	if not snap or (_arrival.is_empty() and not (_ending_due and not _end_told()) and not _ending.is_running()):
		return
	var hear_result := _ending_due and not _end_told()
	_settle_round += 1
	_stop_feedback()
	_drop_leaving()
	_hide_call()
	if not _arrival.is_empty():
		_arrive(_arrival["state"], _arrival["legal"], false)
	for node: Node2D in _nodes.values():
		node.face_up = 1.0
	_settle_view(0.0)
	if _ending_due:
		_throw_paper(false, hear_result)


## The static board is ready before a reduced-motion update is acknowledged.
func _settle_view(hold: float) -> void:
	if not _reduced:
		_settle_after(hold, _seq)
		return
	_rest_at = Time.get_ticks_msec()
	_match_ended = false
	_settle.call_deferred(_settle_round, _seq)


## Preserve the cues in event order without holding back the next hand or its controls.
func _reduced_cues(events: Array[Dictionary], after: Dictionary) -> void:
	var ended := events.any(func(event: Dictionary) -> bool: return event["type"] == "end")
	var forced := false
	var wait := 0.0
	for event in events:
		if ended and event["type"] != "play":
			continue
		match event["type"]:
			"deal":
				_sounds.play("deal", wait)
			"shuffle":
				_sounds.play("shuffle.cards", wait)
				_later(wait, _say.bind("Embaralhou", "o descarte voltou ao monte", MUTED, "deal"))
			"play":
				_sounds.play("card", wait)
			"draw":
				if event["forced"]:
					_sounds.play("call", wait)
				for i in event["count"]:
					_sounds.play("draw", wait + i * DRAW_STEP)
				wait += event["count"] * DRAW_STEP
			"skip":
				if not forced:
					_sounds.play("call", wait)
			"reverse":
				if _active(after) > 2:
					_sounds.play("call", wait)
			"last_card":
				_later(wait, _show_last.bind(event["seat"]))
			"pass", "eliminated":
				_sounds.play("knock", wait)
		forced = event["type"] == "draw" and event["forced"]


func _arrive(state: Dictionary, legal: Dictionary, motion: bool) -> void:
	_arrival.clear()
	if not _shown.is_empty() and state["top"] != _shown["top"]:
		# The pile changed by something no event told: show the card, without a flight.
		_put_on_top(state["top"])
	_shown = state
	_resting = true
	_untold = false
	var offers: bool = not legal.is_empty() and (not legal["play"].is_empty() or legal["draw"] or legal["pass"])
	_legal = [legal] if offers else []
	_refresh(motion)


func _put_on_top(card: String) -> void:
	_under_top = _shown.get("top", "")
	_shown["top"] = card
	_plays += 1


func _stage(event: Dictionary, at: float, after: Dictionary, after_forced: bool) -> float:
	match event["type"]:
		"deal":
			var ready := at + _gather_time(mini(_nodes.size(), GATHER_MAX)) + Deck.SHUFFLE
			_later(at, _show_shuffle.bind(after))
			_later(ready, _show_deal.bind(after, event["first"]))
			return ready + Deck.deal_time(_active(after) * HAND + 1) + Wood.TURN_TIME
		"play":
			_later(at, _show_play.bind(event["seat"], event["card"], event["colour"]))
			return at + PLAY_HOLD
		"draw":
			_later(at, _show_draw.bind(event["seat"], event["count"], event["forced"], after))
			return at + DRAW_STEP * event["count"] + (SAY_HOLD if event["forced"] else MOVE)
		"skip":
			if after_forced:
				return at # the cards to draw already said who loses the turn
			var sub := _who(event["seat"], "perde a vez")
			if _active(after) == 2: # with two, the turn stays with whoever played (d-8)
				sub = _who(after["turn"], "joga de novo")
			_later(at, _say.bind("Pulou!", sub, GOLD_SOFT, "call"))
			return at + SAY_HOLD
		"reverse":
			if _active(after) == 2: # no direction with two: only the skip is told (d-9)
				return at
			_later(at, _show_reverse.bind(event["direction"]))
			return at + SAY_HOLD
		"pass":
			_later(at, _say.bind("Passou", _who(event["seat"], "passa a vez"), MUTED, "knock"))
			return at + SAY_HOLD * 0.6
		"shuffle":
			_later(at, _show_reshuffle.bind(event["pile"]))
			return at + RESHUFFLE_HOLD
		"last_card":
			_later(at, _show_last.bind(event["seat"]))
			return at + SAY_HOLD
		"eliminated":
			_later(at, _say.bind("Saiu", _who(event["seat"], "saiu da partida"), MUTED, "knock"))
			return at + SAY_HOLD
	return at # the end: the hands show as the table arrives, and the end effect says who won


func _active(state: Dictionary) -> int:
	return state["players"].filter(func(player: Dictionary) -> bool: return not player["out"]).size()


func _who(seat: int, what: String) -> String:
	return "%s %s" % ["Você" if _is_you(seat) else _name_of(seat, 20.0, 150.0), what]


## A new match: what is on the table goes back into the pile, and all 108 are shuffled where it lies.
func _show_shuffle(after: Dictionary) -> void:
	_hide_call()
	var old_cards := _nodes.keys().slice(0, GATHER_MAX)
	var took := _gather(old_cards, _metrics["pile"], _metrics["pile_card"], not _reduced)
	_clear_cards()
	_under_top = ""
	_shown = after.duplicate(true)
	_shown["turn"] = -1
	_shown["hand"] = [] # not dealt yet
	_shown["top"] = ""
	_untold = true
	_lay_deck()
	_deck.still(0)
	_deck.fill(Model.MOST, took)
	_deck.shuffle(took)
	_sounds.play("shuffle.cards", took)
	_refresh(false)


## One card at a time around the table to everyone, then the first of the discards.
func _show_deal(after: Dictionary, first: int) -> void:
	_plays += 1
	_shown["top"] = after["top"]
	_shown["hand"] = after["hand"].duplicate()
	_refresh(false) # the cards at their places, from which they are then dealt
	var mine: Array = HandLayout.order(_shown["hand"]).map(_hand_id)
	var seats: Array = _shown["players"].filter(func(player: Dictionary) -> bool: return not player["out"]) \
			.map(func(player: Dictionary) -> int: return player["seat"])
	var turns := Deck.turns(seats, first, HAND).map(func(seat: int) -> Dictionary:
		if _match_seat != null and _is_you(seat) and not mine.is_empty():
			return {"id": mine.pop_front()}
		return {"to": _seat_spot(seat)})
	turns.append({"id": "t%d" % _plays})
	_deck.still(Model.MOST)
	var took := _deal(_deck, turns)
	_later(took + Wood.TURN_TIME, _tell_colour)


func _tell_colour() -> void:
	_untold = false
	_on_table_changed()


## The pile ran out: the discards but the top one go back into it and are shuffled there.
func _show_reshuffle(count: int) -> void:
	var under := "t%d" % (_plays - 1)
	_gather([under], _metrics["pile"], _metrics["pile_card"], true)
	_under_top = ""
	var spots := []
	for i in 5: # backs of the others under it
		spots.append(_metrics["top"] + Vector2(i - 2, i - 2) * 5.0)
	_collect(spots, _metrics["pile"], _metrics["pile_card"])
	_shown["pile"] = count
	_lay_deck()
	_deck.still(0)
	_deck.fill(count, Wood.GATHER)
	_deck.shuffle(Wood.GATHER)
	_sounds.play("shuffle.cards", Wood.GATHER)
	_show_call("Embaralhou", "o descarte voltou ao monte", MUTED, _metrics["call"], _metrics["call_size"] * 0.7, true)
	_later(RESHUFFLE_HOLD - 0.05, _hide_call)
	_refresh(false)


func _lay_deck() -> void:
	_deck.position = _metrics["pile"]
	_deck.width = _metrics["pile_card"]


## At most a few backs are in flight at once. Shared placement discards them when the table changes.
func _deal_backs(seat: int, count: int, after: float, step: float) -> void:
	var first := _over.get_child_count()
	for i in count:
		_fly("", _metrics["pile"], _seat_spot(seat), _metrics["pile_card"], after + i * step)
	for i in range(first, _over.get_child_count()):
		_leaving.append(_over.get_child(i))


func _show_play(seat: int, card: String, colour: int) -> void:
	_hide_call()
	var from: Variant = null
	if _is_you(seat):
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
	_sounds.play("card", 0.0 if _reduced else MOVE) # heard where it lands
	var id := "t%d" % _plays
	_refresh(not _reduced, {id: from})
	var card_node: Node2D = _nodes.get(id)
	if not _reduced and card_node != null:
		card_node.lift = 1.0
		_feedback_tween(card_node).tween_property(card_node, "lift", 0.0, MOVE).set_trans(Tween.TRANS_CUBIC) \
				.set_ease(Tween.EASE_IN)


func _show_draw(seat: int, count: int, forced: bool, after: Dictionary) -> void:
	for player: Dictionary in _shown["players"]:
		if player["seat"] == seat:
			player["cards"] += count
	_shown["pile"] = after["pile"]
	var from := {}
	if _is_you(seat):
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
		_deal_backs(seat, count, 0.0, DRAW_STEP)
	if forced:
		_show_call("+%d" % count, _who(seat, "compra %d e perde a vez" % count), GOLD_SOFT, _metrics["call"],
				_metrics["call_size"], not _reduced)
		_later(SAY_HOLD + DRAW_STEP * count - 0.05, _hide_call)
		_sounds.play("call")
	for i in count:
		_sounds.play("draw", i * DRAW_STEP)
	_refresh(not _reduced, from)
	if not _reduced:
		var dealt := 0
		for index in HandLayout.order(_shown["hand"]):
			var id := _hand_id(index)
			if from.has(id):
				_turn_over(id, MOVE * 0.25 + dealt * DRAW_STEP)
				dealt += 1


func _say(title: String, sub: String, color: Color, sound: String) -> void:
	_show_call(title, sub, color, _metrics["call"], _metrics["call_size"] * 0.7, not _reduced)
	_later(SAY_HOLD - 0.05, _hide_call)
	_sounds.play(sound)


func _show_reverse(direction: int) -> void:
	_shown["direction"] = direction
	_say("Inverteu!", "o sentido mudou", GOLD_SOFT, "call")
	_refresh(false)


func _show_last(seat: int) -> void:
	_show_call("Última carta!", "Você só tem uma" if _is_you(seat)
			else "%s só tem uma" % _name_of(seat, 20.0, 150.0), GOLD_SOFT, _metrics["call"],
			_metrics["call_size"] * 0.75, not _reduced)
	_later(SAY_HOLD - 0.05, _hide_call)
	_sounds.play("call")


func _on_rejected() -> void:
	var refused := _selected
	_picking = ""
	_selected = -1
	_sounds.play("refused")
	_refresh(not _reduced)
	if not _reduced and _rests.has(refused):
		_shake(_nodes[_hand_id(refused)], _rests[refused], MOVE)


# --- layout -------------------------------------------------------------------

func _design_size() -> Vector2:
	_metrics = {"wide": WIDE, "square": SQUARE, "tall": TALL}[_shape()]
	return _metrics["size"]


func _sheet_box() -> Rect2:
	return _metrics["sheet"]


func _call_spot() -> Vector2:
	return _metrics["call"]


func _call_size() -> float:
	return _metrics["call_size"]


func _heart() -> Vector2:
	return _metrics["heart"]


func _on_table_changed() -> void:
	_under.queue_redraw()
	_over.queue_redraw()


func _accepts_input() -> bool:
	return not _shown.is_empty()


func _seat_list() -> Array:
	return _shown["players"].map(func(player: Dictionary) -> int: return player["seat"])


## Just off the canvas, towards the seat's plate, which the hub draws; your own hand is on the table.
func _seat_spot(seat: int) -> Vector2:
	if _shown.is_empty():
		return _heart()
	var side := _side_of(seat, _seat_list())
	if side == "bottom":
		return _metrics["hand"].get_center() if _match_seat != null else Vector2(_heart().x, _area().end.y + OFF)
	return plate_spot(side, PLACES[_shown["players"].size() - 1], _area(), _shape() == "tall")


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
	if not _shown["top"].is_empty(): # not while a new match is shuffled
		goals["t%d" % _plays] = {"card": _shown["top"], "position": top, "width": _metrics["top_card"],
				"rotation": 0.05 if _plays % 2 == 0 else -0.04, "z": 2}
	if not _deck.busy():
		_deck.still(_shown["pile"])
		_lay_deck()

	# At the end this person's hand is shown with the others', where it was.
	var hand: Array = _shown["hand"] if _shown["reveal"].is_empty() else []
	var order := HandLayout.order(hand)
	var placed := HandLayout.layout(hand.size(), _metrics["hand"], _metrics["hand_card"])
	_strip = placed["strip"]
	var width: float = placed["width"]
	var playable: Array = offer.get("play", [])
	var some_unplayable := hand.any(func(card: String) -> bool: return not playable.has(card))
	var dealt := 0
	for slot in order.size():
		var index := order[slot]
		var card: String = hand[index]
		var at: Vector2 = placed["spots"][slot]
		var raised := some_unplayable and playable.has(card)
		if raised:
			at.y -= 14.0
		_rests[index] = at
		goals[_hand_id(index)] = {"card": card, "position": at, "width": width,
				"z": 3, "lift": 1.0 if index == _selected else 0.75 if raised else 0.0,
				# In a full hand a few units of lift are lost between the rows: what does not fit is dimmed.
				"dim": not offer.is_empty() and not playable.has(card)}
		if from.has(_hand_id(index)):
			goals[_hand_id(index)]["delay"] = dealt * DRAW_STEP
			dealt += 1
		var size := CardView.size_of(width)
		_hits.append({"rect": Rect2(at - size / 2.0, size), "index": index})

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
		var middle := _picker_middle()
		for i in 4:
			var at := middle + Vector2(-156.0 + 160.0 * (i % 2), -78.0 + 74.0 * (i / 2))
			_button("colour%d" % i, Rect2(at, Vector2(152, 66)), Cards.COLOUR_NAMES[i], "quiet")
		_button("back", Rect2(middle + Vector2(-76, 78), Vector2(152, 56)), "Voltar", "stop")
		return
	if offer.is_empty():
		return
	var blocks := []
	if offer["draw"]:
		blocks.append(["draw", "Comprar", "go" if offer["play"].is_empty() else "quiet", ""])
	if offer["pass"]:
		blocks.append(["pass", "Passar", "go" if offer["play"].is_empty() else "stop", ""])
	if not blocks.is_empty():
		_row(blocks)
		if _metrics == SQUARE:
			for button: Dictionary in _buttons:
				var rect: Rect2 = button["rect"]
				rect.size.y = 58.0
				button["rect"] = rect


# --- input --------------------------------------------------------------------

func _hand_ids() -> Array:
	return range(_shown.get("hand", []).size()).map(_hand_id)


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
		_sounds.play("refused")
		if not _reduced:
			_shake(_nodes[_hand_id(index)], _rests[index], 0.0)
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
	if move["type"] == "play":
		_announced = false # a turn that comes straight back is told again
	_emit_intent(move)
	_refresh(not _reduced)


func _pile_rect() -> Rect2:
	var size := CardView.size_of(_metrics["pile_card"])
	return Rect2(_metrics["pile"] - size / 2.0, size)


# --- keyboard -----------------------------------------------------------------

## The cards that may be played, each by the part no other card lies on, then the pile. None while a colour is asked.
func _key_cards() -> Array:
	var targets: Array = []
	if not _picking.is_empty():
		return targets
	var offer := _offer()
	for i in _hits.size():
		var index: int = _hits[i]["index"]
		if not offer["play"].has(_shown["hand"][index]):
			continue
		var card: Rect2 = _hits[i]["rect"]
		var seen := card
		for over: Dictionary in _hits.slice(i + 1):
			var above: Rect2 = over["rect"]
			if not seen.intersects(above):
				continue
			if above.position.y - card.position.y > 20.0: # the row below; a raised card stands 14 higher
				seen.end.y = above.position.y
			elif above.position.x > seen.position.x:
				seen.end.x = above.position.x
		targets.append({"id": index, "rect": seen})
	if offer["draw"]:
		var pile := _pile_rect()
		pile.end.y -= 14.0 # clear the paper that overlaps the bottom of the pile
		targets.append({"id": -1, "rect": pile})
	return targets


## Going back costs nothing: the choice of colour starts there.
func _key_question() -> String:
	return "" if _picking.is_empty() else "back"


func _key_give_up() -> void:
	if not _picking.is_empty():
		_keyboard._from = _selected # back to the wild, not to a block that goes with the panel
		_on_button("back")
	elif _selected >= 0:
		_selected = -1
		_refresh(not _reduced)


# --- drawing ------------------------------------------------------------------

func _draw_under(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	if _shown["reveal"].is_empty():
		_draw_direction(canvas)
	_draw_pile(canvas)
	if _shown["reveal"].is_empty() and not _untold:
		_draw_colour(canvas)


## The pile itself is `_deck`; this says how many it holds, once it lies still.
func _draw_pile(canvas: Node2D) -> void:
	var size := CardView.size_of(_metrics["pile_card"])
	if _shown["reveal"].is_empty() and not _untold and not _deck.busy():
		_tag(canvas, _metrics["pile"] + Vector2(0, size.y / 2.0 + 18.0), "Monte %d" % _shown["pile"], PAPER, INK_WOOD)


## The colour in force, by its symbol and its name: it is not always the colour of the card on top.
func _draw_colour(canvas: Node2D) -> void:
	var at: Vector2 = _metrics["colour"]
	var colour: int = _shown["colour"]
	var name: String = Cards.COLOUR_NAMES[colour]
	var said := "Cor: " + name
	var width := _text_width(said, 20.0) + 46.0
	var box := Rect2(at - Vector2(width / 2.0, 18), Vector2(width, 36))
	Wood.slip(canvas, box, 0.015)
	var ink: Color = INK_WOOD if colour == 2 else DunoCards.INKS[colour]
	Cards.colour_symbol(canvas, colour, Vector2(box.position.x + 20, at.y), 22.0, ink, PAPER)
	_text(canvas, Vector2(box.position.x + 36, at.y), said, 20.0, INK_WOOD, -1)


## The direction matters only while at least three seats are in play.
func _draw_direction(canvas: Node2D) -> void:
	if _active(_shown) < 3:
		return
	var clockwise: bool = _shown["direction"] != 1
	var at: Vector2 = _metrics["heart"] + Vector2(0, -_metrics["top_card"] * 0.9)
	_tag(canvas, at, "Sentido horário" if clockwise else "Sentido anti-horário", PAPER, INK_WOOD)

func _draw_over(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	if not _offer().is_empty() and not _shown["drawn_card"].is_empty():
		for i: int in _rests:
			if _shown["hand"][i] == _shown["drawn_card"]:
				_tag(canvas, _rests[i] - Vector2(0, CardView.size_of(_nodes[_hand_id(i)].width).y / 2.0 + 4.0),
						"comprada", VIOLET, TEXT, 14.0)
				break
	_draw_reveal(canvas)
	var said := _status()
	if _picking.is_empty():
		if not said[0].is_empty() or not _notice.is_empty(): # no paper with nothing to say: the blocks stand alone
			_status_pill(canvas, _metrics["status"], said[0], said[1])
	else:
		var middle := _picker_middle()
		Wood.slip(canvas, Rect2(middle - Vector2(172, 126), Vector2(344, 272)), -0.012)
		var asked := "Escolha a cor" if _notice.is_empty() else _notice
		_text(canvas, middle - Vector2(0, 102), asked, _fit_size(asked, 24.0, 320.0, 15.0), INK_WOOD)
	_draw_buttons(canvas)


## The four palette blocks carry both a symbol and the name; their hit area is the button rect.
func _draw_buttons(canvas: Node2D) -> void:
	if _picking.is_empty():
		super(canvas)
		return
	for button: Dictionary in _buttons:
		var rect: Rect2 = button["rect"]
		var down: bool = _pressed == button["id"]
		if button["id"] == "back":
			var back := Wood.block(canvas, rect, "tan", down)
			_text(canvas, back.get_center(), button["label"], 22.0, INK_WOOD)
			continue
		var color: int = button["id"].substr(6).to_int()
		var paint: Color = DunoCards.INKS[color]
		var face := Rect2(rect.position + Vector2(0, 2 if down else 0), rect.size - Vector2(0, 4))
		Wood.shadow(canvas, face, 3.0 if down else 7.0)
		Cards._round(canvas, face, 8.0, paint.darkened(0.25))
		face.size.y -= 4.0
		Cards._round(canvas, face, 8.0, paint)
		var ink := INK_WOOD if color == 2 else PAPER
		var at := face.get_center()
		Cards.colour_symbol(canvas, color, Vector2(face.position.x + 25.0, at.y), 25.0, ink, paint)
		_text(canvas, Vector2(face.position.x + 48.0, at.y), button["label"], 22.0, ink, -1)


## The middle of the choice of colour: its panel ends just above the hand.
func _picker_middle() -> Vector2:
	return Vector2(_design_size().x / 2.0, _metrics["hand"].position.y - 150.0)


func _top_edge() -> float:
	return _metrics["top"].y + CardView.size_of(_metrics["top_card"]).y / 2.0


## The paper has its own space between the played card and the revealed hands.
func _end_at() -> Vector2:
	return Vector2(_metrics["heart"].x, (_top_edge() + _hands_top()) / 2.0)


func _hands_top() -> float:
	return maxf(_top_edge() + 92.0, _design_size().y / 2.0 + 40.0)


## The revealed hands stay in seat order. Only the end paper names the outcome.
func _draw_reveal(canvas: Node2D) -> void:
	var rows: Array = _shown["reveal"].duplicate()
	if rows.is_empty():
		return
	var design := _design_size()
	var top := _hands_top()
	var high := minf(72.0, (design.y - top - 16.0) / rows.size())
	var mini := (high - 6.0) / 1.4
	var width := minf(design.x - 16.0, 520.0)
	var box := Rect2(Vector2((design.x - width) / 2.0, top), Vector2(width, high * rows.size() + 10.0))
	Wood.slip(canvas, box)
	var size := CardView.size_of(mini)
	var most: int = maxi(1, rows.map(func(hand: Dictionary) -> int: return hand["cards"].size()).max())
	var names := _reveal_names(width, mini, most)
	for row in rows.size():
		var seat: int = rows[row]["seat"]
		var y := box.position.y + 8.0 + high * row
		_text(canvas, Vector2(box.position.x + 10, y + size.y / 2.0),
				_name_of(seat, 17.0, names), 17.0, INK_WOOD, -1)
		var cards: Array = rows[row]["cards"]
		if cards.is_empty():
			_text(canvas, Vector2(box.position.x + names + 16.0, y + size.y / 2.0), "sem cartas",
					17.0, SOFT_INK, -1)
		var room := box.size.x - names - 30.0 - mini
		var step := minf(mini + 3.0, room / maxi(cards.size() - 1, 1))
		for i in cards.size():
			var baked: Dictionary = _art.face(cards[i], mini)
			canvas.draw_texture_rect(baked["texture"],
					Rect2(Vector2(box.position.x + names + 16.0 + i * step, y), size), false)


## The width for the names in the revealed hands: what the longest hand leaves.
static func _reveal_names(width: float, card: float, most: int) -> float:
	return clampf(width - 30.0 - card - (card + 3.0) * (most - 1), 90.0, 220.0)


## The sentence of what this person has to do beyond playing a card, gold; "" when nothing: whose turn it is, the
## hub's plates say.
func _status() -> Array:
	var offer := _offer()
	if not _picking.is_empty():
		return ["", false]
	if _ended():
		return [_end_line(), false]
	if not offer.is_empty():
		if offer["pass"] and _shown["drawn_card"].is_empty():
			return ["Nada para comprar: passe", true]
		if offer["pass"]:
			return ["Jogue a carta comprada ou passe", true] if not offer["play"].is_empty() \
					else ["A carta não serve: passe", true]
		if offer["play"].is_empty():
			return ["Sem carta que sirva: compre", true]
		if _selected >= 0:
			return ["Toque de novo para jogar", true]
		return ["", false]
	if not _shown["reveal"].is_empty() or not _result.is_empty():
		return ["", false] # the winner is told once the last card is at rest
	return ["Enviando a jogada" if _pending else "", false]


## The match is over and its last card is on the table.
func _ended() -> bool:
	return not _result.is_empty() and _resting


func _end_line() -> String:
	var line := super()
	return "Mesa fechada. " + line if _result.get("reason") == "blocked" else line


## Fit names to the actual paper rather than the wider viewport around it.
func _end_name(seat: int, rest: String, among := 1) -> String:
	var room := _design_size().x - 40.0 - 44.0 - Ending.SEAL - 8.0
	room -= _text_width(rest, END_LEAST) + maxi(0, among - 2) * _text_width(" e ", END_LEAST)
	return _name_of(seat, END_LEAST, room / maxi(1, among))


## The winning card hops with the win.
func _end_piece() -> Node2D:
	return _nodes.get("t%d" % _plays) if _result.get("reason") == "normal" else null


## A blocked match gives the revealed hands a brief look before the paper lands.
func _blocked_end() -> bool:
	return _end.get("seq") == _seq \
			and _end["reveal"].all(func(hand: Dictionary) -> bool: return not hand["cards"].is_empty())


func _end_pause() -> float:
	return super() + (FINAL_STAY if _blocked_end() else 0.0)


func _play_end() -> void:
	if _replayed or _reduced or not _match_ended or not _blocked_end():
		super()
		return
	_ending_due = true
	_over.queue_redraw()
	var until_rest := maxf(0.0, (_rest_at - Time.get_ticks_msec()) / 1000.0)
	_later(until_rest + FINAL_STAY, _throw_paper.bind(true))


func _throw_paper(motion: bool, heard := true) -> void:
	super(motion, heard)
	if _result.get("reason") == "blocked":
		_paper_words["why"] = "Mesa fechada"
		_ending._options["small"] = _paper_words["why"]
		_ending.place(_end_at())
