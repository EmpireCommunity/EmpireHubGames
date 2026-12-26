extends "res://shared/wood/card_table.gd"
## The truco table. It decides no rule: it draws view, events and secret, and offers only the legal intents.

const Model := preload("res://truco/model.gd")

# Safe areas of the three compositions (card_table.gd, `_shape`). All in table units. `chips` are the other seats'
# name tags, their backs beside them; `sheet` is the paper at your side, with the sentence and the blocks.
const WIDE := {
	"size": Vector2(800, 500), "heart": Vector2(400, 196), "card": 96.0, "pairs_card": 72.0,
	"pairs": {"bottom": Vector2(400, 256), "right": Vector2(480, 204), "top": Vector2(400, 150), "left": Vector2(320, 204)}, "hand": Vector2(344, 390), "hand_card": 116.0,
	"slots": {"bottom": Vector2(400, 214), "right": Vector2(452, 194), "top": Vector2(400, 176), "left": Vector2(348, 194)},
	"chips": {"top": Rect2(335, 46, 130, 32), "left": Rect2(10, 236, 120, 32), "right": Rect2(670, 236, 120, 32),
			"bottom": Rect2(335, 310, 130, 32)},
	"score": Rect2(632, 56, 156, 82), "value": Rect2(632, 148, 156, 46), "status": Vector2(400, 300),
	"deck": Vector2(142, 138), "deck_card": 70.0, "call": Vector2(562, 236), "call_size": 56.0, "ask": Vector2(562, 236),
	"ask_size": 46.0, "spread": 124.0, "sheet": Rect2(536, 374, 258, 120),
}
const TALL := {
	"size": Vector2(390, 640), "heart": Vector2(195, 252), "card": 100.0, "pairs_card": 70.0,
	"pairs": {"bottom": Vector2(195, 280), "right": Vector2(264, 276), "top": Vector2(195, 176), "left": Vector2(126, 276)}, "hand": Vector2(195, 424), "hand_card": 112.0,
	"slots": {"bottom": Vector2(195, 266), "right": Vector2(250, 252), "top": Vector2(195, 232), "left": Vector2(140, 252)},
	"chips": {"top": Rect2(130, 48, 130, 32), "left": Rect2(4, 236, 82, 32), "right": Rect2(304, 236, 82, 32),
			"bottom": Rect2(130, 352, 130, 32)},
	"score": Rect2(262, 62, 122, 82), "value": Rect2(262, 152, 122, 44), "status": Vector2(195, 540),
	"deck": Vector2(58, 128), "deck_card": 80.0, "call": Vector2(268, 268), "call_size": 56.0, "ask": Vector2(268, 289),
	"ask_size": 46.0, "spread": 119.0, "sheet": Rect2(6, 516, 378, 118),
}
const SQUARE := {
	"size": Vector2(500, 500), "heart": Vector2(250, 196), "card": 76.0, "pairs_card": 60.0,
	"pairs": {"bottom": Vector2(250, 222), "right": Vector2(316, 183), "top": Vector2(250, 138), "left": Vector2(184, 183)}, "hand": Vector2(250, 326), "hand_card": 86.0,
	"slots": {"bottom": Vector2(250, 208), "right": Vector2(292, 192), "top": Vector2(250, 176), "left": Vector2(208, 192)},
	"chips": {"top": Rect2(190, 42, 120, 30), "left": Rect2(6, 214, 104, 30), "right": Rect2(390, 214, 104, 30),
			"bottom": Rect2(190, 268, 120, 30)},
	"score": Rect2(372, 46, 122, 82), "value": Rect2(372, 136, 122, 44), "status": Vector2(250, 420),
	"deck": Vector2(52, 118), "deck_card": 56.0, "call": Vector2(366, 214), "call_size": 46.0, "ask": Vector2(366, 214),
	"ask_size": 38.0, "spread": 94.0, "sheet": Rect2(6, 394, 488, 100),
}
const MATCH_POINTS := 12
const CALLS := {3: "TRUCO!", 6: "SEIS!", 9: "NOVE!", 12: "DOZE!"}
const RAISE_LABEL := {3: "TRUCO!", 6: "Pedir 6", 9: "Pedir 9", 12: "Pedir 12"}
# How long each moment of an update stays before the next; the server's turn waits 1.5 s after a trick and 4 s
# after a hand (games.md).
const PLAY_HOLD := 0.3
const SEE_HOLD := 0.3 # the last card is seen before the trick is judged
const TRICK_HOLD := 0.65
const SAY_HOLD := 0.8
const POINTS_HOLD := 1.0 # with the gathering and the deal, inside the 4 s the server waits
const CALL_STAY := 1.3

