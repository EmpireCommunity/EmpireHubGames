extends "res://shared/card_table.gd"
## The truco table. It decides no rule: it draws view, events and secret, and offers only the legal intents.

const Model := preload("res://truco/model.gd")

# Safe areas of the three compositions (card_table.gd, `_shape`). All in table units.
const WIDE := {
	"size": Vector2(800, 500), "heart": Vector2(400, 205), "card": 58.0, "hand": Vector2(400, 420), "hand_card": 92.0,
	"slots": {"bottom": Vector2(400, 258), "right": Vector2(474, 204), "top": Vector2(400, 150), "left": Vector2(326, 204)},
	"chips": {"top": Rect2(318, 10, 164, 70), "left": Rect2(14, 170, 140, 70), "right": Rect2(646, 170, 140, 70),
			"bottom": Rect2(318, 384, 164, 70)},
	"score": Rect2(12, 10, 210, 68), "value": Rect2(578, 10, 210, 68), "status": Vector2(400, 330),
	"deck": Vector2(214, 150), "call": Vector2(400, 196), "call_size": 86.0, "ask": Vector2(400, 44), "ask_size": 46.0, "spread": 102.0,
	"run": Rect2(16, 384, 180, 60), "accept": Rect2(604, 352, 180, 60), "raise": Rect2(604, 420, 180, 60),
	"solo": Rect2(604, 390, 180, 60), "cover": Rect2(16, 390, 180, 60), "play": Rect2(604, 384, 180, 60),
}
const TALL := {
	"size": Vector2(390, 640), "heart": Vector2(195, 268), "card": 60.0, "hand": Vector2(195, 502), "hand_card": 96.0,
	"slots": {"bottom": Vector2(195, 324), "right": Vector2(266, 264), "top": Vector2(195, 208), "left": Vector2(124, 264)},
	"chips": {"top": Rect2(122, 80, 146, 76), "left": Rect2(4, 232, 82, 88), "right": Rect2(304, 232, 82, 88),
			"bottom": Rect2(122, 464, 146, 76)},
	"score": Rect2(6, 6, 196, 68), "value": Rect2(210, 6, 174, 68), "status": Vector2(195, 402),
	"deck": Vector2(48, 148), "call": Vector2(195, 262), "call_size": 78.0, "ask": Vector2(195, 114), "ask_size": 44.0, "spread": 106.0,
	"run": Rect2(6, 582, 122, 54), "accept": Rect2(134, 582, 122, 54), "raise": Rect2(262, 582, 122, 54),
	"solo": Rect2(198, 582, 186, 54), "cover": Rect2(6, 582, 186, 54), "play": Rect2(198, 582, 186, 54),
}
const SQUARE := {
	"size": Vector2(500, 500), "heart": Vector2(250, 180), "card": 54.0, "hand": Vector2(250, 370), "hand_card": 84.0,
	"slots": {"bottom": Vector2(250, 232), "right": Vector2(320, 180), "top": Vector2(250, 128), "left": Vector2(180, 180)},
	"chips": {"top": Rect2(177, 6, 146, 70), "left": Rect2(6, 188, 100, 88), "right": Rect2(394, 188, 100, 88),
			"bottom": Rect2(177, 344, 146, 70)},
	"score": Rect2(6, 6, 162, 68), "value": Rect2(332, 6, 162, 68), "status": Vector2(250, 288),
	"deck": Vector2(56, 102), "call": Vector2(250, 180), "call_size": 72.0, "ask": Vector2(250, 40), "ask_size": 34.0, "spread": 94.0,
	"run": Rect2(6, 438, 160, 58), "accept": Rect2(170, 438, 160, 58), "raise": Rect2(334, 438, 160, 58),
	"solo": Rect2(254, 438, 240, 58), "cover": Rect2(6, 438, 240, 58), "play": Rect2(254, 438, 240, 58),
}
const MATCH_POINTS := 12
const CALLS := {3: "TRUCO!", 6: "SEIS!", 9: "NOVE!", 12: "DOZE!"}
const RAISE_LABEL := {3: "TRUCO!", 6: "Pedir SEIS", 9: "Pedir NOVE", 12: "Pedir DOZE"}
# How long each moment of an update stays before the next; the server's turn waits 1.5 s after a trick and 4 s
# after a hand (games.md).
const PLAY_HOLD := 0.3
const SEE_HOLD := 0.3 # the last card is seen before the trick is judged
const TRICK_HOLD := 0.65
const SAY_HOLD := 0.8
const POINTS_HOLD := 1.7
const LAST_HOLD := 0.7 # the deciding hand: the end effect follows within 2 s (DESIGN.md)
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
	var after := view.duplicate(true)
	after["hand"] = secret.get("hand", [])
	after["partner"] = secret.get("partner", [])
	after["seated"] = not secret.is_empty()
	var legal: Dictionary = secret.get("legal", {})

	_cancel_input() # a press began on the hand that was: its index means nothing now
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
	# The card that took the last trick stays on the table, for the end.
	if state["phase"] == "over" and _won >= 0 and not _shown.is_empty():
		var winner := _won
		state["trick"] = _shown["trick"].filter(func(entry: Dictionary) -> bool: return entry["seat"] == winner)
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
			var gone := at + SEE_HOLD + TRICK_HOLD
			if after["phase"] != "over" or event["winner"] < 0:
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
			return at + (LAST_HOLD if after["phase"] == "over" else POINTS_HOLD)
		"deal":
			_later(at, _show_deal.bind(after))
			return at + MOVE + DEAL_STEP * 2.0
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
		_effects.play("capture", _metrics["slots"][_side_of(seat, _seat_list())],
				{"colour": GOLD_SOFT, "radius": _metrics["card"] * 0.9})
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
	_show_call(title, sub, GOLD_SOFT if winner == _first_side() else MUTED, _metrics["call"], 46.0, not _reduced)
	_later((LAST_HOLD if last else POINTS_HOLD) - 0.05, _hide_call)
	if not last:
		if winner >= 0: # it rises to the score it has just changed
			var box: Rect2 = _metrics["score"]
			_effects.play("points", Vector2(box.end.x - 24.0, box.end.y + 30.0),
					{"colour": GOLD_SOFT if winner == _first_side() else MUTED})
		else:
			_sounds.play("round")
	_refresh(false)


