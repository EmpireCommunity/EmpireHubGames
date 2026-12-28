extends "res://shared/wood/card_table.gd"
## The capote table, 2 to 6 seats. It decides no rule: it draws view, events and secret, and offers only the
## legal intents.

const Model := preload("res://capote/model.gd")
const Readout := preload("res://capote/readout.gd")

# The three compositions (`_shape`), in table units: the canvas is what the hub's plates leave (sheet B of HUB-84),
# so nothing of a person is drawn here. `trick` says, for up to so many seats, how wide a card of the trick is and how
# far from the heart it lies: above and below, to a side, and apart from the other one of its side (`trick`). The
# manilha's paper and the pile hold to the edges of the canvas, not of the composition (`_panel_box`, `_pile_at`).
const WIDE := {
	"size": Vector2(928, 590), "heart": Vector2(464, 236), "hand": Vector2(464, 484), "hand_card": 116.0, "spread": 124.0,
	"trick": {2: [104, 80, 0, 0], 4: [100, 78, 130, 0], 6: [96, 74, 124, 74]}, "panel": Vector2(336, 84), "pile": 60.0,
	"ask": Rect2(294, 282, 340, 36),
	"bids": [Rect2(281, 330, 84, 58), Rect2(375, 330, 84, 58), Rect2(469, 330, 84, 58), Rect2(563, 330, 84, 58)],
}
const TALL := {
	"size": Vector2(390, 520), "heart": Vector2(195, 140), "hand": Vector2(195, 355), "hand_card": 90.0, "spread": 106.0,
	"trick": {2: [76, 58, 0, 0], 4: [68, 54, 80, 0], 6: [64, 50, 76, 50]}, "panel": Vector2(378, 84), "pile": 40.0,
	"ask": Rect2(40, 178, 310, 36),
	"bids": [Rect2(15, 224, 84, 52), Rect2(107, 224, 84, 52), Rect2(199, 224, 84, 52), Rect2(291, 224, 84, 52)],
}
const SQUARE := {
	"size": Vector2(600, 450), "heart": Vector2(300, 124), "hand": Vector2(300, 302), "hand_card": 90.0, "spread": 106.0,
	"trick": {2: [70, 52, 0, 0], 4: [62, 50, 76, 0], 6: [58, 46, 70, 46]}, "panel": Vector2(380, 76), "pile": 44.0,
	"ask": Rect2(145, 126, 310, 34),
	"bids": [Rect2(108, 172, 90, 48), Rect2(206, 172, 90, 48), Rect2(304, 172, 90, 48), Rect2(402, 172, 90, 48)],
}
# Where the others sit, by how many they are: the next to play first, on the right.
const PLACES := {
	1: ["top"], 2: ["right", "left"], 3: ["right", "top", "left"],
	4: ["right_low", "right_high", "left_high", "left_low"],
	5: ["right_low", "right_high", "top", "left_high", "left_low"],
}
const OFF := 70.0 # past the edge of the canvas, where a card to or from a plate starts and ends
# A new hand: the cards go back into the pile, which is then shuffled, in the middle and large enough to be seen.
const SHUFFLED := 0.85 # of a card of your hand
# How long each moment of an update stays before the next (1.5 s after a trick, 5 s after a hand).
const PLAY_HOLD := 0.3
const SEE_HOLD := 0.3
const TRICK_HOLD := 0.65
const BIDS_HOLD := 0.8
const HAND_HOLD := 0.9 # reduced motion, and the last hand's calls: the server holds 5 s after a hand
const LAST_HOLD := 0.6 # the last hand, before the end effect
const OUT_HOLD := 1.2
const SEEN_HOLD := 0.5 # the least a call of the hand is on screen; with motion the gathering and shuffle go on under it
const CALLS_MOST := 1.5 # all the calls of a hand, with motion: with more of them each is shorter, the shuffle never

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
var _pending_bid := -1
var _hand_hold := HAND_HOLD
var _out_hold := OUT_HOLD
var _decider := -1 # the seat whose card took the last trick of the match
var _animated := false # the last update came to be watched, not to restore a table
var _new_hand := false # the update deals one: the trick goes back into the deck, not to who took it
var _gathered := false # the cards are in the pile and the next hand is not yet dealt
var _untold := false # the next hand is being dealt and its vira has not turned: the manilha is not said yet
var _call_hold := SEEN_HOLD # one call of the hand, with motion
var _ready_at := 0.0 # seconds into the update at which the pile is shuffled
var _trick_to_gather := 0 # cards of the trick that will lie there when the hand is gathered
var _deck: Deck
var _second := -1 # the last second the bid's clock was drawn with