var _metrics: Dictionary = WIDE
var _view := {} # the latest the server said
var _shown := {} # what is on the table: the view, mid way through its moments
var _covering := false
var _hits: Array[Dictionary] = [] # {rect, index}
var _rests := {} # hand index -> where that card sits
var _pending_index := -1
var _last_index := -1
var _won := -1 # the seat whose card takes the trick being shown
var _tied := false
var _second := -1 # of the turn's clock, as last drawn
var _animated := false # the last update came to be watched, not to restore a table
var _dealing := 0.0 # seconds the deck takes to have the old trick back before it deals
var _new_hand := false # and it deals one: the trick goes back into the deck, not to who took it


# --- messages -----------------------------------------------------------------

func apply_update(message: Dictionary) -> void:
	var view := Model.view(message["view"])
	var secret := {}
	if message["secret"] != null:
		secret = Model.secret(message["secret"])
	if view.is_empty() or (message["secret"] != null and secret.is_empty()):
		failed.emit("malformed truco update")
		return
	var events := Model.events(message["events"])
	_animated = message["animate"]
	_new_hand = events.any(func(event: Dictionary) -> bool: return event["type"] == "deal")
	var after := view.duplicate(true)
	after["hand"] = secret.get("hand", [])
	after["partner"] = secret.get("partner", [])
	after["seated"] = not secret.is_empty()
	var legal: Dictionary = secret.get("legal", {})

	_cancel_input() # a press began on the hand that was: its index means nothing now
	_put_paper_away()
	_seq = message["seq"]
	_forget_result(_seq)
	_settle_round += 1
	_pending = false
	_covering = false
	_last_index = _pending_index
	_pending_index = -1
	_won = -1
	_tied = false
	_view = view
	_hide_call()
	_sounds.hush()
	if not message["animate"] or _shown.is_empty():
		_arrive(after, legal, false)
		_settle_after(0.0, _seq)
		return
	_legal = [] # nothing to tap while the table is still showing what happened
	_shown["turn"] = -1
	_refresh(false)
	var at := 0.0
	for event in events:
		at = _stage(event, at, after, legal.get("answer", false))
	_later(at, _arrive.bind(after, legal, not _reduced))
	_settle_after(at + (0.0 if _reduced else MOVE), _seq)


## The table as the update leaves it, with what this person may do now.
func _arrive(state: Dictionary, legal: Dictionary, motion: bool) -> void:
	# The last trick stays on the table, under the paper of the end.
	if state["phase"] == "over" and _animated and not _shown.is_empty():
		state["trick"] = _shown["trick"]
	_shown = state
	_won = -1
	_tied = false
	var offers: bool = not legal.is_empty() and (not legal["play"].is_empty() or legal["answer"] or legal["decide"]
			or legal["raise"] > 0)
	_legal = [legal] if offers else []
	_refresh(motion)


## Puts one event on the table `at` seconds from now; returns when the next one may start.
func _stage(event: Dictionary, at: float, after: Dictionary, answers: bool) -> float:
	match event["type"]:
		"play":
			_later(at, _show_play.bind(event["seat"], event["card"]))
			return at + PLAY_HOLD
		"trick":
			_later(at + SEE_HOLD, _show_trick.bind(event["winner"], event["seat"]))
			if after["phase"] == "over": # the last trick stays, for the paper to lie on
				return at + SEE_HOLD
			var gone := at + SEE_HOLD + TRICK_HOLD
			if _new_hand: # it stays through the call of the points, and the deal gathers it
				return gone
			_later(gone, _sweep_trick.bind(event["seat"]))
			return gone + MOVE
		"raise":
			_later(at, _show_raise.bind(event["seat"], event["to"], answers))
			return at
		"accept":
			var vale := "a mão vale %d" % event["value"]
			if _duplas(): # a pair has to know who answered for it
				vale = "%s, vale %d" % [_who(event["seat"], "aceitou"), event["value"]]
			_later(at, _say.bind("Aceito!", vale, GOLD_SOFT, {"value": event["value"]}, "call"))
			return at
		"run":
			_later(at, _say.bind("Correu!", _who(event["seat"], "correu"), MUTED, {}, "knock"))
			return at + SAY_HOLD
		"eleven":
			var title := ("Vão jogar!" if _duplas() else "Vai jogar!") if event["play"] \
					else ("Correram!" if _duplas() else "Correu!")
			var whose := "%s na mão de onze" % _side_name(event["side"], 20.0, 180.0)
			_later(at, _say.bind(title, whose, GOLD_SOFT if event["play"] else MUTED, {}, "call"))
			return at + (SAY_HOLD if not event["play"] else 0.0)
		"hand_end":
			_later(at, _show_points.bind(event["winner"], event["points"], after["phase"] == "over"))
			return at if after["phase"] == "over" else at + POINTS_HOLD
		"deal":
			_later(at, _show_deal.bind(after))
			return at + Wood.GATHER + Wood.GATHER_GAP + Wood.DEAL_TIME + Wood.DEAL_GAP * 2.0 + Wood.TURN_TIME # the faces turn on their own, within the server's wait
	return at


