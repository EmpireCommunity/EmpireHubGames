extends "res://shared/card_table.gd"
## The truco table. It decides no rule: it draws view, events and secret, and offers only the legal intents.

const Model := preload("res://truco/model.gd")

const WoodCards := preload("res://truco/wood_cards.gd")
const WOOD := preload("res://art/wood/table.webp")
const LIGHT := preload("res://art/wood/light.png")
const PAPER_SHEET := preload("res://art/wood/paper.png")
const BLOCKS := {"go": preload("res://art/wood/block-violet.png"), "call": preload("res://art/wood/block-brick.png"),
		"stop": preload("res://art/wood/block-tan.png"), "quiet": preload("res://art/wood/block-tan.png")}

# Direction A (DESIGN.md): ink on paper, violet for what you choose, brick for the raise, tan for the way out. Lit
# colours (art/wood/README.md).
const INK_WOOD := Color("241a3d")
const PAPER := Color("fbf9f3")
const ON_BLOCK := Color("f6f0e2")
const CHOICE := Color("3d2c7a")
const BRICK := Color("a3231b")
const SOFT_INK := Color("5a4a3a")
const WOOD_REPEAT := 760.0 # units one tile of the wood covers
const DEAL_TIME := 0.36 # hub42/a, "Motion": each card slides for this long, the next one DEAL_GAP later
const DEAL_GAP := 0.1
const SHEET_STRIP := 46.0 # the sheet with a sentence and no button