func _ready() -> void:
	super()
	_deck = Deck.new(_art)
	add_child(_deck)
	move_child(_deck, _cards_root.get_index()) # over the wood's papers, under every card


## A canvas of another size puts the pile where the new composition has it, whatever it was doing.
func _resize() -> void:
	if _deck: # not yet there on the first one
		_deck.still(0)
		_untold = false # a deal cut short shows its vira
	super()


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
	_seq = message["seq"]
	_forget_result(_seq)
	_animated = message["animate"]
	_settle_round += 1
	_won = -1
	_tied = false
	_view = view
	_hide_call()
	_untold = false
	_sounds.hush()
	if not message["animate"] or _shown.is_empty():
		_deck.still(_deck.left)
		_arrive(after, legal, false)
		_settle_after(0.0, _seq)
		return
	var events := Model.events(message["events"])
	_new_hand = events.any(func(event: Dictionary) -> bool: return event["type"] == "deal")
	if same:
		_bid_goes_on(after, legal, events)
		return
	_legal = [] # nothing to tap while the table is still showing what happened
	_shown["turn"] = -1
	_refresh(false)
	var at := 0.0
	_ready_at = 0.0
	_trick_to_gather = _shown["trick"].size() \
			+ events.filter(func(event: Dictionary) -> bool: return event["type"] == "play").size()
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
	if _shown["players"].any(func(player: Dictionary) -> bool:
			return player["bidIn"] and not said.has(player["seat"]) and not _is_you(player["seat"])):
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


## What says who went out takes its time from the hand's hold: the server gives 5 s after a hand, and what goes
## past them is bid time. The last hand has no bid after it.
func _share_hold(calls: int, last: bool) -> void:
	_out_hold = OUT_HOLD if calls == 0 or last else minf(OUT_HOLD, (HAND_HOLD - SEEN_HOLD) / calls)
	_hand_hold = HAND_HOLD if last else HAND_HOLD - _out_hold * calls
	_call_hold = minf(SEEN_HOLD, CALLS_MOST / (calls + 1))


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


## The table as the update leaves it, with what this person may do now.
func _arrive(state: Dictionary, legal: Dictionary, motion: bool) -> void:
	# The last trick stays on the table, under the paper of the end.
	if state["phase"] == "over" and _animated and not _shown.is_empty():
		state["trick"] = _shown["trick"]
		_decider = _won
	_shown = state
	_gathered = false
	_untold = false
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
			var moving := _new_hand and not _reduced
			if moving: # the cards are gathered and shuffled under the calls, so that the deal fits the server's hold
				_later(at, _show_gather)
				_ready_at = at + _gather_time(_trick_to_gather) + Deck.SHUFFLE
			_later(at, _show_hand_end.bind(event["errors"], last))
			return at + (LAST_HOLD if last else _call_hold if moving else _hand_hold)
		"out":
			var moving := _new_hand and not _reduced
			_later(at, _show_out.bind(event["seat"], _call_hold if moving else _out_hold))
			return at + (_call_hold if moving else _out_hold)
		"deal":
			if _reduced:
				_later(at, _show_deal.bind(after, false))
				return at
			if _ready_at == 0.0: # a deal with no hand before it
				_later(at, _show_gather)
				_ready_at = at + _gather_time(_trick_to_gather) + Deck.SHUFFLE
			var start := maxf(at, _ready_at)
			_later(start, _show_deal.bind(after, true))
			var standing: int = after["players"].filter(func(player: Dictionary) -> bool: return not player["out"]).size()
			return start + Deck.deal_time(standing * Model.HAND + 1) + Wood.TURN_TIME
	return at


