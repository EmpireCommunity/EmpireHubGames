extends "res://shared/wood/card_table.gd"
## The capote table, 2 to 6 seats. It decides no rule: it draws view, events and secret, and offers only the
## legal intents.

const Model := preload("res://capote/model.gd")
const Readout := preload("res://capote/readout.gd")
const CHANGED := preload("res://shared/board_table.gd").LAST

# Safe areas of the three compositions (card_table.gd, `_shape`). All in table units. `chips` are the other seats'
# plates by place around the table. `trick` says, for up to so many seats, how wide a card of the trick is and how
# far from the heart it lies: above and below, to a side, and apart from the other one of its side (`trick`).
const WIDE := {
	"size": Vector2(800, 500), "heart": Vector2(400, 214), "trick": {6: [76, 58, 92, 54]}, "hand": Vector2(450, 428),
	"hand_card": 94.0, "spread": 100.0, "k": 1.2, "strip": Rect2(8, 420, 290, 74),
	"chips": {"top": Rect2(296, 2, 208, 100), "right": Rect2(584, 160, 208, 104), "left": Rect2(8, 160, 208, 104),
			"right_high": Rect2(584, 102, 208, 104), "right_low": Rect2(584, 214, 208, 104),
			"left_high": Rect2(8, 102, 208, 104), "left_low": Rect2(8, 214, 208, 104)},
	"mine": Rect2(8, 320, 208, 96), "vira": Rect2(10, 8, 150, 84), "info": Rect2(640, 8, 150, 84),
	"status": Vector2(400, 342), "sheet": Rect2(602, 340, 192, 154),
	"bids": [Rect2(610, 386, 84, 48), Rect2(702, 386, 84, 48), Rect2(610, 440, 84, 48), Rect2(702, 440, 84, 48)],
}
const TALL := {
	"size": Vector2(390, 640), "heart": Vector2(195, 226), "trick": {2: [74, 66, 0, 0], 4: [56, 80, 43, 0], 6: [48, 89, 54, 40]},
	"hand": Vector2(195, 455),
	"hand_card": 82.0, "spread": 104.0, "strip": Rect2(6, 514, 378, 34),
	"chips": {"top": Rect2(139, 6, 112, 96), "right": Rect2(276, 200, 112, 96), "left": Rect2(2, 200, 112, 96),
			"right_high": Rect2(276, 150, 112, 96), "right_low": Rect2(276, 250, 112, 96),
			"left_high": Rect2(2, 150, 112, 96), "left_low": Rect2(2, 250, 112, 96)},
	"mine": Rect2(6, 354, 378, 32), "vira": Rect2(6, 6, 104, 84), "info": Rect2(280, 6, 104, 84),
	"status": Vector2(195, 344), "sheet": Rect2(6, 552, 378, 86),
	"bids": [Rect2(14, 586, 86, 46), Rect2(106, 586, 86, 46), Rect2(198, 586, 86, 46), Rect2(290, 586, 86, 46)],
}
const SQUARE := {
	"size": Vector2(500, 540), "heart": Vector2(250, 171), "trick": {6: [62, 45, 70, 45]}, "hand": Vector2(250, 346),
	"hand_card": 72.0, "spread": 86.0,
	"chips": {"top": Rect2(190, 6, 120, 76), "right": Rect2(374, 138, 120, 76), "left": Rect2(6, 138, 120, 76),
			"right_high": Rect2(374, 96, 120, 76), "right_low": Rect2(374, 180, 120, 76),
			"left_high": Rect2(6, 96, 120, 76), "left_low": Rect2(6, 180, 120, 76)},
	"mine": Rect2(60, 260, 380, 32), "vira": Rect2(6, 6, 120, 76), "info": Rect2(374, 6, 120, 76),
	"strip": Rect2(6, 404, 488, 34), "status": Vector2(250, 270), "sheet": Rect2(6, 442, 488, 92),
	"bids": [Rect2(16, 478, 110, 50), Rect2(136, 478, 110, 50), Rect2(256, 478, 110, 50), Rect2(376, 478, 110, 50)],
}
# Where the others sit, by how many they are: the next to play first, on the right.
const PLACES := {
	1: ["top"], 2: ["right", "left"], 3: ["right", "top", "left"],
	4: ["right_low", "right_high", "left_high", "left_low"],
	5: ["right_low", "right_high", "top", "left_high", "left_low"],
}
# How long each moment of an update stays before the next (games.md: 1.5 s after a trick, 4 s after a hand).
const PLAY_HOLD := 0.3
const SEE_HOLD := 0.3
const TRICK_HOLD := 0.65
const BIDS_HOLD := 0.8
const HAND_HOLD := 0.9 # the server holds 4 s after a hand, the gathering and the deal included; the errors stay on the plates
const LAST_HOLD := 0.6 # the last hand, before the end effect
const OUT_HOLD := 1.2
const SEEN_HOLD := 0.5 # the least the errors of a hand are on screen before who went out is said
const FRESH := 1.4 # how long what has just changed stays marked