func _show_play(seat: int, card: String) -> void:
	_hide_call()
	var trick: Array = _shown["trick"].duplicate()
	trick.append({"seat": seat, "card": card})
	_shown["trick"] = trick
	for player: Dictionary in _shown["players"]:
		if player["seat"] == seat:
			player["cards"] = maxi(0, player["cards"] - 1)
	var from := {}
	if _is_you(seat):
		var hand: Array = _shown["hand"].duplicate()
		var index := hand.find(card) if not card.is_empty() and hand.has(card) else _last_index
		if index < 0 or index >= hand.size():
			index = hand.size() - 1
		if index >= 0:
			if _rests.has(index):
				from[_trick_id(seat, card)] = _rests[index]
			hand.remove_at(index)
		_shown["hand"] = hand
	_sounds.play("card", 0.0 if _reduced else MOVE) # heard where it lands
	_refresh(not _reduced, from)


func _show_trick(winner: int, seat: int) -> void:
	_shown["tricks"] = _shown["tricks"] + [winner]
	_won = seat if winner >= 0 else -1
	_tied = winner < 0
	if _won >= 0:
		_sounds.play("capture")
	else:
		_sounds.play("knock")
	_refresh(not _reduced)


func _sweep_trick(seat: int) -> void:
	var ids: Array = _shown["trick"].map(func(entry: Dictionary) -> String: return _trick_id(entry["seat"], entry["card"]))
	var to: Vector2 = _metrics["heart"]
	if seat >= 0:
		to = _seat_spot(seat)
	_shown["trick"] = []
	_won = -1
	_tied = false
	_sweep(ids, to, not _reduced)
	_refresh(not _reduced)


## Whoever must answer needs the vira, the manilha and the own hand in view: the call is then small and over the
## far seat, and the status line says who asked and for how much.
func _show_raise(seat: int, to: int, answers: bool) -> void:
	_shown["phase"] = "raise"
	_shown["raise"] = {"by": seat, "to": to}
	_shown["turn"] = -1
	var who := "Você" if _is_you(seat) else _name_of(seat, 20.0, 160.0)
	var sub := "%s pediu" % who if answers else "%s pediu, valendo %d" % [who, to]
	_show_call(CALLS[to], sub, GOLD_SOFT, _metrics["ask" if answers else "call"],
			_metrics["ask_size" if answers else "call_size"], not _reduced)
	_later(CALL_STAY, _hide_call)
	_sounds.play("call")
	if not _reduced:
		_jolt()
	_refresh(false)


func _call_spot() -> Vector2:
	var offer := _offer()
	return _metrics["ask" if not offer.is_empty() and offer["answer"] else "call"]


func _call_size() -> float:
	return _metrics["call_size"]


func _say(title: String, sub: String, color: Color, changes: Dictionary, sound: String) -> void:
	_shown.merge(changes, true)
	_shown["raise"] = {}
	_show_call(title, sub, color, _metrics["call"], 52.0, not _reduced)
	_later(SAY_HOLD, _hide_call)
	_sounds.play(sound)
	_refresh(false)


func _show_points(winner: int, points: int, last: bool) -> void:
	_shown["raise"] = {}
	var title := "Empate!"
	var sub := "ninguém pontua"
	if winner >= 0:
		var score: Array = _shown["points"].duplicate()
		score[winner] = mini(MATCH_POINTS, score[winner] + points)
		_shown["points"] = score
		title = "%s +%d" % [_side_name(winner, 46.0, 170.0), points]
		sub = "%d x %d" % [score[_first_side()], score[1 - _first_side()]]
	if not last: # the deciding hand is said by the paper of the end
		_show_call(title, sub, GOLD_SOFT, _metrics["call"], 46.0, not _reduced)
		_later(POINTS_HOLD - 0.05, _hide_call)
		_sounds.play("points" if winner >= 0 else "round")
	_refresh(false)