# Safe areas of the three compositions (card_table.gd, `_shape`). All in table units. `chips` are the other seats'
# name tags, their backs beside them; `sheet` is the paper at your side, with the sentence and the blocks.
const WIDE := {
	"size": Vector2(800, 500), "heart": Vector2(400, 196), "card": 96.0, "hand": Vector2(372, 390), "hand_card": 116.0,
	"slots": {"bottom": Vector2(400, 214), "right": Vector2(452, 194), "top": Vector2(400, 176), "left": Vector2(348, 194)},
	"chips": {"top": Rect2(335, 46, 130, 32), "left": Rect2(10, 236, 120, 32), "right": Rect2(670, 236, 120, 32),
			"bottom": Rect2(335, 300, 130, 32)},
	"score": Rect2(664, 56, 124, 82), "value": Rect2(664, 148, 124, 46), "status": Vector2(400, 300),
	"deck": Vector2(142, 138), "deck_card": 70.0, "call": Vector2(562, 232), "call_size": 56.0, "ask": Vector2(562, 232),
	"ask_size": 46.0, "spread": 124.0, "sheet": Rect2(564, 374, 230, 120),
}
const TALL := {
	"size": Vector2(390, 640), "heart": Vector2(195, 252), "card": 100.0, "hand": Vector2(195, 424), "hand_card": 112.0,
	"slots": {"bottom": Vector2(195, 266), "right": Vector2(250, 252), "top": Vector2(195, 232), "left": Vector2(140, 252)},
	"chips": {"top": Rect2(130, 48, 130, 32), "left": Rect2(4, 236, 82, 32), "right": Rect2(304, 236, 82, 32),
			"bottom": Rect2(130, 352, 130, 32)},
	"score": Rect2(272, 62, 112, 82), "value": Rect2(272, 152, 112, 44), "status": Vector2(195, 540),
	"deck": Vector2(58, 128), "deck_card": 80.0, "call": Vector2(268, 224), "call_size": 56.0, "ask": Vector2(268, 224),
	"ask_size": 46.0, "spread": 119.0, "sheet": Rect2(6, 516, 378, 118),
}
const SQUARE := {
	"size": Vector2(500, 500), "heart": Vector2(250, 196), "card": 76.0, "hand": Vector2(250, 326), "hand_card": 86.0,
	"slots": {"bottom": Vector2(250, 208), "right": Vector2(292, 192), "top": Vector2(250, 176), "left": Vector2(208, 192)},
	"chips": {"top": Rect2(190, 42, 120, 30), "left": Rect2(6, 214, 104, 30), "right": Rect2(390, 214, 104, 30),
			"bottom": Rect2(190, 260, 120, 30)},
	"score": Rect2(386, 46, 108, 82), "value": Rect2(386, 136, 108, 44), "status": Vector2(250, 420),
	"deck": Vector2(52, 118), "deck_card": 56.0, "call": Vector2(366, 214), "call_size": 46.0, "ask": Vector2(366, 214),
	"ask_size": 38.0, "spread": 94.0, "sheet": Rect2(6, 394, 488, 100),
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
var _end_paper := Node2D.new() # the paper thrown over the table when the match ends
var _ending := {} # {title, why, ink} written on it; {} while the match goes
var _heavy := FontVariation.new()


func _init() -> void:
	_art.free()
	_art = WoodCards.new()


func _ready() -> void:
	super()
	_bold.base_font = WoodCards.FACE
	_bold.variation_embolden = 0.0
	_heavy.base_font = WoodCards.HEAVY
	_end_paper.z_index = 22
	_end_paper.draw.connect(_draw_end_paper)
	add_child(_end_paper)


func before_update(message: Dictionary) -> void:
	super(message)
	_put_paper_away()


func _put_paper_away() -> void:
	_ending = {}
	_end_paper.queue_redraw()


## The big words are a weight heavier.
func _shout(canvas: CanvasItem, at: Vector2, text: String, size: float, color: Color) -> void:
	var usual := _bold
	_bold = _heavy
	_text(canvas, at, text, size, color)
	_bold = usual


## No yellow line: the paper at your side says whose turn it is.
func _turn_spot() -> Vector2:
	return Vector2.INF


## The end is a paper thrown on the table, with the deciding card slapped down under it; no shared effect.
func _play_end() -> void:
	if _replayed:
		_throw_paper(false)
	else:
		_later(maxf(0.0, (_rest_at - Time.get_ticks_msec()) / 1000.0), _throw_paper.bind(not _reduced))


func _throw_paper(motion: bool) -> void:
	var outcome := _outcome()
	var moment := "win" if _winner_seat() >= 0 else "tie"
	if outcome != "":
		moment = {"win": "win", "loss": "loss"}.get(outcome, "tie")
	if not _replayed:
		_sounds.play(moment)
	_ending = {"title": _end_words(outcome), "why": ENDED.get(_result.get("reason", ""), ""),
			"ink": CHOICE if moment == "win" else INK_WOOD}
	# Over the lower part of the last trick.
	var at := Vector2(_design_size().x / 2.0, _metrics["heart"].y + CardView.size_of(_metrics["card"]).y * 0.55)
	_end_paper.position = at
	_end_paper.rotation = -0.05
	_end_paper.scale = Vector2.ONE
	_end_paper.queue_redraw()
	_over.queue_redraw()
	if not motion:
		return
	var card := _end_piece()
	if card:
		card.scale = Vector2.ONE * 1.35
		card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_CUBIC) \
				.set_ease(Tween.EASE_IN)
		for entry: Dictionary in _shown["trick"]: # the neighbours give way to it
			var other: Node2D = _nodes.get(_trick_id(entry["seat"], entry["card"]))
			if other and other != card:
				var aside := signf(other.position.x - card.position.x + 0.5) * 18.0
				other.create_tween().tween_property(other, "position:x", other.position.x + aside, 0.16) \
						.set_delay(0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_end_paper.position = at + Vector2(0, 90)
	_end_paper.scale = Vector2.ONE * 1.25
	var thrown := _feedback_tween(_end_paper).set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	thrown.tween_property(_end_paper, "position", at, 0.36).set_delay(0.16)
	thrown.tween_property(_end_paper, "scale", Vector2.ONE, 0.36).set_delay(0.16)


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
	if state["phase"] == "over" and not _shown.is_empty():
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
			return at + DEAL_TIME + DEAL_GAP * 2.0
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
		goals[id] = {"card": entry["card"], "position": _metrics["slots"][side], "width": width, "rotation": turned,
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
				"ring": CHOICE if can else Color.TRANSPARENT, "dim": can and _covering, "z": 4, "delay": i * DEAL_GAP,
				"time": DEAL_TIME, "lift": 1.0 if i == _pending_index else 0.0}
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


## The blocks of the sheet, side by side at its foot, from the right: each {id, label, style, sub, held?}. The way
## on is wider than the others, and a block alone does not take the whole paper.
func _row(blocks: Array) -> void:
	var box: Rect2 = _metrics["sheet"]
	var gap := 8.0
	var weights := blocks.map(func(block: Array) -> float: return 1.35 if block[2] == "go" else 1.0)
	var whole: float = weights.reduce(func(sum: float, weight: float) -> float: return sum + weight, 0.0)
	var room := box.size.x - 24.0 - gap * (blocks.size() - 1)
	var one := minf(room / maxf(whole, 1.0), 180.0)
	var high := 58.0 if box.size.y >= 110.0 else 50.0
	var x := box.end.x - 12.0 - one * whole - gap * (blocks.size() - 1)
	for i in blocks.size():
		var block: Array = blocks[i]
		var width: float = one * weights[i]
		_button(block[0], Rect2(x, box.end.y - high - 8.0, width, high), block[1], block[2], block[3],
				block.size() > 4 and block[4])
		x += width + gap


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

func _draw_felt(canvas: Node2D) -> void:
	canvas.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var unit := WOOD_REPEAT / WOOD.get_width()
	var area := _visible.grow(2.0)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * unit)
	canvas.draw_texture_rect(WOOD, Rect2(area.position / unit, area.size / unit), true)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_texture_rect(LIGHT, area, false) # the window's falloff