var _metrics: Dictionary = WIDE
var _view := {} # the latest the server said
var _shown := {} # what is on the table: the view, mid way through its moments
var _hits: Array[Dictionary] = [] # {rect, card}
var _rests := {} # card -> where it sits in the hand
var _pending_card := ""
var _pending_seq := -1
var _last_card := ""
var _won := -1 # the seat whose card takes the trick being shown
var _tied := false
var _gains := {} # seat -> errors the hand just ended added
var _pending_bid := -1
var _hand_hold := HAND_HOLD
var _out_hold := OUT_HOLD
var _decider := -1 # the seat whose card took the last trick of the match
var _animated := false # the last update came to be watched, not to restore a table
var _new_hand := false # the update deals one: the trick goes back into the deck, not to who took it
var _dealing := 0.0 # seconds the deck takes to have it back
var _fresh := {} # "seat what" -> until when, in ms, its bid or its lives stay marked


# --- messages -----------------------------------------------------------------

func apply_update(message: Dictionary) -> void:
	var view := Model.view(message["view"])
	var secret := {}
	if message["secret"] != null:
		secret = Model.secret(message["secret"])
	if view.is_empty() or (message["secret"] != null and secret.is_empty()):
		failed.emit("malformed capote update")
		return
	var after := view.duplicate(true)
	after["cards"] = secret.get("hand", [])
	after["bid"] = secret.get("bid", -1)
	var legal: Dictionary = secret.get("legal", {})

	# Bids come in at the same moment: another's update must not eat this person's tap, nor offer a second one.
	var same := _bidding_goes_on(after)
	if not same or legal.get("bids", []).is_empty():
		_cancel_input()
		_pending = false
		_last_card = _pending_card
		_pending_card = ""
	_gains = {}
	_seq = message["seq"]
	_forget_result(_seq)
	_animated = message["animate"]
	_settle_round += 1
	_won = -1
	_tied = false
	_view = view
	_hide_call()
	_sounds.hush()
	if not message["animate"] or _shown.is_empty():
		_fresh.clear()
		_arrive(after, legal, false)
		_settle_after(0.0, _seq)
		return
	if same:
		_bid_goes_on(after, legal, Model.events(message["events"]))
		return
	_legal = [] # nothing to tap while the table is still showing what happened
	_shown["turn"] = -1
	_refresh(false)
	var at := 0.0
	var events := Model.events(message["events"])
	_new_hand = events.any(func(event: Dictionary) -> bool: return event["type"] == "deal")
	var fallen := _all_fall(events)
	_share_hold(1 if fallen else events.filter(func(event: Dictionary) -> bool: return event["type"] == "out").size(),
			after["phase"] == "over")
	for event in events:
		if fallen and event["type"] == "out":
			continue
		at = _stage(event, at, after)
	if fallen:
		_later(at, _show_all_out)
		at += _out_hold
	_later(at, _arrive.bind(after, legal, not _reduced))
	_settle_after(at + (0.0 if _reduced else MOVE), _seq)


## One more bid, or someone leaving while the bids are open: nothing on the table is replayed.
func _bid_goes_on(after: Dictionary, legal: Dictionary, events: Array[Dictionary]) -> void:
	var said: Array = _shown["players"].filter(func(player: Dictionary) -> bool: return player["bidIn"]) \
			.map(func(player: Dictionary) -> int: return player["seat"])
	_arrive(after, legal, not _reduced)
	var heard := false
	for player: Dictionary in _shown["players"]:
		if player["bidIn"] and not said.has(player["seat"]):
			_mark(player["seat"], "bet")
			heard = heard or not _is_you(player["seat"])
	if heard:
		_sounds.play("button")
	var gone: Array = events.filter(func(event: Dictionary) -> bool: return event["type"] == "out")
	for event: Dictionary in gone:
		_show_out(event["seat"], OUT_HOLD)
	_settle_after(OUT_HOLD if not gone.is_empty() else 0.0 if _reduced else MOVE, _seq)


## Whether every seat still standing capotes in this update: one call says it, and who then wins.
func _all_fall(events: Array[Dictionary]) -> bool:
	var standing: Array = _shown["players"].filter(func(player: Dictionary) -> bool: return not player["out"])
	var outs: Array = events.filter(func(event: Dictionary) -> bool: return event["type"] == "out")
	return standing.size() > 1 and outs.size() == standing.size()


## What says who went out takes its time from the hand's hold: the server gives 4 s after a hand, and what goes
## past them is bid time. The last hand has no bid after it.
func _share_hold(calls: int, last: bool) -> void:
	_out_hold = OUT_HOLD if calls == 0 or last else minf(OUT_HOLD, (HAND_HOLD - SEEN_HOLD) / calls)
	_hand_hold = HAND_HOLD if last else HAND_HOLD - _out_hold * calls


## Whether the update is one more bid of the round already on the table.
func _bidding_goes_on(after: Dictionary) -> bool:
	return not _shown.is_empty() and _shown["phase"] == "bid" and after["phase"] == "bid" \
			and _shown["hand"] == after["hand"]