func _show_deal(after: Dictionary) -> void:
	_hide_call()
	var gathered := _gather(_shown["trick"].map(func(entry: Dictionary) -> String:
			return _trick_id(entry["seat"], entry["card"])), _metrics["deck"], _metrics["deck_card"], not _reduced)
	_won = -1
	_clear_cards()
	for key: String in ["vira", "manilha", "hand", "players", "seated", "partner", "iron", "points"]:
		_shown[key] = after[key].duplicate(true) if after[key] is Array else after[key]
	_shown["trick"] = []
	_shown["tricks"] = []
	_shown["raise"] = {}
	_shown["value"] = 1
	_shown["phase"] = "play"
	for player: Dictionary in _shown["players"]:
		player["cards"] = 3
	var from := {}
	for i in _shown["hand"].size():
		from[_hand_id(i, _shown["hand"][i])] = _metrics["deck"]
	for i in (1 if _reduced else maxi(_shown["hand"].size(), 1)):
		_sounds.play("deal", gathered + i * Wood.DEAL_GAP) # one for each card that slides in
	_dealing = gathered
	_refresh(not _reduced, from)
	_dealing = 0.0
	if not _reduced:
		_turn_over("vira", gathered + Wood.DEAL_TIME)
		var hand: Array = _shown["hand"]
		for i in hand.size():
			if not hand[i].is_empty(): # the iron hand stays face down
				_turn_over(_hand_id(i, hand[i]), gathered + Wood.DEAL_TIME + i * Wood.DEAL_GAP) # each as it lands
	if _shown["iron"] or after["phase"] == "eleven":
		var whose := "" if _shown["iron"] else _side_name(_eleven_side(), 20.0, 220.0)
		_show_call("Mão de ferro" if _shown["iron"] else "Mão de onze", whose, GOLD_SOFT, _metrics["call"], 40.0,
				not _reduced)
		_later(SAY_HOLD, _hide_call)


func _on_rejected() -> void:
	var index := _pending_index
	_pending_index = -1
	_covering = false
	_sounds.play("refused")
	_refresh(not _reduced)
	if not _reduced and index >= 0 and index < _shown["hand"].size():
		var id := _hand_id(index, _shown["hand"][index])
		if _nodes.has(id):
			_shake(_nodes[id], _rests[index], MOVE)


# --- layout -------------------------------------------------------------------

func _design_size() -> Vector2:
	_metrics = {"wide": WIDE, "square": SQUARE, "tall": TALL}[_shape()]
	return _metrics["size"]


func _heart() -> Vector2:
	return _metrics["heart"]


## Pairs put four cards on the table: smaller and set apart, so that the partner's is never under another.
func _slots() -> Dictionary:
	return _metrics["pairs" if not _shown.is_empty() and _duplas() else "slots"]


func _trick_width() -> float:
	return _metrics["pairs_card" if not _shown.is_empty() and _duplas() else "card"]


func _sheet_box() -> Rect2:
	return _metrics["sheet"]


## Over the lower part of the last trick.
func _end_at() -> Vector2:
	return Vector2(_design_size().x / 2.0, _metrics["heart"].y + CardView.size_of(_trick_width()).y * 0.55)


func _end_neighbours() -> Array:
	return _shown.get("trick", []).map(func(entry: Dictionary) -> Node2D:
		return _nodes.get(_trick_id(entry["seat"], entry["card"]))).filter(func(node: Variant) -> bool:
		return node != null)


func apply_result(message: Dictionary) -> void:
	super(message)
	_on_table_changed() # the line now says who won


func _on_table_changed() -> void:
	_under.queue_redraw()
	_over.queue_redraw()


func _accepts_input() -> bool:
	return not _shown.is_empty()


func _seat_list() -> Array:
	return _shown["players"].map(func(player: Dictionary) -> int: return player["seat"])


## The side listed first and called "Nós": this person's, or side 0 for a spectator.
func _first_side() -> int:
	return 0 if _match_seat == null else int(_match_seat) % 2


func _duplas() -> bool:
	return _shown["players"].size() > 2


func _side_name(side: int, size: float, width: float) -> String:
	var seats: Array = _shown["teams"][side]
	if _match_seat != null:
		if _duplas():
			return "Nós" if side == _first_side() else "Eles"
		if seats.has(_match_seat):
			return "Você"
	var count := maxi(seats.size(), 1)
	var each := (width - _text_width(" + ", size) * (count - 1)) / count
	return " + ".join(seats.map(func(seat: int) -> String: return _name_of(seat, size, each)))


