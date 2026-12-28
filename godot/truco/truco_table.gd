extends "res://shared/wood/manilha_table.gd"
## The truco table. It decides no rule: it draws view, events and secret, and offers only the legal intents.

const Model := preload("res://truco/model.gd")

# The three compositions (`_shape`), in table units: the canvas is what the hub's plates leave (sheet B of HUB-84),
# so nothing of a person is drawn here. The manilha's paper and the pile hold to the edges of the canvas, not of the
# composition. `sheet` holds the blocks, with the sentence over them when this person is asked something.
const WIDE := {
	"size": Vector2(928, 590), "heart": Vector2(464, 228), "middle": Vector2(464, 250), "card": 104.0, "pairs_card": 88.0,
	"pairs": {"bottom": Vector2(464, 322), "right": Vector2(596, 228), "top": Vector2(464, 134), "left": Vector2(332, 228)},
	"hand": Vector2(464, 484), "hand_card": 116.0,
	"slots": {"bottom": Vector2(464, 304), "right": Vector2(564, 228), "top": Vector2(464, 152), "left": Vector2(364, 228)},
	"panel": Vector2(336, 84), "pile": 60.0, "call": Vector2(750, 228), "call_size": 56.0, "ask": Vector2(750, 228),
	"ask_size": 46.0, "spread": 124.0, "sheet": Rect2(656, 434, 264, 120),
}
const TALL := {
	"size": Vector2(390, 500), "heart": Vector2(195, 84), "middle": Vector2(195, 215), "card": 76.0, "pairs_card": 60.0,
	"pairs": {"bottom": Vector2(195, 124), "right": Vector2(261, 84), "top": Vector2(195, 44), "left": Vector2(129, 84)},
	"hand": Vector2(195, 345), "hand_card": 84.0,
	"slots": {"bottom": Vector2(224, 113), "right": Vector2(254, 84), "top": Vector2(166, 55), "left": Vector2(136, 84)},
	"panel": Vector2(378, 84), "pile": 40.0, "call": Vector2(195, 86), "call_size": 46.0, "ask": Vector2(195, 86),
	"ask_size": 42.0, "spread": 100.0, "sheet": Rect2(6, 170, 378, 96),
}
const SQUARE := {
	"size": Vector2(600, 450), "heart": Vector2(300, 72), "middle": Vector2(300, 170), "card": 62.0, "pairs_card": 48.0,
	"pairs": {"bottom": Vector2(300, 108), "right": Vector2(358, 72), "top": Vector2(300, 36), "left": Vector2(242, 72)},
	"hand": Vector2(300, 300), "hand_card": 80.0,
	"slots": {"bottom": Vector2(324, 88), "right": Vector2(348, 72), "top": Vector2(276, 50), "left": Vector2(252, 72)},
	"panel": Vector2(380, 76), "pile": 44.0, "call": Vector2(468, 72), "call_size": 38.0, "ask": Vector2(468, 72),
	"ask_size": 34.0, "spread": 94.0, "sheet": Rect2(110, 144, 380, 96),
}
const MATCH_POINTS := 12
const CALLS := {3: "TRUCO!", 6: "SEIS!", 9: "NOVE!", 12: "DOZE!"}
const RAISE_LABEL := {3: "TRUCO!", 6: "Pedir 6", 9: "Pedir 9", 12: "Pedir 12"}
# How long each moment of an update stays before the next; the server's turn waits 1.5 s after a trick and 5 s
# after a hand (games.md).
const PLAY_HOLD := 0.3
const SEE_HOLD := 0.3 # the last card is seen before the trick is judged
const TRICK_HOLD := 0.65
const SAY_HOLD := 0.8
const POINTS_HOLD := 1.0 # the cards are gathered and shuffled under it
const CALL_STAY := 1.3
const ANSWER_STAY := 1.0 # the raise's paper, for who answers: the step is not reported until it has left

var _view := {} # the latest the server said
var _covering := false
var _hits: Array[Dictionary] = [] # {rect, index}
var _rests := {} # hand index -> where that card sits
var _pending_index := -1
var _last_index := -1
var _won := -1 # the seat whose card takes the trick being shown
var _tied := false
var _second := -1 # of the turn's clock, as last drawn
var _animated := false # the last update came to be watched, not to restore a table
var _new_hand := false # the update deals one: the trick goes back into the pile, not to who took it
var _ready_at := 0.0 # seconds into the update at which the pile is shuffled
var _called_until := 0.0 # and at which the paper this person must answer has left
var _to_gather := 0 # cards of this table that will lie on it, or be held, when the hand is gathered