func _show_bids(after: Dictionary) -> void:
	_shown["players"] = after["players"].duplicate(true)
	_shown["phase"] = after["phase"]
	for player: Dictionary in _shown["players"]:
		player["taken"] = 0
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


## A word about what the hand cost this person; the plates show everyone's. The last hand leaves the word and the
## sound to the end effect.
func _show_hand_end(errors: Dictionary, last: bool) -> void:
	var sub := _count_errors(errors)
	if not last:
		_show_call("Fim da mão", sub, GOLD_SOFT, _call_spot(), 34.0, not _reduced)
		if _reduced or not _new_hand: # with a deal to come, the word stays over the gathering until it starts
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
		if _is_you(seat):
			var more := maxi(0, errors[seat] - player["errors"])
			sub = "Você acertou!" if more == 0 else "Você perdeu %d" % more
		player["errors"] = errors[seat]
	return sub


## Calls stand over the spent hand, clear of the middle, where the cards are shuffled or the last trick stays for the
## end; with a hand still held, in the open middle.
func _call_spot() -> Vector2:
	return _metrics["hand"] if _shown["cards"].is_empty() else _metrics["heart"]


## Out by the errors, or gone from the match with errors to spare.
func _capoted(player: Dictionary) -> bool:
	return player["errors"] >= _view["limit"]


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
	if _reduced or not _new_hand: # with a deal to come, the call stays over the gathering until it starts
		_later(hold - 0.05, _hide_call)
	_sounds.play("call")
	_refresh(false)


## The last of the trick's `trick` cards and the vira lands this long after the gathering starts.
static func _gather_time(trick: int) -> float:
	return Wood.GATHER + Wood.GATHER_GAP * trick


## The pile comes to the open middle and every card goes back into it, to be shuffled there: the last trick, the vira
## and what the others held.
func _show_gather() -> void:
	if _reduced: # turned on since this was timed: nothing flies, and the deal shows the hand at once
		return
	var ids: Array = _shown["trick"].map(func(entry: Dictionary) -> String: return entry["card"])
	var width: float = _metrics["hand_card"] * SHUFFLED
	var to: Vector2 = _metrics["heart"]
	var took := _gather(ids + ["vira"], to, width, true)
	_deck.slide(to, width, 0.0, took)
	_collect(_shown["players"].filter(func(player: Dictionary) -> bool:
		return not player["out"] and not _is_you(player["seat"])).map(func(player: Dictionary) -> Vector2:
		return _seat_spot(player["seat"])), to, width)
	_shown["trick"] = []
	_won = -1
	_tied = false
	_gathered = true
	_deck.fill(Model.DECK, took)
	_deck.shuffle(took)
	_sounds.play("shuffle.cards", took) # "shuffle" alone is domino tiles
	_refresh(false)