func _show_deal(after: Dictionary) -> void:
	_hide_call()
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
	_sounds.play("deal")
	_refresh(not _reduced, from)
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


func _turn_spot() -> Vector2:
	return _above(_metrics["hand"], _metrics["hand_card"])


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
	var width: float = _metrics["card"]

	var deck: Vector2 = _metrics["deck"]
	goals["vira"] = {"card": _shown["vira"], "position": deck + Vector2(8, 0), "width": width * 0.86}

	var trick: Array = _shown["trick"]
	var seats := _seat_list()
	for i in trick.size():
		var entry: Dictionary = trick[i]
		var seat: int = entry["seat"]
		var side := _side_of(seat, seats)
		var id := _trick_id(seat, entry["card"])
		var turned: float = {"bottom": 0.0, "right": 0.06, "top": -0.03, "left": -0.06}[side]
		goals[id] = {"card": entry["card"], "position": _metrics["slots"][side], "width": width, "rotation": turned,
				"ring": GOLD_SOFT if seat == _won else Color.TRANSPARENT, "z": 3 if seat == _won else 1,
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
				"ring": TURN if can else Color.TRANSPARENT, "dim": can and _covering, "z": 4, "delay": i * DEAL_STEP}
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
		_button("run", _metrics["cover"], "Correr", "stop", "eles +1")
		_button("go", _metrics["play"], "Jogar", "go", "a mão vale 3")
	elif offer["answer"]:
		var to: int = _shown["raise"].get("to", value)
		_button("run", _metrics["run"], "Correr", "stop", "eles +%d" % value)
		var more: int = offer["raise"]
		if more > 0:
			_button("accept", _metrics["accept"], "Aceitar", "go", "vale %d" % to)
			_button("raise", _metrics["raise"], RAISE_LABEL[more], "call")
		else:
			_button("accept", _metrics["play"], "Aceitar", "go", "vale %d" % to)
	else:
		var to: int = offer["raise"]
		if to > 0:
			_button("raise", _metrics["solo"], RAISE_LABEL[to], "call", "vale %d" % to)
		if offer["cover"]:
			_button("cover", _metrics["cover"], "Jogar coberta", "quiet", "toque para voltar" if _covering else "",
					_covering)