func _who(seat: int, what: String) -> String:
	return "%s %s" % ["Você" if _is_you(seat) else _name_of(seat, 20.0, 150.0), what]


func _hand_id(index: int, card: String) -> String:
	return card if not card.is_empty() else "h%d" % index


func _trick_id(seat: int, card: String) -> String:
	return card if not card.is_empty() else "t%d" % seat


## Where a seat's cards come from and go back to.
## The card left from the last trick hops with the win, when its owner won.
func _end_piece() -> Node2D:
	for entry: Dictionary in _shown.get("trick", []):
		if _result.get("reason") == "normal" and _winners().has(entry["seat"]):
			return _nodes.get(_trick_id(entry["seat"], entry["card"]))
	return null


func _seat_spot(seat: int) -> Vector2:
	if _shown.is_empty():
		return _heart()
	var side := _side_of(seat, _seat_list())
	if side == "bottom" and _match_seat != null:
		return _metrics["hand"]
	var chip: Rect2 = _metrics["chips"][side]
	return chip.get_center()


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
	var width := _trick_width()

	var deck: Vector2 = _metrics["deck"]
	var small: float = _metrics["deck_card"]
	goals["vira"] = {"card": _shown["vira"], "position": deck + Vector2(small * 0.42, small * 0.22), "width": small,
			"rotation": PI / 2.0}

	var trick: Array = _shown["trick"]
	var seats := _seat_list()
	for i in trick.size():
		var entry: Dictionary = trick[i]
		var seat: int = entry["seat"]
		var side := _side_of(seat, seats)
		var id := _trick_id(seat, entry["card"])
		var turned: float = {"bottom": 0.0, "right": 0.06, "top": -0.03, "left": -0.06}[side]
		goals[id] = {"card": entry["card"], "position": _slots()[side], "width": width, "rotation": turned,
				"ring": CHOICE if seat == _won else Color.TRANSPARENT, "z": 3 if seat == _won else 1,
				"dim": entry["card"].is_empty(), "lift": 1.0 if seat == _won else 0.0}
		if not from.has(id) and not _nodes.has(id):
			from[id] = _seat_spot(seat)

	var hand: Array = _shown["hand"]
	var big: float = _metrics["hand_card"]
	var centre: Vector2 = _metrics["hand"]
	var spread: float = _metrics["spread"]
	var playable: Array = offer.get("play", [])
	for i in hand.size():
		var at := centre + Vector2((i - (hand.size() - 1) / 2.0) * spread, 0)
		var can := playable.has(i)
		if can:
			at.y -= 8.0
		if i == _pending_index:
			at.y -= 24.0
		_rests[i] = at
		goals[_hand_id(i, hand[i])] = {"card": hand[i], "position": at, "width": big,
				"rotation": (i - (hand.size() - 1) / 2.0) * 0.06,
				"ring": _ring_of(can, playable.size(), hand.size()), "dim": can and _covering, "z": 4, "delay": _dealing + i * Wood.DEAL_GAP,
				"time": Wood.DEAL_TIME, "lift": 1.0 if i == _pending_index else 0.0}
		if can:
			var size := CardView.size_of(big)
			_hits.append({"rect": Rect2(at - size / 2.0, size).grow_individual(4, 8, 4, 12), "index": i})

	if _shown["phase"] == "eleven":
		var partner: Array = _shown["partner"]
		var middle: Vector2 = _metrics["heart"]
		for i in partner.size():
			var at := middle + Vector2((i - (partner.size() - 1) / 2.0) * (width + 8.0), 0)
			goals[partner[i]] = {"card": partner[i], "position": at, "width": width, "z": 2}
			if not _nodes.has(partner[i]):
				from[partner[i]] = _metrics["chips"]["top"].get_center()

	_build_buttons(offer)
	_place(goals, animate and not _reduced, from)
	_drop_unused_art()
	_under.queue_redraw()
	_over.queue_redraw()