func _show_deal(after: Dictionary, motion: bool) -> void:
	_hide_call()
	_won = -1
	_tied = false
	_clear_cards()
	for key: String in ["hand", "vira", "manilha", "cards", "bid", "phase", "opener"]:
		_shown[key] = after[key].duplicate() if after[key] is Array else after[key]
	_shown["players"] = after["players"].duplicate(true)
	_shown["trick"] = []
	motion = motion and not _reduced
	for player: Dictionary in _shown["players"]:
		player["cards"] = 0 if player["out"] else Model.HAND
	_gathered = false
	if not motion:
		_sounds.play("deal")
		_deck.still(_left_after_deal())
		_refresh(false)
		return
	_untold = true
	_refresh(false) # the cards at their places, from which they are then dealt
	_deck.still(Model.DECK) # from the middle, where it was shuffled
	_deck.position = _metrics["heart"]
	_deck.width = _metrics["hand_card"] * SHUFFLED
	var seats: Array = _shown["players"].filter(func(player: Dictionary) -> bool: return not player["out"]) \
			.map(func(player: Dictionary) -> int: return player["seat"])
	var mine: Array = _sorted_hand()
	var turns := Deck.turns(seats, _shown["opener"], Model.HAND).map(func(seat: int) -> Dictionary:
		if _is_you(seat) and not mine.is_empty():
			return {"id": mine.pop_front()}
		return {"to": _seat_spot(seat)})
	turns.append({"id": "vira"})
	var took := _deal(_deck, turns)
	_deck.slide(_pile_at(), _metrics["pile"], took, MOVE)
	_later(took + Wood.TURN_TIME / 2.0, _tell_manilha) # as the vira shows its face


func _tell_manilha() -> void:
	_untold = false
	_on_table_changed()


## The manilha as the table may say it: "" from the gathering of a hand until the next vira turns.
func _manilha() -> String:
	return "" if _gathered or _untold else _shown["manilha"]


## What stays in the pile once everyone standing has a hand and the vira is up.
func _left_after_deal() -> int:
	var standing: int = _shown["players"].filter(func(player: Dictionary) -> bool: return not player["out"]).size()
	return Model.DECK - standing * Model.HAND - 1


# --- layout -------------------------------------------------------------------

## The composition goes by the canvas the hub leaves: a short one is drawn at its own, smaller, measures.
func _shape() -> String:
	var canvas := get_viewport_rect().size
	var aspect := canvas.x / maxf(canvas.y, 1.0)
	if aspect <= 0.9:
		return "tall"
	return "wide" if aspect >= 1.3 and canvas.y / _density >= 420.0 else "square"


func _design_size() -> Vector2:
	_metrics = {"wide": WIDE, "square": SQUARE, "tall": TALL}[_shape()]
	return _metrics["size"]


func _heart() -> Vector2:
	return _metrics["heart"]


## The paper of the question and the blocks under it.
func _sheet_box() -> Rect2:
	var blocks: Array = _metrics["bids"]
	return (_metrics["ask"] as Rect2).merge(blocks[0]).merge(blocks[-1])


## The manilha's paper: at the top left of the canvas, at its bottom where the canvas is wide and low, and across
## the bottom on a phone or a small frame.
func _panel_box() -> Rect2:
	var size: Vector2 = _metrics["panel"]
	var area := _area()
	if _metrics != WIDE:
		return Rect2(Vector2(area.get_center().x - size.x / 2.0, area.end.y - size.y - 6.0), size)
	var y := area.end.y - size.y - 8.0 if _low(area) else area.position.y + 8.0
	return Rect2(Vector2(area.position.x + 10.0, y), size)


## The pile: across the canvas from the manilha's paper, at the top, or at the bottom where the paper is there.
func _pile_at() -> Vector2:
	var area := _area()
	var half := CardView.size_of(_metrics["pile"]) / 2.0
	var x := area.end.x - half.x - 10.0
	if _metrics == WIDE and _low(area):
		return Vector2(x, area.end.y - half.y - 8.0)
	return Vector2(x, area.position.y + half.y + (26.0 if _metrics == WIDE else 14.0))


## The canvas in table units.
func _area() -> Rect2:
	return _visible if _visible.has_area() else Rect2(Vector2.ZERO, _metrics["size"])


static func _low(area: Rect2) -> bool:
	return area.size.x >= area.size.y * 2.0