# --- input --------------------------------------------------------------------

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
		if _under_call(_metrics["chips"][side]):
			continue # a plate half under the call reads through it
		_draw_chip(canvas, seat, player["cards"], _metrics["chips"][side], side)


func _draw_score(canvas: Node2D) -> void:
	var box: Rect2 = _metrics["score"]
	_panel(canvas, box, PANEL)
	for row in 2:
		var side := _first_side() if row == 0 else 1 - _first_side()
		var y := box.position.y + box.size.y * (0.27 + 0.46 * row)
		var color := TEXT if row == 0 else MUTED
		if _ended() and _winners().any(func(seat: int) -> bool: return _shown["teams"][side].has(seat)):
			_panel(canvas, Rect2(box.position.x + 4, y - 15.0, box.size.x - 8, 30), Color(GOLD, 0.22), GOLD, 2)
			color = TEXT
		_text(canvas, Vector2(box.position.x + 10, y), _side_name(side, 18.0, box.size.x - 64.0), 18.0, color, -1)
		_text(canvas, Vector2(box.end.x - 10, y), str(_shown["points"][side]), 28.0, GOLD_SOFT, 1)


## What the hand is worth, and who has taken each of its three tricks.
func _draw_value(canvas: Node2D) -> void:
	var box: Rect2 = _metrics["value"]
	var value: int = _shown["value"]
	_panel(canvas, box, PANEL, GOLD if value > 1 else Color.TRANSPARENT, 2 if value > 1 else 0)
	var middle := box.get_center().x
	_text(canvas, Vector2(middle, box.position.y + 20), "Vale %d" % value, 26.0 if value > 1 else 22.0,
			GOLD_SOFT if value > 1 else TEXT)
	var tricks: Array = _shown["tricks"]
	for i in 3:
		var at := Vector2(middle + (i - 1) * 34.0, box.position.y + 48)
		if i >= tricks.size():
			canvas.draw_arc(at, 10.0, 0.0, TAU, 24, Color(MUTED, 0.6), 2.0, true)
		elif tricks[i] < 0: # tied: an equals sign
			canvas.draw_circle(at, 11.0, Color("7f6cac"), true, -1.0, true)
			canvas.draw_rect(Rect2(at + Vector2(-6, -4.5), Vector2(12, 3)), TEXT)
			canvas.draw_rect(Rect2(at + Vector2(-6, 1.5), Vector2(12, 3)), TEXT)
		elif _match_seat == null:
			canvas.draw_circle(at, 11.0, GOLD, true, -1.0, true)
			_text(canvas, at, _name_of(_shown["teams"][tricks[i]][0], 14.0, INF).left(1).to_upper(), 14.0, INK)
		elif tricks[i] == _first_side(): # taken: a tick
			canvas.draw_circle(at, 11.0, GOLD, true, -1.0, true)
			canvas.draw_polyline(PackedVector2Array(
					[at + Vector2(-6, 0), at + Vector2(-2, 5), at + Vector2(6, -5)]), INK, 3.0, true)
		else: # lost: a cross
			canvas.draw_circle(at, 11.0, DANGER, true, -1.0, true)
			canvas.draw_line(at + Vector2(-5, -5), at + Vector2(5, 5), TEXT, 3.0, true)
			canvas.draw_line(at + Vector2(-5, 5), at + Vector2(5, -5), TEXT, 3.0, true)


## The label under the deck that names the manilha.
func _manilha_rect() -> Rect2:
	var high := CardView.size_of(_metrics["card"] * 0.86).y
	return Rect2(_metrics["deck"] + Vector2(-44, high / 2.0 + 1.0), Vector2(88, 42))