func apply_rejected(message: Dictionary) -> void:
	# The server takes a bid sent before another's arrived, so the refusal names the seq it was sent with.
	if not _pending or message["seq"] != _pending_seq:
		return
	_pending = false
	var card := _pending_card
	_pending_card = ""
	_sounds.play("refused")
	_refresh(not _reduced)
	if not _reduced and _nodes.has(card) and _rests.has(card):
		_shake(_nodes[card], _rests[card], MOVE)
	_keyboard.sync()


func apply_result(message: Dictionary) -> void:
	super(message)
	_on_table_changed() # the line now says who won


## The table as the update leaves it, with what this person may do now.
func _arrive(state: Dictionary, legal: Dictionary, motion: bool) -> void:
	# The last trick stays on the table, under the paper of the end.
	if state["phase"] == "over" and _animated and not _shown.is_empty():
		state["trick"] = _shown["trick"]
		_decider = _won
	_shown = state
	_won = -1
	_tied = false
	_legal = [legal] if not legal.is_empty() and not (legal["bids"].is_empty() and legal["play"].is_empty()) else []
	_refresh(motion)


## Puts one event on the table `at` seconds from now; returns when the next one may start. With reduced motion the
## same moments come as still pictures: nothing flies, and nothing that happened goes unseen.
func _stage(event: Dictionary, at: float, after: Dictionary) -> float:
	match event["type"]:
		"bids":
			_later(at, _show_bids.bind(after))
			return at + BIDS_HOLD
		"play":
			_later(at, _show_play.bind(event["seat"], event["card"]))
			return at + PLAY_HOLD
		"trick":
			_later(at + SEE_HOLD, _show_trick.bind(event["winner"]))
			var gone := at + SEE_HOLD + TRICK_HOLD
			if _new_hand: # it stays through the hand's call, and the deal gathers it
				return gone
			if after["phase"] == "over":
				return at + SEE_HOLD
			_later(gone, _sweep_trick.bind(event["winner"]))
			return gone + (0.0 if _reduced else MOVE)
		"hand_end":
			var last: bool = after["phase"] == "over"
			_later(at, _show_hand_end.bind(event["errors"], last))
			return at + (LAST_HOLD if last else _hand_hold)
		"out":
			_later(at, _show_out.bind(event["seat"], _out_hold))
			return at + _out_hold
		"deal":
			_later(at, _show_deal.bind(after, not _reduced))
			return at if _reduced else at + Wood.GATHER + Wood.GATHER_GAP * 5.0 + Wood.DEAL_TIME + Wood.DEAL_GAP * 2.0 \
					+ Wood.TURN_TIME
	return at


func _show_bids(after: Dictionary) -> void:
	_shown["players"] = after["players"].duplicate(true)
	_shown["phase"] = after["phase"]
	for player: Dictionary in _shown["players"]:
		player["taken"] = 0
		if not player["out"]:
			_mark(player["seat"], "bet")
	_sounds.play("call")
	_refresh(false)


func _player(seat: int) -> Dictionary:
	for player: Dictionary in _shown["players"]:
		if player["seat"] == seat:
			return player
	return {}


func _show_play(seat: int, card: String) -> void:
	_hide_call()
	var trick: Array = _shown["trick"].duplicate()
	trick.append({"seat": seat, "card": card})
	_shown["trick"] = trick
	_shown["phase"] = "play"
	var player := _player(seat)
	if not player.is_empty():
		player["cards"] = maxi(0, player["cards"] - 1)
	var from := {}
	if _is_you(seat):
		var cards: Array = _shown["cards"].duplicate()
		if _rests.has(card):
			from[card] = _rests[card]
		cards.erase(card)
		_shown["cards"] = cards
	_sounds.play("card", 0.0 if _reduced else MOVE) # heard where it lands
	_refresh(not _reduced, from)


func _show_trick(winner: int) -> void:
	_won = winner
	_tied = winner < 0
	var player := _player(winner)
	if not player.is_empty():
		player["taken"] += 1
		_mark(winner, "bet")
		_sounds.play("capture")
	else:
		_sounds.play("knock")
	_refresh(not _reduced)


func _sweep_trick(winner: int) -> void:
	var ids: Array = _shown["trick"].map(func(entry: Dictionary) -> String: return entry["card"])
	var to: Vector2 = _metrics["heart"]
	if winner >= 0:
		to = _seat_spot(winner)
	_shown["trick"] = []
	_won = -1
	_tied = false
	_sweep(ids, to, not _reduced)
	_refresh(not _reduced)


## The errors of the hand, on the plates and in a word about this person's. The last hand leaves the word and the
## sound to the end effect.
func _show_hand_end(errors: Dictionary, last: bool) -> void:
	var sub := _count_errors(errors)
	if not last:
		_show_call("Fim da mão", sub, GOLD_SOFT, _call_spot(), 34.0, not _reduced)
		_later(_hand_hold - 0.05, _hide_call)
		_sounds.play("round")
	_refresh(false)