## Over the lower part of the last trick; with no card on the table, where the spent hand was, clear of the plates.
func _end_at() -> Vector2:
	if _shown.is_empty() or _shown["trick"].is_empty(): # a result may also come before any update
		return Vector2(_design_size().x / 2.0, _metrics["hand"].y)
	return _metrics["heart"] + Vector2(0, CardView.size_of(_trick_card()).y * 1.35)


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


## Just off the canvas, towards the seat's plate, which the hub draws; your own hand is on the table.
func _seat_spot(seat: int) -> Vector2:
	if _shown.is_empty():
		return _heart()
	var place := _place_of(seat)
	if place == "bottom":
		return _metrics["hand"] if _match_seat != null else Vector2(_heart().x, _area().end.y + OFF)
	return plate_spot(place, PLACES[_shown["players"].size() - 1], _area(), _metrics == TALL)


## Where the hub's plate of a place is (sheet B of HUB-84). A phone has them in a row over the canvas, the next to
## play last; a wide low window has them in two columns, yours at the foot of the left one; else two plates stand at
## each side and one above.
static func plate_spot(place: String, places: Array, area: Rect2, tall: bool) -> Vector2:
	if tall:
		var row := ["left_low", "left_high", "left", "top", "right", "right_high", "right_low"].filter(
				func(other: String) -> bool: return places.has(other))
		return Vector2(area.position.x + area.size.x * (row.find(place) + 0.5) / row.size(), area.position.y - OFF)
	var at_left := place.begins_with("left")
	var x := area.position.x - OFF if at_left else area.end.x + OFF
	if _low(area):
		var column := ["left_high", "left", "left_low"] if at_left else ["top", "right_high", "right", "right_low"]
		column = column.filter(func(other: String) -> bool: return places.has(other))
		var rows := column.size() + (1 if at_left else 0)
		return Vector2(x, area.position.y + area.size.y * (column.find(place) + 0.5) / rows)
	if place == "top":
		return Vector2(area.get_center().x, area.position.y - OFF)
	var down := 0.3 if place.ends_with("high") else 0.65 if place.ends_with("low") else 0.45
	return Vector2(x, area.position.y + area.size.y * down)


func _vira_spot() -> Vector2:
	var box := _panel_box()
	return Vector2(box.position.x + Readout.VIRA_ROOM / 2.0 + 1.0, box.get_center().y)


## This person's cards, weak to strong: left to right.
func _sorted_hand() -> Array:
	var cards: Array = _shown["cards"].duplicate()
	cards.sort_custom(func(a: String, b: String) -> bool:
		return Readout.strength(a, _shown["manilha"]) < Readout.strength(b, _shown["manilha"]))
	return cards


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
	if not _gathered:
		goals["vira"] = {"card": _shown["vira"], "position": _vira_spot(), "width": 44.0}
	if not _deck.busy():
		_deck.still(Model.DECK if _gathered else _left_after_deal())
		_deck.position = _metrics["heart"] if _gathered else _pile_at()
		_deck.width = _metrics["hand_card"] * SHUFFLED if _gathered else _metrics["pile"]

	for entry: Dictionary in _shown["trick"]:
		var card: String = entry["card"]
		var seat: int = entry["seat"]
		goals[card] = {"card": card, "position": _slot(seat), "width": width,
				"ring": CHOICE if seat == _won else Color.TRANSPARENT, "z": 3 if seat == _won else 1,
				"lift": 1.0 if seat == _won else 0.0}
		if not from.has(card) and not _nodes.has(card):
			from[card] = _seat_spot(seat)

	var cards := _sorted_hand()
	var big: float = _metrics["hand_card"]
	var playable: Array = offer.get("play", [])
	for i in cards.size():
		var card: String = cards[i]
		var at: Vector2 = _metrics["hand"] + Vector2((i - (cards.size() - 1) / 2.0) * _metrics["spread"], 0)
		var can := playable.has(card)
		if can: # higher on a phone
			at.y -= 14.0 if _metrics == TALL else 8.0
		if card == _pending_card:
			at.y -= 16.0
		_rests[card] = at
		goals[card] = {"card": card, "position": at, "width": big, "ring": _ring_of(can, playable.size(), cards.size()),
				"z": 4, "rotation": (i - (cards.size() - 1) / 2.0) * 0.06, "lift": 1.0 if card == _pending_card else 0.0}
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