func _build_buttons(offer: Dictionary) -> void:
	if offer.is_empty():
		return
	var value: int = _shown["value"]
	if offer["decide"]:
		_row([["run", "Correr", "stop", "eles +1"], ["go", "Jogar", "go", "a mão vale 3"]])
	elif offer["answer"]:
		var to: int = _shown["raise"].get("to", value)
		var answers := [["run", "Correr", "stop", "eles +%d" % value], ["accept", "Aceitar", "go", "vale %d" % to]]
		if offer["raise"] > 0:
			answers.append(["raise", RAISE_LABEL[offer["raise"]], "call", ""])
		_row(answers)
	else:
		var row := []
		if offer["cover"]:
			row.append(["cover", "Jogar coberta", "quiet", "toque para voltar" if _covering else "", _covering])
		if offer["raise"] > 0:
			row.append(["raise", RAISE_LABEL[offer["raise"]], "call", "vale %d" % offer["raise"]])
		_row(row)


# --- input --------------------------------------------------------------------

## The turn's clock runs on the sheet at your side (the hub's frame may then drop its own).
func _sheet_clock() -> String:
	if _turn_at < 0 or _turn_seats.is_empty() or _turn_left <= 0:
		return ""
	var left := _time_left_of_turn(Time.get_ticks_msec())
	var seconds := ceili(left / 1000.0)
	return ("! " if left < LOW_MS else "") + "%d:%02d" % [seconds / 60, seconds % 60]


func _process(_delta: float) -> void:
	if _shown.is_empty() or _turn_at < 0 or _turn_seats.is_empty():
		return
	var second := ceili(_time_left_of_turn(Time.get_ticks_msec()) / 1000.0)
	if second != _second:
		_second = second
		_tick_clock(second, _over)
		_over.queue_redraw()


func _hand_ids() -> Array:
	var hand: Array = _shown.get("hand", [])
	return range(hand.size()).map(func(i: int) -> String: return _hand_id(i, hand[i]))


func _press_at(at: Vector2) -> void:
	super(at)
	if not _pressed.is_empty() or not _can_act():
		return
	for i in range(_hits.size() - 1, -1, -1):
		if _hits[i]["rect"].has_point(at):
			_pressed = "card%d" % _hits[i]["index"]
			return


func _release_at(at: Vector2, canceled: bool) -> void:
	if not _pressed.begins_with("card"):
		super(at, canceled)
		return
	var index := _pressed.substr(4).to_int()
	_pressed = ""
	if canceled or not _can_act():
		return
	for hit in _hits:
		if hit["index"] == index and hit["rect"].has_point(at):
			var move := {"type": "play", "index": index}
			if _covering:
				move["covered"] = true
			_pending_index = index
			_send(move)


func _on_button(id: String) -> void:
	if not _can_act():
		return
	match id:
		"raise", "accept":
			_send({"type": id})
		"run": # running from the eleven is a decision, not the answer to a raise
			_send({"type": "decide", "play": false} if _legal[0]["decide"] else {"type": "run"})
		"go":
			_send({"type": "decide", "play": true})
		"cover":
			_covering = not _covering
			_refresh(not _reduced)


func _send(move: Dictionary) -> void:
	_emit_intent(move)
	_refresh(not _reduced)


# --- keyboard -----------------------------------------------------------------

func _key_cards() -> Array:
	if _shown.is_empty():
		return []
	var size := CardView.size_of(_metrics["hand_card"])
	return _hits.map(func(hit: Dictionary) -> Dictionary:
		return {"id": hit["index"], "rect": Rect2(_rests[hit["index"]] - size / 2.0, size)})


## Running costs least: a raise or the hand of eleven starts there.
func _key_question() -> String:
	var offer := _offer()
	return "run" if not offer.is_empty() and (offer["answer"] or offer["decide"]) else ""


func _key_give_up() -> void:
	if _covering:
		_on_button("cover")


# --- drawing ------------------------------------------------------------------