## The deck beside the vira, and the word for which rank is the strongest in this hand.
func _draw_deck(canvas: Node2D) -> void:
	var deck: Vector2 = _metrics["deck"]
	var width: float = _metrics["card"] * 0.86
	var size := CardView.size_of(width)
	for i in 3:
		var at := deck + Vector2(-20 + i * 2.0, -i * 2.0)
		var baked: Dictionary = _art.face("", width)
		canvas.draw_texture_rect(baked["texture"], Rect2(at - size / 2.0, size), false)
	var below := deck + Vector2(0, size.y / 2.0 + 12.0)
	var tag := _manilha_rect()
	_panel(canvas, tag, PANEL)
	_text(canvas, below, "Manilha", 16.0, MUTED)
	# The same star marks the manilhas on the cards.
	_text(canvas, below + Vector2(-9, 18), _shown["manilha"], 20.0, GOLD_SOFT)
	_star(canvas, below + Vector2(13, 18), 9.0)


func _draw_chip(canvas: Node2D, seat: int, cards: int, box: Rect2, side: String) -> void:
	var turn := _turn_of(seat)
	var alpha := 1.0 if _connected(seat) else 0.5
	var won := _ended() and _winners().has(seat)
	_panel(canvas, box, Color(INK, 0.86 * alpha), GOLD if won else TURN if turn else Color.TRANSPARENT,
			3 if turn or won else 0)
	var middle := box.get_center().x
	var partner := _duplas() and _your_seat != null and _is_you(_your_seat) and side == "top"
	var width := box.size.x - 8.0
	var lines := _name_lines(seat, 17.0, width) if side in ["left", "right"] \
			else PackedStringArray([_name_of(seat, 17.0, width)])
	for i in lines.size():
		_text(canvas, Vector2(middle, box.position.y + 14.0 + NAME_STEP * i), lines[i], 17.0, Color(TEXT, alpha))
	# The cards they still hold, as backs.
	var back := 16.0 # small enough to leave the note clear of the foot
	var size := CardView.size_of(back)
	var y := box.position.y + 26.0 + NAME_STEP * (lines.size() - 1)
	var baked: Dictionary = _art.face("", back)
	for i in cards:
		var at := Vector2(middle + (i - (cards - 1) / 2.0) * (back + 3.0) - back / 2.0, y)
		canvas.draw_texture_rect(baked["texture"], Rect2(at, size), false, Color(1, 1, 1, alpha))
	var note := "parceiro" if partner else ""
	if not _connected(seat):
		note = "sem conexão"
	if won:
		note = "venceu"
	if not note.is_empty():
		_text(canvas, Vector2(middle, box.end.y - 13.0), note, 14.0, Color(GOLD_SOFT, alpha))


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
	_draw_status(canvas)
	_draw_buttons(canvas)


## Small words on the cards: a manilha, a covered one, who takes the trick.
func _draw_marks(canvas: Node2D) -> void:
	for id: String in _starred():
		_star_on(canvas, _nodes[id], 11.0)
	for entry: Dictionary in _shown["trick"]:
		var side := _side_of(entry["seat"], _seat_list())
		var at: Vector2 = _metrics["slots"][side]
		var half := CardView.size_of(_metrics["card"]).y / 2.0
		if entry["card"].is_empty():
			_tag(canvas, at, "coberta", PANEL, TEXT)
		if entry["seat"] == _won:
			_tag(canvas, at + Vector2(0, half - 4.0), "Leva!", GOLD, INK)
	if _tied:
		_tag(canvas, _metrics["heart"], "Empatou", TEXT, INK)
	if _shown["phase"] == "eleven" and not _shown["partner"].is_empty():
		var middle: Vector2 = _metrics["heart"]
		var half := CardView.size_of(_metrics["card"]).y / 2.0
		_tag(canvas, middle - Vector2(0, half + 16.0), "Cartas do parceiro", PANEL, TEXT)


## The cards that carry the manilha star now: those of its rank, at rest. The vira is the one before it.
func _starred() -> Array:
	return _at_rest().filter(func(id: String) -> bool:
		var card: String = _nodes[id].card
		return id != "vira" and not card.is_empty() and card.left(card.length() - 1) == _shown["manilha"])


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


func _draw_status(canvas: Node2D) -> void:
	var said := _status()
	_status_pill(canvas, _metrics["status"], said[0], said[1], _ended() and _outcome() == "win")