## Puts the errors of the hand on the players and returns what to say of this person's.
func _count_errors(errors: Dictionary) -> String:
	var sub := ""
	for player: Dictionary in _shown["players"]:
		var seat: int = player["seat"]
		if not errors.has(seat):
			continue
		var more := maxi(0, errors[seat] - player["errors"])
		_gains[seat] = more
		_fresh.erase("%d bet" % seat) # at the end of a hand it is the lives that change
		if more > 0:
			_mark(seat, "lives")
		if _is_you(seat):
			sub = "Você acertou!" if more == 0 else "Você perdeu %d" % more
		player["errors"] = errors[seat]
	return sub


## Calls stand over the status line, clear of the plates that show what the hand cost. In the tall composition with
## five or six seats the plates reach down to it, so what ends a hand is said over the spent hand.
func _call_spot() -> Vector2:
	# The last trick stays for the end: with it on the table, the spent hand is the free place.
	var held: bool = not _shown["trick"].is_empty() and _shown["cards"].is_empty()
	if _shown["phase"] != "bid" and (held or _metrics == TALL and _shown["players"].size() >= 5):
		return _metrics["hand"]
	return _metrics["status"] - Vector2(0, 42)


## Out by the errors, or gone from the match with errors to spare.
func _capoted(player: Dictionary) -> bool:
	return player["errors"] >= _view["limit"]


## A change is information: what has just changed stands in the orange of a last move for a while, with motion or
## without. The border reads in grey too.
func _mark(seat: int, what: String) -> void:
	_fresh["%d %s" % [seat, what]] = Time.get_ticks_msec() + int(FRESH * 1000.0)
	get_tree().create_timer(FRESH + 0.05).timeout.connect(_on_table_changed)


func _draw_fresh(canvas: CanvasItem, seat: int, what: String, box: Rect2) -> void:
	if Time.get_ticks_msec() >= _fresh.get("%d %s" % [seat, what], 0):
		return
	var patch := StyleBoxFlat.new()
	patch.bg_color = Color(CHANGED, 0.16)
	patch.border_color = CHANGED
	patch.set_border_width_all(3)
	patch.set_corner_radius_all(8)
	patch.anti_aliasing = true
	canvas.draw_style_box(patch, box)


func _show_out(seat: int, hold: float) -> void:
	var player := _player(seat)
	if player.is_empty():
		return
	player["out"] = true
	var who := "Você" if _is_you(seat) else _name_of(seat, 34.0, 200.0)
	_fell("%s %s" % [who, "capotou!" if _capoted(player) else "saiu"], "",
			MUTED if not _capoted(player) else DANGER.lightened(0.45) if _is_you(seat) else GOLD_SOFT, hold)


func _show_all_out() -> void:
	for player: Dictionary in _shown["players"]:
		player["out"] = true
	_fell("Todos capotaram", "vence quem errou menos", GOLD_SOFT, _out_hold)


func _fell(title: String, sub: String, color: Color, hold: float) -> void:
	_show_call(title, sub, color, _call_spot(), 34.0, not _reduced)
	_later(hold - 0.05, _hide_call)
	_sounds.play("call")
	_refresh(false)


func _show_deal(after: Dictionary, motion: bool) -> void:
	_hide_call()
	var gathered := _gather(_shown["trick"].map(func(entry: Dictionary) -> String: return entry["card"]),
			_vira_spot(), 36.0, motion)
	_won = -1
	_tied = false
	_clear_cards()
	for key: String in ["hand", "vira", "manilha", "cards", "bid", "phase", "opener"]:
		_shown[key] = after[key].duplicate() if after[key] is Array else after[key]
	_shown["players"] = after["players"].duplicate(true)
	_shown["trick"] = []
	for player: Dictionary in _shown["players"]:
		player["cards"] = 0 if player["out"] else Model.HAND
	var from := {}
	for card: String in _shown["cards"]:
		from[card] = _vira_spot()
	for i in (1 if not motion else maxi(_shown["cards"].size(), 1)):
		_sounds.play("deal", gathered + i * Wood.DEAL_GAP) # one for each card that slides in
	_dealing = gathered
	_refresh(motion, from)
	_dealing = 0.0
	if motion:
		_turn_over("vira", gathered + Wood.DEAL_TIME)
		for i in _shown["cards"].size():
			_turn_over(_shown["cards"][i], gathered + Wood.DEAL_TIME + i * Wood.DEAL_GAP) # each as it lands


# --- layout -------------------------------------------------------------------

func _design_size() -> Vector2:
	_metrics = {"wide": WIDE, "square": SQUARE, "tall": TALL}[_shape()]
	return _metrics["size"]


func _heart() -> Vector2:
	return _metrics["heart"]


func _sheet_box() -> Rect2:
	return _metrics["sheet"]


## Over the lower part of the last trick; with no card on the table, where the spent hand was, clear of the plates.
func _end_at() -> Vector2:
	if _shown.is_empty() or _shown["trick"].is_empty(): # a result may also come before any update
		return Vector2(_design_size().x / 2.0, _metrics["hand"].y)
	return _metrics["heart"] + Vector2(0, CardView.size_of(_trick_card()).y * 1.35) # under the side plates


func _end_neighbours() -> Array:
	return _shown.get("trick", []).map(func(entry: Dictionary) -> Node2D: return _nodes.get(entry["card"])) \
			.filter(func(node: Variant) -> bool: return node != null)