## A slip of paper lying on the wood, `angle` as it was put down.
func _slip(canvas: CanvasItem, rect: Rect2, angle := 0.0) -> void:
	var under := Transform2D(angle, rect.get_center())
	var about := Rect2(-rect.size / 2.0, rect.size)
	WoodCards.nine(canvas, WoodCards.SHADOW_REST, Rect2(about.position + Vector2(2, 2), about.size).grow(8.0), 0.5,
			48.0, under)
	WoodCards.nine(canvas, PAPER_SHEET, about, 1.0 / 3.0, 18.0, under)
	canvas.draw_set_transform(Vector2.ZERO)


func _tag(canvas: CanvasItem, at: Vector2, text: String, _fill: Color, ink: Color, size := 17.0) -> void:
	var width := _text_width(text, size) + 22.0
	_slip(canvas, Rect2(at - Vector2(width / 2.0, size * 0.85), Vector2(width, size * 1.7)), -0.025)
	_text(canvas, at, text, size, BRICK if ink == BRICK else INK_WOOD)


## The mark of a manilha, in the table's violet.
func _star(canvas: CanvasItem, at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var reach := radius if i % 2 == 0 else radius * 0.48
		points.append(at + Vector2(0, -reach).rotated(TAU * i / 10.0))
	canvas.draw_colored_polygon(points, CHOICE)
	points.append(points[0])
	canvas.draw_polyline(points, PAPER, 1.5, true)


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
	_slip(canvas, box, 0.03)
	for row in 2:
		var side := _first_side() if row == 0 else 1 - _first_side()
		var y := box.position.y + box.size.y * (0.29 + 0.42 * row)
		_text(canvas, Vector2(box.position.x + 10, y), _side_name(side, 17.0, box.size.x - 54.0), 17.0, INK_WOOD, -1)
		_text(canvas, Vector2(box.end.x - 10, y), str(_shown["points"][side]), 30.0, INK_WOOD, 1)
		if _ended() and _winners().any(func(seat: int) -> bool: return _shown["teams"][side].has(seat)):
			canvas.draw_rect(Rect2(box.position.x + 10, y + 13.0, box.size.x - 20, 3.0), CHOICE)


## What the hand is worth, and who has taken each of its three tricks.
func _draw_value(canvas: Node2D) -> void:
	var box: Rect2 = _metrics["value"]
	var value: int = _shown["value"]
	_slip(canvas, box, -0.03)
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


## A back lying on the wood, turned by `angle`.
func _lay_back(canvas: CanvasItem, at: Vector2, width: float, angle: float, alpha := 1.0) -> void:
	var size := CardView.size_of(width)
	var about := Rect2(-size / 2.0, size)
	var baked: Dictionary = _art.face("", width)
	canvas.draw_set_transform(at, angle)
	_art.shadow(canvas, about, 0.0, angle, Transform2D(angle, at))
	canvas.draw_texture_rect(baked["texture"], about, false, Color(1, 1, 1, alpha))
	canvas.draw_set_transform(Vector2.ZERO)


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
	_slip(canvas, tag, -0.02)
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
	_slip(canvas, slip, -0.015 if side != "right" else 0.02)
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
	_draw_sheet(canvas)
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
			_tag(canvas, at, "coberta", PAPER, INK_WOOD)
		if entry["seat"] == _won:
			_tag(canvas, at + Vector2(0, half - 6.0), "Leva!", PAPER, INK_WOOD, 19.0)
	if _tied:
		_tag(canvas, _metrics["heart"], "Empatou", PAPER, INK_WOOD, 19.0)
	if _shown["phase"] == "eleven" and not _shown["partner"].is_empty():
		var middle: Vector2 = _metrics["heart"]
		var half := CardView.size_of(_metrics["card"]).y / 2.0
		_tag(canvas, middle - Vector2(0, half + 16.0), "Cartas do parceiro", PAPER, INK_WOOD)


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


## The paper at your side: what is asked or whose turn it is, and the blocks under it.
func _sheet_rect() -> Rect2:
	var box: Rect2 = _metrics["sheet"]
	if _buttons.is_empty():
		return Rect2(box.position.x, box.end.y - SHEET_STRIP, box.size.x, SHEET_STRIP)
	return box


func _draw_sheet(canvas: Node2D) -> void:
	var said: String = "" if not _ending.is_empty() else _status()[0]
	if said.is_empty() and _buttons.is_empty():
		return
	var box := _sheet_rect()
	_slip(canvas, box)
	var room := box.size.x - 24.0
	var at := Vector2(box.position.x + 14.0, box.position.y + (box.size.y / 2.0 if _buttons.is_empty() else 25.0))
	_text(canvas, at, said, _fit_size(said, 22.0, room, 15.0), INK_WOOD, -1)


func _draw_buttons(canvas: Node2D) -> void:
	for button in _buttons:
		var rect: Rect2 = button["rect"]
		var down: bool = _pressed == button["id"] or button["held"]
		var style: String = button["style"]
		var ink := INK_WOOD if style in ["stop", "quiet"] else ON_BLOCK
		var face := Rect2(rect.position + Vector2(0, 2 if down else 0), rect.size - Vector2(0, 3))
		var high := 3.0 if down else 9.0 # how far the block stands off the table
		WoodCards.nine(canvas, WoodCards.SHADOW_REST,
				Rect2(face.position + Vector2(0.65, 0.61) * high, face.size).grow(8.0), 0.5, 48.0)
		WoodCards.nine(canvas, BLOCKS[style], face, 1.0 / 3.0, 42.0)
		if button["held"]:
			canvas.draw_rect(face.grow(1.0), CHOICE, false, 3.0)
		var sub: String = button["sub"]
		var centre := face.get_center() - Vector2(0, 0 if sub.is_empty() else 8)
		_text(canvas, centre, button["label"], _fit_size(button["label"], 22.0, rect.size.x - 8.0, 14.0), ink)
		if not sub.is_empty():
			_text(canvas, centre + Vector2(0, 19), sub, _fit_size(sub, 15.0, rect.size.x - 6.0, 13.0), ink)


## The call, on a paper of its own: brick on stock, thrown down a little askew.
func _call_box() -> Dictionary:
	var title: String = _call_text["title"]
	var sub: String = _call_text["sub"]
	var room := _design_size().x * 0.62
	var size := _fit_size(title, _call_text["size"], room - 24.0, 24.0)
	var small := _fit_size(sub, 18.0, room - 20.0, 13.0)
	var width := maxf(_text_width(title, size), _text_width(sub, small)) + 36.0
	var height := size * 1.35 + (26.0 if not sub.is_empty() else 0.0)
	var up := height / 2.0 if sub.is_empty() else size * 0.7
	return {"rect": Rect2(-width / 2.0, -up, width, height), "size": size, "small": small}


func _draw_call() -> void:
	if _call_text.is_empty():
		return
	var box := _call_box()
	var rect: Rect2 = box["rect"]
	_slip(_call, rect, -0.07)
	_shout(_call, Vector2.ZERO, _call_text["title"], box["size"], BRICK)
	if not _call_text["sub"].is_empty():
		_text(_call, Vector2(0, box["size"] * 0.62 + 10.0), _call_text["sub"], box["small"], INK_WOOD)


func _draw_end_paper() -> void:
	if _ending.is_empty():
		return
	var room := _design_size().x - 60.0
	var size := _fit_size(_ending["title"], 56.0, room, 24.0)
	var why: String = _ending["why"]
	var width := _text_width(_ending["title"], size) + 44.0
	var high := size * 1.5 + (24.0 if not why.is_empty() else 0.0)
	_slip(_end_paper, Rect2(-width / 2.0, -high / 2.0, width, high))
	_shout(_end_paper, Vector2(0, 0 if why.is_empty() else -12), _ending["title"], size, _ending["ink"])
	if not why.is_empty():
		_text(_end_paper, Vector2(0, size * 0.6), why, 17.0, INK_WOOD)