func _init() -> void:
	super()
	_metrics = WIDE # until the first layout picks one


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
	_untold = false
	_sounds.hush()
	# The first view of a match that began before this person's eyes is dealt too; with no motion it is just there.
	var first: bool = _shown.is_empty() and message["animate"] and _new_hand and not _reduced
	if not message["animate"] or (_shown.is_empty() and not first):
		_deck.still(_deck.left)
		_arrive(after, legal, false)
		_settle_after(0.0, _seq)
		return
	_legal = [] # nothing to tap while the table is still showing what happened
	var at := 0.0
	_ready_at = 0.0
	_called_until = 0.0
	if first:
		_shuffle_first(after, ["trick", "hand", "partner"])
		_ready_at = Deck.SHUFFLE
	_shown["turn"] = -1
	_refresh(false)
	_to_gather = _shown["trick"].size() + _shown["hand"].size() + _shown["partner"].size() + 1 \
			+ events.filter(func(event: Dictionary) -> bool:
				return event["type"] == "play" and not _is_you(event["seat"])).size() # yours only changes place
	for event in events:
		at = _stage(event, at, after, legal.get("answer", false))
	_later(at, _arrive.bind(after, legal, not _reduced))
	_settle_after(maxf(at + (0.0 if _reduced else MOVE), _called_until), _seq) # the hub's sign waits for this report


## The table as the update leaves it, with what this person may do now.
func _arrive(state: Dictionary, legal: Dictionary, motion: bool) -> void:
	# The last trick stays on the table, under the paper of the end.
	if state["phase"] == "over" and _animated and not _shown.is_empty():
		state["trick"] = _shown["trick"]
	_shown = state
	_gathered = false
	_untold = false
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
			if answers:
				_called_until = at + ANSWER_STAY + 0.05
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
			var last: bool = after["phase"] == "over"
			if _new_hand and not _reduced: # gathered and shuffled under the call, so the deal fits the server's hold
				_later(at, _show_gather)
				_ready_at = at + _gather_time(_to_gather) + Deck.SHUFFLE
			if last: # the deciding hand is said by the paper of the end
				return at
			_later(at, _show_points.bind(event["winner"], event["points"]))
			return at + POINTS_HOLD
		"deal":
			if _reduced:
				_later(at, _show_deal.bind(after, false, event["first"]))
				return at
			if _ready_at == 0.0: # a deal with no hand before it
				_later(at, _show_gather)
				_ready_at = at + _gather_time(_to_gather) + Deck.SHUFFLE
			var start := maxf(at, _ready_at)
			_later(start, _show_deal.bind(after, true, event["first"]))
			return start + Deck.deal_time(after["players"].size() * 3 + 1) + Wood.TURN_TIME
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
	_later(ANSWER_STAY if answers else CALL_STAY, _hide_call)
	_sounds.play("call")
	if not _reduced:
		_jolt()
	_refresh(false)


func _call_spot() -> Vector2:
	var offer := _offer()
	return _metrics["ask" if not offer.is_empty() and offer["answer"] else "call"]


func _call_size() -> float:
	return _metrics["call_size"]


## Calls stand over the spent hand once the cards are gathered, clear of the middle, where they are shuffled.
func _spoken_at() -> Vector2:
	return _metrics["hand"] if _shown["hand"].is_empty() else _metrics["call"]


func _say(title: String, sub: String, color: Color, changes: Dictionary, sound: String) -> void:
	_shown.merge(changes, true)
	_shown["raise"] = {}
	_show_call(title, sub, color, _metrics["call"], _metrics["call_size"], not _reduced)
	_later(SAY_HOLD, _hide_call)
	_sounds.play(sound)
	_refresh(false)


## Who took the hand; the score is on the hub's plates.
func _show_points(winner: int, points: int) -> void:
	_shown["raise"] = {}
	var title := "Empate!"
	var sub := "ninguém pontua"
	if winner >= 0:
		title = "%s +%d" % [_side_name(winner, _metrics["call_size"], 170.0), points]
		sub = ""
	_show_call(title, sub, GOLD_SOFT, _spoken_at(), _metrics["call_size"], not _reduced)
	_later(POINTS_HOLD - 0.05, _hide_call)
	_sounds.play("points" if winner >= 0 else "round")
	_refresh(false)


## Every card goes back into the pile: the trick, the vira, what you still hold, the partner's and the others'.
func _show_gather() -> void:
	if _reduced: # turned on since this was timed: nothing flies, and the deal shows the hand at once
		return
	var ids: Array = _shown["trick"].map(func(entry: Dictionary) -> String:
			return _trick_id(entry["seat"], entry["card"])) + _hand_ids() + _shown["partner"]
	_gather_hand(ids, _shown["players"].filter(func(player: Dictionary) -> bool:
		return player["cards"] > 0 and not (_match_seat != null and _is_you(player["seat"]))).map(
		func(player: Dictionary) -> Vector2: return _seat_spot(player["seat"])))
	for key: String in ["trick", "hand", "partner"]:
		_shown[key] = []
	_shown["phase"] = "play"
	_shown["turn"] = -1
	_shown["raise"] = {}
	_won = -1
	_tied = false
	_refresh(false)