func _on_table_changed() -> void:
	_under.queue_redraw()
	_over.queue_redraw()


func _accepts_input() -> bool:
	return not _shown.is_empty()


## "bottom" for this person, or for the first seat when watching; else the seat's place around the table.
func _place_of(seat: int) -> String:
	var order := _order_of(_shown["players"].map(func(player: Dictionary) -> int: return player["seat"]))
	var at := order.find(seat)
	return "bottom" if at <= 0 else PLACES[order.size() - 1][at - 1]


## The trick of a composition with `seats` around the table: {card, slots: {place: centre}}.
static func trick(layout: Dictionary, seats: int) -> Dictionary:
	var sizes: Array = layout["trick"].keys()
	sizes.sort()
	var group: int = sizes.filter(func(size: int) -> bool: return size >= seats)[0]
	var numbers: Array = layout["trick"][group]
	var heart: Vector2 = layout["heart"]
	var slots := {"top": heart + Vector2(0, -numbers[1]), "bottom": heart + Vector2(0, numbers[1])}
	for side: Array in [["left", -1.0], ["right", 1.0]]:
		var at: Vector2 = heart + Vector2(side[1] * numbers[2], 0)
		slots[side[0]] = at
		slots[side[0] + "_high"] = at - Vector2(0, numbers[3])
		slots[side[0] + "_low"] = at + Vector2(0, numbers[3])
	return {"card": float(numbers[0]), "slots": slots}


func _trick_card() -> float:
	return trick(_metrics, _shown["players"].size())["card"]


func _slot(seat: int) -> Vector2:
	return trick(_metrics, _shown["players"].size())["slots"][_place_of(seat)]


## The card that took the last trick decided the match, whoever held it: it is the one slapped down.
func _end_piece() -> Node2D:
	for entry: Dictionary in _shown.get("trick", []):
		if _result.get("reason") == "normal" and entry["seat"] == _decider:
			return _nodes.get(entry["card"])
	return null


func _seat_spot(seat: int) -> Vector2:
	if _shown.is_empty():
		return _heart()
	var place := _place_of(seat)
	if place != "bottom":
		return _metrics["chips"][place].get_center()
	return _metrics["hand"] if _match_seat != null else _metrics["mine"].get_center()


func _vira_spot() -> Vector2:
	var box: Rect2 = _metrics["vira"]
	return Vector2(box.position.x + 26.0, box.get_center().y)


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
	var width := _trick_card()
	goals["vira"] = {"card": _shown["vira"], "position": _vira_spot(), "width": 36.0}

	for entry: Dictionary in _shown["trick"]:
		var card: String = entry["card"]
		var seat: int = entry["seat"]
		goals[card] = {"card": card, "position": _slot(seat), "width": width,
				"ring": CHOICE if seat == _won else Color.TRANSPARENT, "z": 3 if seat == _won else 1,
				"lift": 1.0 if seat == _won else 0.0}
		if not from.has(card) and not _nodes.has(card):
			from[card] = _seat_spot(seat)

	var cards: Array = _shown["cards"].duplicate() # weak to strong, left to right
	cards.sort_custom(func(a: String, b: String) -> bool:
		return Readout.strength(a, _shown["manilha"]) < Readout.strength(b, _shown["manilha"]))
	var big: float = _metrics["hand_card"]
	var playable: Array = offer.get("play", [])
	for i in cards.size():
		var card: String = cards[i]
		var at: Vector2 = _metrics["hand"] + Vector2((i - (cards.size() - 1) / 2.0) * _metrics["spread"], 0)
		var can := playable.has(card)
		if can: # higher on a phone; elsewhere your own line is right above the hand
			at.y -= 14.0 if _metrics == TALL else 8.0
		if card == _pending_card:
			at.y -= 16.0
		_rests[card] = at
		goals[card] = {"card": card, "position": at, "width": big, "ring": _ring_of(can, playable.size(), cards.size()),
				"z": 4, "delay": _dealing + i * Wood.DEAL_GAP, "time": Wood.DEAL_TIME,
				"rotation": (i - (cards.size() - 1) / 2.0) * 0.06, "lift": 1.0 if card == _pending_card else 0.0}
		if can:
			var size := CardView.size_of(big)
			_hits.append({"rect": Rect2(at - size / 2.0, size).grow_individual(4, 8, 4, 12), "card": card})

	# The places stay put; a bid the server does not offer leaves its own empty.
	for tricks: int in offer.get("bids", []):
		_button("bid%d" % tricks, _metrics["bids"][tricks], str(tricks), "go", "vaza" if tricks == 1 else "vazas")
	_place(goals, animate and not _reduced, from)
	_drop_unused_art()
	_under.queue_redraw()
	_over.queue_redraw()


# --- input --------------------------------------------------------------------

func _hand_ids() -> Array:
	return _shown.get("cards", [])


func _press_at(at: Vector2) -> void:
	super(at)
	if not _pressed.is_empty() or not _can_act():
		return
	for i in range(_hits.size() - 1, -1, -1):
		if _hits[i]["rect"].has_point(at):
			_pressed = "card " + _hits[i]["card"]
			return