## A bid starts on the lowest the server offers.
func _key_question() -> String:
	var offer := _offer()
	return "" if offer.is_empty() or offer["bids"].is_empty() else "bid%d" % offer["bids"][0]


# --- drawing ------------------------------------------------------------------

func _draw_under(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	Readout.panel(canvas, self, _panel_box(), _manilha(), _shown["cards"],
			_shown["trick"].map(func(entry: Dictionary) -> String: return entry["card"]))


func _draw_over(canvas: Node2D) -> void:
	if _shown.is_empty():
		return
	for id: String in _at_rest():
		var node: Node2D = _nodes[id]
		var card: String = node.card
		if id != "vira" and node.visible and node.face_up == 1.0 and card.left(card.length() - 1) == _manilha():
			_star_on(canvas, node, 9.0)
	for entry: Dictionary in _shown["trick"]:
		if entry["seat"] == _won:
			_tag(canvas, _slot(_won), "Leva!", PAPER, INK_WOOD, 16.0) # across the middle: both indexes stay
	if _tied:
		_tag(canvas, _metrics["heart"], "Ninguém leva", PAPER, INK_WOOD, 19.0)
	_draw_question(canvas)
	_draw_buttons(canvas)


## The one sentence of the table: what a bid asks, with the clock it has; or what the keyboard has to say.
func _draw_question(canvas: Node2D) -> void:
	var said := _question() if _notice.is_empty() else _notice
	if said.is_empty() or _ending_due or not _paper_words.is_empty():
		return
	var box: Rect2 = _metrics["ask"]
	if _question().is_empty(): # the keyboard's words go just over the hand, out of the open middle
		box.position.y = _metrics["hand"].y - CardView.size_of(_metrics["hand_card"]).y / 2.0 - box.size.y - 18.0
	Wood.slip(canvas, box)
	var clock := _sheet_clock() if not _question().is_empty() else ""
	var room := box.size.x - 20.0 - (_text_width(clock, 19.0) + 14.0 if clock != "" else 0.0)
	var size := _fit_size(said, 19.0, room, 13.0)
	var middle := box.get_center()
	if clock != "":
		middle.x -= (_text_width(clock, 19.0) + 14.0) / 2.0
		_text(canvas, Vector2(box.end.x - 12.0, middle.y), clock, 19.0, BRICK if clock.begins_with("!") else INK_WOOD, 1)
	_text(canvas, middle, said, size, INK_WOOD)


## What this person is asked to say, "" when nothing: whose turn it is, the hub's plates say.
func _question() -> String:
	var offer := _offer()
	if offer.is_empty() or offer["bids"].is_empty():
		return ""
	# Spoken: the one bid the last speaker may not make is named, or its missing button is a riddle.
	for tricks in Model.HAND + 1:
		if not offer["bids"].has(tricks):
			return "Seu palpite (%d não vale)" % tricks
	return "Quantas vazas você faz?"


## Only on the paper of your own bid: everywhere else the hub draws the clock.
func _sheet_clock() -> String:
	if _turn_at < 0 or _turn_left <= 0 or _question().is_empty():
		return ""
	var left := _time_left_of_turn(Time.get_ticks_msec())
	var seconds := ceili(left / 1000.0)
	return ("! " if left < LOW_MS else "") + "%d:%02d" % [seconds / 60, seconds % 60]


func _process(_delta: float) -> void:
	if _buttons.is_empty() or _turn_at < 0:
		return
	var second := ceili(_time_left_of_turn(Time.get_ticks_msec()) / 1000.0)
	if second != _second:
		_second = second
		_over.queue_redraw()