func _draw_under(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	_draw_score(canvas)
	_draw_value(canvas)
	_draw_deck(canvas)
	var seats := _seat_list()
	for player: Dictionary in _shown["players"]:
		var seat: int = player["seat"]
		var side := _side_of(seat, seats)
		if side == "bottom" and _match_seat != null:
			continue # your own cards say it
		_draw_seat(canvas, seat, player["cards"], _metrics["chips"][side], side)


func _draw_score(canvas: Node2D) -> void:
	var box: Rect2 = _metrics["score"]
	Wood.slip(canvas, box, 0.03)
	for row in 2:
		var side := _first_side() if row == 0 else 1 - _first_side()
		var y := box.position.y + box.size.y * (0.29 + 0.42 * row)
		_text(canvas, Vector2(box.position.x + 10, y), _side_name(side, 17.0, box.size.x - 46.0), 17.0, INK_WOOD, -1)
		_text(canvas, Vector2(box.end.x - 10, y), str(_shown["points"][side]), 30.0, INK_WOOD, 1)
		if _ended() and _end_told() and _winners().any(func(seat: int) -> bool: return _shown["teams"][side].has(seat)):
			canvas.draw_rect(Rect2(box.position.x + 10, y + 13.0, box.size.x - 20, 3.0), CHOICE)


## What the hand is worth, and who has taken each of its three tricks.
func _draw_value(canvas: Node2D) -> void:
	var box: Rect2 = _metrics["value"]
	var value: int = _shown["value"]
	Wood.slip(canvas, box, -0.03)
	var middle := box.get_center().x
	_text(canvas, Vector2(middle, box.position.y + 13), "Vale %d" % value, 17.0, BRICK if value > 1 else INK_WOOD)
	var tricks: Array = _shown["tricks"]
	for i in 3:
		var at := Vector2(middle + (i - 1) * 24.0, box.position.y + 32)
		if i >= tricks.size():
			canvas.draw_arc(at, 8.0, 0.0, TAU, 24, Color(SOFT_INK, 0.6), 1.5, true)
		elif tricks[i] < 0: # tied: an equals sign
			canvas.draw_rect(Rect2(at + Vector2(-7, -4.5), Vector2(14, 3)), INK_WOOD)
			canvas.draw_rect(Rect2(at + Vector2(-7, 1.5), Vector2(14, 3)), INK_WOOD)
		elif _match_seat == null:
			_text(canvas, at, _name_of(_shown["teams"][tricks[i]][0], 15.0, INF).left(1).to_upper(), 15.0, INK_WOOD)
		elif tricks[i] == _first_side(): # taken: a tick
			canvas.draw_polyline(PackedVector2Array(
					[at + Vector2(-7, 0), at + Vector2(-2, 6), at + Vector2(8, -7)]), CHOICE, 3.5, true)
		else: # lost: a cross
			canvas.draw_line(at + Vector2(-6, -6), at + Vector2(6, 6), BRICK, 3.5, true)
			canvas.draw_line(at + Vector2(-6, 6), at + Vector2(6, -6), BRICK, 3.5, true)


## The label under the deck that names the manilha.
func _manilha_rect() -> Rect2:
	var high := CardView.size_of(_metrics["deck_card"]).y
	return Rect2(_metrics["deck"] + Vector2(-44, high / 2.0 + 12.0), Vector2(104, 28))


## The deck beside the vira, and the word for which rank is the strongest in this hand.
func _draw_deck(canvas: Node2D) -> void:
	var deck: Vector2 = _metrics["deck"]
	var width: float = _metrics["deck_card"]
	for i in 3:
		_lay_back(canvas, deck + Vector2(-2.0 + i * 1.2, -i * 1.8), width, 0.0)
	var tag := _manilha_rect()
	Wood.slip(canvas, tag, -0.02)
	_text(canvas, tag.get_center(), "Manilha: %s" % _shown["manilha"], 17.0, INK_WOOD)


## Another seat: its backs fanned by the edge, and its name on a slip. A violet frame says it is to act.
func _draw_seat(canvas: Node2D, seat: int, cards: int, box: Rect2, side: String) -> void:
	var alpha := 1.0 if _connected(seat) else 0.55
	var wide := 62.0 if side == "top" else 30.0
	var fan := Vector2(box.get_center().x, box.position.y - 40.0 if side == "top" else box.end.y + 26.0)
	for i in cards:
		var turn := (i - (cards - 1) / 2.0) * 0.13
		_lay_back(canvas, fan + Vector2(turn * wide * 4.0, absf(turn) * 14.0), wide, turn, alpha)
	var said := _name_of(seat, 19.0, box.size.x - 14.0)
	var width := clampf(_text_width(said, 19.0) + 30.0, 64.0, box.size.x)
	var slip := Rect2(box.get_center() - Vector2(width / 2.0, box.size.y / 2.0), Vector2(width, box.size.y))
	Wood.slip(canvas, slip, -0.015 if side != "right" else 0.02)
	if _turn_of(seat):
		canvas.draw_rect(slip.grow(1.0), CHOICE, false, 3.0)
	var note := ""
	if _duplas() and _match_seat != null and _is_you(_match_seat) and side == "top":
		note = "parceiro"
	if not _connected(seat):
		note = "sem conexão"
	_text(canvas, box.get_center(), said, 19.0, Color(INK_WOOD, alpha))
	if not note.is_empty():
		_tag(canvas, Vector2(box.get_center().x, box.end.y + 12.0), note, PAPER, INK_WOOD, 14.0)


func _turn_of(seat: int) -> bool:
	if _ended():
		return false
	if _shown["phase"] == "play":
		return _shown["turn"] == seat
	return _turn_seats.has(seat)


func _draw_over(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	_draw_marks(canvas)
	_status_pill(canvas, Vector2.ZERO, _status()[0], false)
	_draw_buttons(canvas)


## Small words on the cards: a manilha, a covered one, who takes the trick.
func _draw_marks(canvas: Node2D) -> void:
	for id: String in _starred():
		_star_on(canvas, _nodes[id], 11.0)
	for entry: Dictionary in _shown["trick"]:
		var side := _side_of(entry["seat"], _seat_list())
		var at: Vector2 = _slots()[side]
		if entry["card"].is_empty():
			_tag(canvas, at, "coberta", PAPER, INK_WOOD)
		if entry["seat"] == _won:
			_tag(canvas, at, "Leva!", PAPER, INK_WOOD, 19.0) # across the middle: both indexes stay
	if _tied:
		_tag(canvas, _metrics["heart"], "Empatou", PAPER, INK_WOOD, 19.0)
	if _shown["phase"] == "eleven" and not _shown["partner"].is_empty():
		var middle: Vector2 = _metrics["heart"]
		var half := CardView.size_of(_trick_width()).y / 2.0
		_tag(canvas, middle - Vector2(0, half + 16.0), "Cartas do parceiro", PAPER, INK_WOOD)


## The cards that carry the manilha star now: those of its rank, at rest. The vira is the one before it.
func _starred() -> Array:
	return _at_rest().filter(func(id: String) -> bool:
		var card: String = _nodes[id].card
		return id != "vira" and _nodes[id].face_up == 1.0 and not card.is_empty() \
				and card.left(card.length() - 1) == _shown["manilha"])


## The sentence that says whose turn it is and what is asked; gold when it is this person's.
func _status() -> Array:
	var offer := _offer()
	var raise: Dictionary = _shown["raise"]
	var phase: String = _shown["phase"]
	if phase == "over":
		return [_end_line(), false]
	if _pending and phase != "play":
		return ["Enviando resposta", false]
	if phase == "raise" and not raise.is_empty():
		var call: String = CALLS[raise["to"]]
		if not offer.is_empty() and offer["answer"]:
			return ["%s pediu %s Vale %d?" % [_name_of(raise["by"], 19.0, 130.0), call, raise["to"]], true]
		if raise["by"] == _your_seat:
			return ["Você pediu %s Esperando a resposta" % call, false]
		return ["%s pediu %s Esperando" % [_name_of(raise["by"], 19.0, 120.0), call], false]
	if phase == "eleven":
		if not offer.is_empty() and offer["decide"]:
			return ["Mão de onze: jogar ou correr?", true]
		return ["Mão de onze: esperando %s" % _side_name(_eleven_side(), 19.0, 120.0), false]
	if not offer.is_empty() and not offer["play"].is_empty():
		if _covering:
			return ["Toque na carta para jogar coberta", true]
		if _shown["iron"]:
			return ["Mão de ferro: jogue sem ver", true]
		return ["Sua vez: jogue uma carta", true]
	var turn: int = _shown["turn"]
	if turn < 0 or _pending:
		return ["", false]
	if turn == _your_seat:
		return ["Sua vez", true]
	return ["Vez de " + _name_of(turn, 19.0, 180.0), false]


## The side that decides the hand of eleven: the one that has them.
func _eleven_side() -> int:
	return maxi(0, _shown["points"].find(MATCH_POINTS - 1))


## The light opens on your own seat when your pair won.
func _winner_spot(seat: int) -> Vector2:
	return super(_match_seat if _outcome() == "win" else seat)


## The match is over and its last moment is on the table.
func _ended() -> bool:
	return not _result.is_empty() and _shown.get("phase") == "over"


## The end in the words of pairs; alone, those of every table.
func _end_words(outcome: String) -> String:
	if _shown.is_empty() or not _duplas():
		return super(outcome)
	var winners := _winners()
	match outcome:
		"win":
			return "Sua dupla venceu!"
		"loss":
			return "A outra dupla venceu"
	if winners.is_empty():
		return "Empate"
	return "%s venceram" % " e ".join(winners.map(func(seat: int) -> String:
		return _end_name(seat, " e  venceram", winners.size())))