func _release_at(at: Vector2, canceled: bool) -> void:
	if not _pressed.begins_with("card "):
		super(at, canceled)
		return
	var card := _pressed.substr(5)
	_pressed = ""
	if canceled or not _can_act():
		return
	for hit in _hits:
		if hit["card"] == card and hit["rect"].has_point(at):
			_pending_card = card
			_send({"type": "play", "card": card})
			return


func _on_button(id: String) -> void:
	if _can_act() and id.begins_with("bid"):
		_pending_bid = id.substr(3).to_int()
		_sounds.play("button")
		_send({"type": "bid", "tricks": _pending_bid})


func _send(move: Dictionary) -> void:
	_pending_seq = _seq
	_emit_intent(move)
	_refresh(not _reduced)


# --- keyboard -----------------------------------------------------------------

func _key_cards() -> Array:
	var size := CardView.size_of(_metrics["hand_card"])
	return range(_hits.size()).map(func(i: int) -> Dictionary:
		return {"id": i, "rect": Rect2(_rests[_hits[i]["card"]] - size / 2.0, size)})


## The single row of bids sits close to the sentence on a small table.
func _key_targets() -> Array:
	var targets := super()
	if _metrics != WIDE:
		for target: Dictionary in targets:
			if target["id"] is String:
				var rect: Rect2 = target["rect"]
				target["rect"] = rect.grow_individual(0.0, -10.0, 0.0, 0.0)
	return targets


## A bid starts on the lowest the server offers.
func _key_question() -> String:
	var offer := _offer()
	return "" if offer.is_empty() or offer["bids"].is_empty() else "bid%d" % offer["bids"][0]


# --- drawing ------------------------------------------------------------------