func _show_deal(after: Dictionary, motion: bool, first: int) -> void:
	_hide_call()
	_won = -1
	_tied = false
	_clear_cards()
	for key: String in ["vira", "manilha", "hand", "players", "seated", "partner", "iron", "points"]:
		_shown[key] = after[key].duplicate(true) if after[key] is Array else after[key]
	_shown["trick"] = []
	_shown["raise"] = {}
	motion = motion and not _reduced
	_shown["value"] = 1
	_shown["phase"] = "play"
	for player: Dictionary in _shown["players"]:
		player["cards"] = 3
	_gathered = false
	var took := 0.0
	if not motion:
		_sounds.play("deal")
		_deck.still(_left_after_deal())
		_refresh(false)
	else:
		_untold = true
		_refresh(false) # the cards at their places, from which they are then dealt
		var mine: Array = _hand_ids()
		took = _deal_from_middle(Deck.turns(_seat_list(), first, 3).map(func(seat: int) -> Dictionary:
			if _match_seat != null and _is_you(seat) and not mine.is_empty():
				return {"id": mine.pop_front()}
			return {"to": _seat_spot(seat)}))
	if _shown["iron"] or after["phase"] == "eleven":
		_later(took, _show_eleven)


func _show_eleven() -> void:
	var whose := "" if _shown["iron"] else _side_name(_eleven_side(), 20.0, 220.0)
	_show_call("Mão de ferro" if _shown["iron"] else "Mão de onze", whose, GOLD_SOFT, _metrics["call"],
			_metrics["call_size"], not _reduced)
	_later(SAY_HOLD, _hide_call)


## What stays in the pile once everyone has three cards and the vira is up.
func _left_after_deal() -> int:
	return DECK - _shown["players"].size() * 3 - 1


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


## The trick lies high, under the plates; the pile is shuffled lower, where there is room to see it.
func _middle() -> Vector2:
	return _metrics["middle"]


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


## The card left from the last trick hops with the win, when its owner won.
func _end_piece() -> Node2D:
	for entry: Dictionary in _shown.get("trick", []):
		if _result.get("reason") == "normal" and _winners().has(entry["seat"]):
			return _nodes.get(_trick_id(entry["seat"], entry["card"]))
	return null


## Just off the canvas, towards the seat's plate, which the hub draws; your own hand is on the table.
func _seat_spot(seat: int) -> Vector2:
	if _shown.is_empty():
		return _heart()
	var side := _side_of(seat, _seat_list())
	if side == "bottom":
		return _metrics["hand"] if _match_seat != null else Vector2(_heart().x, _area().end.y + OFF)
	return plate_spot(side, PLACES[_shown["players"].size() - 1], _area(), _shape() == "tall")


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

	if not _gathered:
		goals["vira"] = {"card": _shown["vira"], "position": _vira_spot(), "width": 44.0}
	_lay_pile(_left_after_deal())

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
				"ring": _ring_of(can, playable.size(), hand.size()), "dim": can and _covering, "z": 4, "lift": 1.0 if i == _pending_index else 0.0}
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
				from[partner[i]] = plate_spot("top", PLACES[3], _area(), _shape() == "tall")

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

## The hub's plates draw the clock; the table only ticks when yours is running out.
func _process(_delta: float) -> void:
	if _shown.is_empty() or _turn_at < 0 or _turn_seats.is_empty():
		return
	var second := ceili(_time_left_of_turn(Time.get_ticks_msec()) / 1000.0)
	if second != _second:
		_second = second
		_tick_clock(second, _over)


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
	ManilhaPaper.panel(canvas, self, _panel_box(), _manilha(),
			_shown["hand"].filter(func(card: String) -> bool: return not card.is_empty()),
			_shown["trick"].map(func(entry: Dictionary) -> String: return entry["card"]).filter(
					func(card: String) -> bool: return not card.is_empty()))


func _draw_over(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	_draw_marks(canvas)
	if not _status()[0].is_empty() or not _notice.is_empty(): # no paper with nothing to say: the blocks stand alone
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
		_tag(canvas, middle - Vector2(0, half + 22.0), "Cartas do parceiro", PAPER, INK_WOOD)


## The cards that carry the manilha star now: those of its rank, at rest and told. The vira is the one before it.
func _starred() -> Array:
	return _at_rest().filter(func(id: String) -> bool:
		var card: String = _nodes[id].card
		return id != "vira" and _nodes[id].face_up == 1.0 and not card.is_empty() \
				and card.left(card.length() - 1) == _manilha())


## The sentence of what this person is asked, gold; "" when nothing is: whose turn it is, the hub's plates say.
func _status() -> Array:
	var offer := _offer()
	var raise: Dictionary = _shown["raise"]
	var phase: String = _shown["phase"]
	if phase == "over":
		return [_end_line(), false]
	if _pending and phase != "play":
		return ["Enviando resposta", false]
	if phase == "raise" and not raise.is_empty() and not offer.is_empty() and offer["answer"]:
		return ["%s pediu %s Vale %d?" % [_name_of(raise["by"], 19.0, 130.0), CALLS[raise["to"]], raise["to"]], true]
	if offer.is_empty():
		return ["", false]
	if phase == "eleven" and offer["decide"]:
		return ["Mão de onze: jogar ou correr?", true]
	if not offer["play"].is_empty():
		if _covering:
			return ["Toque na carta para jogar coberta", true]
		if _shown["iron"]:
			return ["Mão de ferro: jogue sem ver", true]
	return ["", false]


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