func _draw_under(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	_draw_vira(canvas)
	_draw_info(canvas)
	if _metrics.has("strip"):
		Readout.strip(canvas, self, _metrics["strip"], _shown["manilha"], _shown["cards"],
				_shown["trick"].map(func(entry: Dictionary) -> String: return entry["card"]))
	for player: Dictionary in _shown["players"]:
		var place := _place_of(player["seat"])
		if place == "bottom":
			_draw_mine(canvas, player, _metrics["mine"])
		else:
			_draw_plate(canvas, player, _metrics["chips"][place])


## The card that names the manilha, and the word for it.
func _draw_vira(canvas: Node2D) -> void:
	var box: Rect2 = _metrics["vira"]
	Wood.slip(canvas, box, -0.02)
	var middle := box.position.x + 26.0 + (box.size.x - 26.0) / 2.0 + 8.0
	_text(canvas, Vector2(middle, box.position.y + 28), "Manilha", 14.0, SOFT_INK)
	_text(canvas, Vector2(middle - 9, box.position.y + 56), _shown["manilha"], 24.0, INK_WOOD)
	_star(canvas, Vector2(middle + 14, box.position.y + 56), 9.0)


## Which hand it is, and how the bids stand against its three tricks.
func _draw_info(canvas: Node2D) -> void:
	var box: Rect2 = _metrics["info"]
	Wood.slip(canvas, box, 0.025)
	var middle := box.get_center().x
	_text(canvas, Vector2(middle, box.position.y + 18), "Mão %d" % _shown["hand"], 19.0, INK_WOOD)
	var said := 0
	var sum := 0
	var standing := 0
	for player: Dictionary in _shown["players"]:
		if player["out"]:
			continue
		standing += 1
		said += 1 if player["bidIn"] else 0
		sum += maxi(player["bid"], 0)
	var bidding: bool = _shown["phase"] == "bid"
	_text(canvas, Vector2(middle, box.position.y + 42), "Palpites" if bidding else "Palpites: %d" % sum, 14.0,
			SOFT_INK)
	_text(canvas, Vector2(middle, box.position.y + 64),
			"%d de %d" % [said, standing] if bidding else "%d vazas" % Model.HAND, 19.0, INK_WOOD)


## The match is over and its last moment is on the table.
func _ended() -> bool:
	return not _result.is_empty() and _shown.get("phase") == "over"


## "win" or "draw" for a seat marked at the end, else "".
func _marked(seat: int) -> String:
	if not _ended() or not _end_told():
		return ""
	for entry: Dictionary in _result.get("seats", []):
		if int(entry["seat"]) == seat and entry["outcome"] != "loss":
			return entry["outcome"]
	return ""


## What a plate says of its seat now.
func _note(player: Dictionary) -> String:
	var seat: int = player["seat"]
	var mark := _marked(seat)
	if mark != "":
		return "" # the paper of the end says it; the rim marks who
	if player["out"]:
		return "capotou" if _capoted(player) else "saiu"
	if _gains.has(seat):
		return "acertou" if _gains[seat] == 0 else "perdeu %d" % _gains[seat]
	if _shown["phase"] != "bid":
		return "" # the badge says how the bid stands
	var said := "pensando…" if _to_act(player) else "vai dizer"
	if _is_you(seat) and _shown["bid"] >= 0:
		said = "disse %d" % _shown["bid"] # secret from the others, not from its own seat
	elif _is_you(seat) and _pending and _pending_bid >= 0:
		said = "disse %d" % _pending_bid
	elif player["bid"] >= 0:
		said = "disse %d" % player["bid"]
	elif player["bidIn"]:
		said = "já disse"
	return "abre, " + said if _shown["opener"] == seat else said


func _to_act(player: Dictionary) -> bool:
	if player["out"] or _shown["phase"] == "over" or not _result.is_empty():
		return false
	if _shown["phase"] == "play":
		return _shown["turn"] == player["seat"]
	return not player["bidIn"] and _turn_seats.has(player["seat"])


## The rim of a plate: who won or drew, else whose turn it is.
func _rim(player: Dictionary) -> Color:
	var mark := _marked(player["seat"])
	if mark != "":
		return CHOICE
	var together: bool = _shown["phase"] == "bid" and _view["bidding"] == "together"
	return CHOICE if _to_act(player) and not together else Color.TRANSPARENT


func _draw_plate(canvas: Node2D, player: Dictionary, box: Rect2) -> void:
	var seat: int = player["seat"]
	var mark := _marked(seat)
	var alpha := 1.0 if mark != "" or _connected(seat) and not player["out"] else 0.7
	var rim := _rim(player)
	var middle := box.get_center().x
	var room := box.size.x - 8.0
	var k: float = _metrics.get("k", 1.0)
	var size := _fit_size(_name_of(seat, 15.0 * k, INF), 15.0 * k, room, 13.0) # a long name shrinks before it is cut
	var turned := -0.015 if middle < _design_size().x / 2.0 else 0.015
	Wood.slip(canvas, box, turned)
	if rim.a > 0.0:
		canvas.draw_rect(box.grow(1.0), rim, false, 3.0)
	if _shape() == "wide" and middle != _design_size().x / 2.0 and not _is_you(seat):
		var side := 1.0 if middle < _design_size().x / 2.0 else -1.0
		for i in player["cards"]: # what is left in that hand, toward the middle of the table
			_lay_back(canvas, Vector2(middle + side * (box.size.x / 2.0 + 18.0 + i * 9.0), box.get_center().y), 30.0,
					(i - (player["cards"] - 1) / 2.0) * 0.12, alpha)
	_text(canvas, Vector2(middle, box.position.y + (box.size.y * 0.13 if k > 1.0 else 11.0)), _name_of(seat, size, room),
			size, Color(INK_WOOD, alpha))
	var tall := box.size.y >= 90.0
	var bet := Vector2(middle, box.position.y + (38.0 if tall else 33.0))
	var line := box.position.y + (64.0 if tall else 53.0)
	if k > 1.0: # the computer's plates: four rows by their height
		bet.y = box.position.y + box.size.y * 0.40
		line = box.position.y + box.size.y * 0.68
	var left: int = _view["limit"] - player["errors"]
	var hearts := Vector2(middle, box.end.y - (box.size.y * 0.14 if k > 1.0 else 14.0 if tall else 11.0))
	if not _connected(seat):
		_text(canvas, hearts, "sem conexão", 13.0, BRICK)
	else:
		var heart := (17.0 if tall else 15.0) * (1.05 if k > 1.0 else 1.0)
		_draw_lives(canvas, seat, hearts, left, heart, alpha)
	_draw_bet(canvas, player, bet, 17.0 if k > 1.0 else 16.0 if tall else 14.0, line)
	if player["out"]:
		_stamp_out(canvas, box.get_center())


func _draw_lives(canvas: CanvasItem, seat: int, at: Vector2, left: int, size: float, alpha: float) -> void:
	var around := Vector2((size + 2.0) * _view["limit"] + 22.0, size + 18.0)
	_draw_fresh(canvas, seat, "lives", Rect2(at - around / 2.0, around))
	Readout.lives(canvas, at, left, _view["limit"], size, alpha)


## The bid against the tricks won, or what is known of the bid while it is being made.
func _draw_bet(canvas: Node2D, player: Dictionary, at: Vector2, radius: float, line: float) -> void:
	if player["out"]:
		return
	var seat: int = player["seat"]
	var bid: int = player["bid"]
	var k: float = _metrics.get("k", 1.0)
	if _shown["phase"] == "bid" and _is_you(seat):
		bid = maxi(_shown["bid"], _pending_bid if _pending else -1)
	var said := _note(player)
	var ink := SOFT_INK
	if _gains.has(seat):
		ink = CHOICE if _gains[seat] == 0 else BRICK
	var size := _fit_size(said, 15.0 * k, 98.0 * k, 13.0)
	# The hand's result stands beside its badge, clear of the mark around the lives; the words of a bid go under it.
	var beside := _gains.has(seat) and said != ""
	if beside:
		at.x -= (10.0 + _text_width(said, size)) / 2.0
	_draw_fresh(canvas, seat, "bet", Rect2(at - Vector2(radius + 14.0, radius + 2.0),
			Vector2(radius + 14.0, radius + 2.0) * 2.0))
	if bid >= 0:
		Readout.bet_badge(canvas, self, at, bid, player["taken"], radius)
	else:
		_text(canvas, at, "?" if player["bidIn"] else "…", 22.0, CHOICE)
	if beside:
		_text(canvas, at + Vector2(radius + 10.0, 0), said, size, ink, -1)
	else:
		_text(canvas, Vector2(at.x, line), said, size, ink)


func _stamp_out(canvas: Node2D, at: Vector2) -> void:
	var box := Rect2(at - Vector2(36, 14), Vector2(72, 28))
	canvas.draw_rect(box, Wood.PAPER)
	canvas.draw_rect(box, BRICK, false, 3.0)
	_text(canvas, at, "FORA", 18.0, BRICK)


## This person's own line, or the first seat's when watching.
func _draw_mine(canvas: Node2D, player: Dictionary, box: Rect2) -> void:
	if box.size.y > 50.0:
		_draw_plate(canvas, player, box)
		return
	var rim := _rim(player)
	Wood.slip(canvas, box, 0.006)
	if rim.a > 0.0:
		canvas.draw_rect(box.grow(1.0), rim, false, 3.0)
	var middle := box.get_center().y
	var seat: int = player["seat"]
	_text(canvas, Vector2(box.position.x + 10, middle), _name_of(seat, 15.0, 116.0), 15.0, INK_WOOD, -1)
	var x := box.position.x + 160.0
	if player["out"]:
		_stamp_out(canvas, Vector2(x + 20.0, middle))
	else:
		var bid: int = player["bid"] if player["bid"] >= 0 else _shown["bid"]
		if bid < 0 and _is_you(seat) and _pending:
			bid = _pending_bid
		_draw_fresh(canvas, seat, "bet", Rect2(x - 26.0, box.position.y + 1.0, 52.0, box.size.y - 2.0))
		if bid >= 0:
			Readout.bet_badge(canvas, self, Vector2(x, middle), bid, player["taken"], 14.0)
		elif player["bidIn"]:
			_text(canvas, Vector2(x, middle), "?", 22.0, CHOICE)
		var said := _mine_words(player, bid)
		_text(canvas, Vector2(x + 30.0, middle), said[0], 15.0, said[1], -1)
	_draw_lives(canvas, seat, Vector2(box.end.x - 48, middle), _view["limit"] - player["errors"], 17.0, 1.0)


## What the compact row says beside its badge: [words, ink]. A bid still secret is told, never its number.
func _mine_words(player: Dictionary, bid: int) -> Array:
	var seat: int = player["seat"]
	var taken: int = player["taken"]
	if _gains.has(seat): # the hand's result, as the plates say it
		return [_note(player), CHOICE if _gains[seat] == 0 else BRICK]
	if _shown["phase"] != "bid":
		return ["", INK_WOOD] if bid < 0 else [Readout.words(bid, taken),
				BRICK if taken > bid else CHOICE if taken == bid else INK_WOOD]
	if _shown["opener"] == seat:
		return ["abre, já disse" if bid < 0 and player["bidIn"] else "abre", INK_WOOD]
	if bid >= 0:
		return ["seu palpite" if _is_you(seat) else "palpite", INK_WOOD]
	return ["já disse" if player["bidIn"] else "", INK_WOOD]


func _draw_over(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	for id: String in _at_rest():
		var node: Node2D = _nodes[id]
		var card: String = node.card
		if id != "vira" and node.face_up == 1.0 and card.left(card.length() - 1) == _shown["manilha"]:
			_star_on(canvas, node, 9.0)
	for entry: Dictionary in _shown["trick"]:
		if entry["seat"] == _won:
			_tag(canvas, _slot(_won), "Leva!", PAPER, INK_WOOD, 16.0) # across the middle: both indexes stay
	if _tied:
		_tag(canvas, _metrics["heart"], "Ninguém leva", PAPER, INK_WOOD, 19.0)
	var said := _status()
	_status_pill(canvas, _metrics["status"], said[0], said[1], _ended() and _outcome() == "win")
	_draw_buttons(canvas)


## The sentence that says whose turn it is and what is asked; gold when it is this person's.
func _status() -> Array:
	var phase: String = _shown["phase"]
	if phase == "over":
		return [_end_line(), false]
	var offer := _offer()
	if not offer.is_empty() and not offer["bids"].is_empty():
		# Spoken: the one bid the last speaker may not make is named, or its missing button is a riddle.
		for tricks in Model.HAND + 1:
			if not offer["bids"].has(tricks):
				return ["Seu palpite (%d não vale)" % tricks, true]
		return ["Quantas vazas você faz?", true]
	if not offer.is_empty() and not offer["play"].is_empty():
		return ["Sua vez: jogue uma carta", true]
	var turn: int = _shown["turn"]
	if phase == "bid":
		if turn >= 0 and turn != _your_seat:
			return ["Palpite de %s" % _name_of(turn, 19.0, 150.0), false]
		return ["Esperando os palpites", false]
	if turn < 0 or _pending:
		return ["", false]
	if turn == _your_seat:
		return ["Sua vez", true]
	return ["Vez de " + _name_of(turn, 19.0, 180.0), false]
