extends "res://shared/card_table.gd"
## A card table on the wood (README.md): wooden felt, card stock, the sentence and the choices on a paper at your side,
## calls on paper, and the end thrown on the table. A game extends this and keeps only its own rules and layout.

const Wood := preload("res://shared/wood/wood.gd")
const Ending := preload("res://shared/wood/ending.gd")
const WoodCards := preload("res://shared/wood/cards.gd")
const Deck := preload("res://shared/card_deck.gd")
const PAINT := {"go": "violet", "call": "brick", "stop": "tan", "quiet": "tan"} # a button's style to its block
const INK_WOOD := Wood.INK
const PAPER := Wood.PAPER
const ON_BLOCK := Wood.ON_BLOCK
const CHOICE := Wood.CHOICE
const BRICK := Wood.BRICK
const SOFT_INK := Wood.SOFT_INK
const SHEET_STRIP := 46.0 # the sheet with a sentence and no button
# An open table: the hub draws each person's plate around the canvas (sheet B of HUB-84). Where the others sit, by how
# many they are, the next to play first, on the right; a card to or from a plate starts or ends OFF past the edge.
const PLACES := {
	1: ["top"], 2: ["right", "left"], 3: ["right", "top", "left"],
	4: ["right_low", "right_high", "left_high", "left_low"],
	5: ["right_low", "right_high", "top", "left_high", "left_low"],
}
const OFF := 70.0
const SHUFFLED := 0.85 # the pile being shuffled, to a card of your hand: large enough to be seen

var _ending := Ending.new() # how the match ends on screen
var _paper_words := {} # {title, why} the end has said; {} while the match goes
var _heavy := FontVariation.new()
var _ending_due := false # the result is in and the paper not yet down: nothing else says it first
var _leaving: Array[Node2D] = [] # cards on their way to the deck, or from it off the table
var _dealt: Array[Node2D] = [] # cards of this table still on their way from the deck
var _key_offer := [] # the step, the question and the targets the keys last saw
var _key_armed := false # Enter acts: the mark was seen on this offer
var _deck: Deck


## Left and right go by the list (the hand, the pile, the blocks), wherever each stands on the table.
class ByList extends "res://shared/keyboard.gd":
	func _move(targets: Array, key: Key) -> void:
		if key != KEY_LEFT and key != KEY_RIGHT:
			super(targets, key)
			return
		var step := 1 if key == KEY_RIGHT else -1
		_focus = targets[posmod(_find(targets, _focus) + step, targets.size())]["id"]


func _init() -> void:
	_art.free()
	_art = WoodCards.new()
	_keyboard.free()
	_keyboard = ByList.new(self)


func _ready() -> void:
	super()
	_bold.base_font = Wood.FACE
	_bold.variation_embolden = 0.0
	_heavy.base_font = Wood.HEAVY
	add_child(_ending)
	_deck = Deck.new(_art)
	add_child(_deck)
	move_child(_deck, _cards_root.get_index()) # over the wood's papers, under every card


## The composition goes by the canvas the hub leaves: a short one is drawn at its own, smaller, measures.
func _shape() -> String:
	var canvas := get_viewport_rect().size
	var aspect := canvas.x / maxf(canvas.y, 1.0)
	if aspect < 1.0: # a portrait phone, also with the hub's score under the canvas
		return "tall"
	return "wide" if aspect >= 1.3 and canvas.y / _density >= 420.0 else "square"


## The canvas in table units.
func _area() -> Rect2:
	return _visible if _visible.has_area() else Rect2(Vector2.ZERO, _design_size())


static func _low(area: Rect2) -> bool:
	return area.size.x >= area.size.y * 2.0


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


## Where the pile is shuffled and dealt from: the open middle of the canvas, which each table may set apart from
## where its trick lies.
func _middle() -> Vector2:
	return _heart()


## The last of so many cards on the table lands this long after the gathering starts.
static func _gather_time(cards: int) -> float:
	return Wood.GATHER + Wood.GATHER_GAP * maxi(cards - 1, 0)


## The pile comes to the middle, takes back the cards of `ids` and the backs at `spots`, and is shuffled there, to
## hold `cards`.
func _shuffle_in(ids: Array, spots: Array, width: float, cards: int) -> void:
	var took := maxf(_gather(ids, _middle(), width, true), Wood.GATHER) # the others' backs take that at least
	_deck.slide(_middle(), width, 0.0, took)
	_collect(spots, _middle(), width)
	_deck.fill(cards, took)
	_deck.shuffle(took)
	_sounds.play("shuffle.cards", took) # "shuffle" alone is domino tiles


## A sentence on one line, or broken near its middle when it does not fit.
func _two_lines(said: String, size: float, room: float) -> PackedStringArray:
	if _text_width(said, size) <= room:
		return PackedStringArray([said])
	var cut := said.rfind(" ", said.length() / 2 + 4)
	if cut <= 0:
		cut = said.find(" ")
	if cut <= 0:
		return PackedStringArray([said])
	return PackedStringArray([said.left(cut), said.substr(cut + 1)])


## Where the paper at your side lies; each game says.
func _sheet_box() -> Rect2:
	var design := _design_size()
	return Rect2(6.0, design.y - 124.0, design.x - 12.0, 118.0)


## Where the paper of the end lands, and the cards beside the deciding one, which give way to it.
func _end_at() -> Vector2:
	return _design_size() / 2.0


func _end_neighbours() -> Array:
	return []


## The ring of a card that can be played, only when some cannot: a whole hand is not outlined.
func _ring_of(can: bool, playable: int, held: int) -> Color:
	return CHOICE if can and playable < held else Color.TRANSPARENT


func before_update(message: Dictionary) -> void:
	super(message)
	_put_paper_away()


## Before the next update lays the nodes: the end lets go of them.
func _put_paper_away() -> void:
	_drop_leaving()
	_ending_due = false
	_paper_words = {}
	_ending.stop()


## A phone turned: the end lets go, the table puts its nodes where the new layout has them, and the end is laid again
## at rest, with the words and the paper cut for the new width.
func _resize() -> void:
	var words := _call_text.duplicate()
	var scale_of_call: float = words.get("size", 0.0) / _call_size()
	_drop_leaving()
	if _deck: # not yet there on the first one
		_deck.still(0)
	super()
	if not words.is_empty(): # a call that is up goes to its place in the new composition
		_show_call(words["title"], words["sub"], words["color"], _call_spot(), scale_of_call * _call_size(), false)
	for node: Node2D in _nodes.values():
		node.face_up = 1.0
	if not _paper_words.is_empty(): # the end goes on from where it was, cut for the new width
		_ending._words = _end_words(_outcome())
		_ending._options["room"] = _design_size().x - 40.0
		_ending.place(_end_at())


## Where a call stands and the size the composition gives it; each table says its own.
func _call_spot() -> Vector2:
	return _call.position


func _call_size() -> float:
	return 1.0


func _drop_leaving() -> void:
	for node in _leaving:
		if is_instance_valid(node):
			node.queue_free()
	_leaving.clear()
	_end_deal()


## A deal cut short: the card is there, face up.
func _end_deal() -> void:
	for node in _dealt:
		if is_instance_valid(node):
			node.show()
			node.face_up = 1.0
	_dealt.clear()


## Laying the cards again cuts the flight of those still coming from the deck (a step that arrives early on a slow
## device).
func _place(goals: Dictionary, motion: bool, from: Dictionary = {}) -> void:
	_end_deal()
	super(goals, motion, from)


## A hand dealt from the pile, one card at a time: each of `turns` is {id} for a card already laid on the table, which
## flies from the pile face down and turns as it lands, or {to} for a back that crosses the table to someone else and
## is gone. The pile gets lower as each leaves. Returns how long it takes.
func _deal(deck: Deck, turns: Array, sound := "deal") -> float:
	var every := Deck.gap(turns.size())
	for i in turns.size():
		var turn: Dictionary = turns[i]
		var wait := maxf(i * every, 0.001)
		var node: Node2D
		var rest: Vector2
		var angle := (i % 5 - 2) * 0.05 # not all the same way
		var size := Vector2.ONE
		if turn.has("id"):
			node = _nodes.get(turn["id"])
			if node == null:
				continue
			rest = node.position
			angle = node.rotation
			_dealt.append(node)
			node.face_up = -1.0
			node.scale = Vector2.ONE * deck.width / node.width
		else:
			node = CardView.new(_art)
			node.width = deck.width
			node.face_up = -1.0
			node.z_index = 6
			_cards_root.add_child(node)
			_leaving.append(node)
			rest = turn["to"]
		node.position = deck.top()
		node.rotation = 0.0
		node.hide()
		var tween := node.create_tween()
		tween.tween_interval(wait)
		tween.tween_callback(node.show)
		tween.tween_property(node, "position", rest, Deck.FLIGHT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(node, "rotation", angle, Deck.FLIGHT)
		tween.parallel().tween_property(node, "scale", size, Deck.FLIGHT)
		if turn.has("id"):
			tween.tween_property(node, "face_up", 1.0, Wood.TURN_TIME).set_trans(Tween.TRANS_CUBIC)
			tween.finished.connect(_over.queue_redraw) # the manilha's star waits for the face
			tween.finished.connect(_dealt.erase.bind(node)) # landed: no longer on its way
			if _motion.has(turn["id"]):
				_motion[turn["id"]].kill()
			_motion[turn["id"]] = tween
		else:
			tween.parallel().tween_property(node, "modulate:a", 0.0, Deck.FLIGHT * 0.4).set_delay(Deck.FLIGHT * 0.6)
			tween.tween_callback(node.queue_free)
		_sounds.play(sound, wait)
	deck.leave(turns.size(), 0.0, every)
	return Deck.deal_time(turns.size())


## The backs others hold come from where they are into the pile at `to`, as the hand is gathered.
func _collect(spots: Array, to: Vector2, width: float) -> void:
	for spot: Vector2 in spots:
		var node := CardView.new(_art)
		node.width = width
		node.position = spot
		node.face_up = -1.0
		_cards_root.add_child(node)
		_leaving.append(node)
		var back := node.create_tween()
		back.tween_property(node, "position", to, Wood.GATHER).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		back.tween_callback(node.queue_free)


## The result may be marked on the table once the end has struck its blow; at once when it is laid still.
func _end_told() -> bool:
	return not _paper_words.is_empty() and (not _ending.is_running() or _ending._age >= Ending.BLOW)


func _mark_end() -> void:
	_under.queue_redraw()
	_over.queue_redraw()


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
	_ending_due = true
	_over.queue_redraw()
	if _replayed:
		_throw_paper(false)
	else:
		_later(maxf(0.0, (_rest_at - Time.get_ticks_msec()) / 1000.0), _throw_paper.bind(not _reduced))


## Held after the last card rests for as long as the longest end takes.
func _end_pause() -> float:
	return Ending.LIFE["win"] - Effects.LIFE["win"]


func _throw_paper(motion: bool, heard := true) -> void:
	var outcome := _outcome()
	var moment := "win" if _winner_seat() >= 0 else "tie"
	if outcome != "":
		moment = {"win": "win", "loss": "loss"}.get(outcome, "tie")
	_paper_words = {"title": _end_words(outcome), "why": ENDED.get(_result.get("reason", ""), "")}
	var card := _end_piece()
	var options := {"small": _paper_words["why"], "motion": motion, "room": _design_size().x - 40.0,
			"others": _end_neighbours().filter(func(node: Node2D) -> bool: return node != card)}
	if card:
		options["piece"] = card
		options["reach"] = CardView.size_of(card.width) / 2.0
	if heard and not _replayed:
		options["sound"] = _sounds.play
	_ending.play(moment, _paper_words["title"], _end_at(), options)
	_mark_end()
	if motion:
		get_tree().create_timer(Ending.BLOW + 0.02).timeout.connect(_mark_end)


## Cards turn over on their way back into the deck at `to`, shrinking to the deck's `width`; with reduced
## motion they are just gone. Returns how long it takes.
func _gather(ids: Array, to: Vector2, width: float, motion: bool) -> float:
	var sent := 0
	for id: String in ids:
		var node: Node2D = _nodes.get(id)
		if node == null:
			continue
		if _motion.has(id):
			_motion[id].kill()
			_motion.erase(id)
		_nodes.erase(id)
		if not motion:
			node.queue_free()
			continue
		_leaving.append(node)
		var wait := sent * Wood.GATHER_GAP
		var back := node.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		back.tween_property(node, "position", to, Wood.GATHER).set_delay(wait)
		back.tween_property(node, "rotation", 0.0, Wood.GATHER).set_delay(wait)
		back.tween_property(node, "scale", Vector2.ONE * width / node.width, Wood.GATHER).set_delay(wait)
		back.tween_property(node, "face_up", -1.0, Wood.GATHER).set_delay(wait) # edge on at the half
		back.chain().tween_callback(node.queue_free)
		sent += 1
	return Wood.GATHER + (sent - 1) * Wood.GATHER_GAP if sent else 0.0


## A back lying on the wood, turned by `angle`.
func _lay_back(canvas: CanvasItem, at: Vector2, width: float, angle: float, alpha := 1.0) -> void:
	var size := CardView.size_of(width)
	var about := Rect2(-size / 2.0, size)
	var baked: Dictionary = _art.face("", width)
	canvas.draw_set_transform(at, angle)
	_art.shadow(canvas, about, 0.0, angle, Transform2D(angle, at))
	canvas.draw_texture_rect(baked["texture"], about, false, Color(1, 1, 1, alpha))
	_art.smooth(canvas, about, Color(1, 1, 1, alpha))
	canvas.draw_set_transform(Vector2.ZERO)


## A tap on a card of your hand that no move takes (the table still showing what happened, not your turn, a card that
## does not fit now) is answered, never swallowed: the card flashes and shakes.
func _release_at(at: Vector2, canceled: bool) -> void:
	var taken := not _pressed.is_empty()
	super(at, canceled)
	if not taken and not canceled:
		var node := _held_at(at)
		if node:
			_not_yet(node)


## The ids of the cards in this person's hand; each game says.
func _hand_ids() -> Array:
	return []


## The card of the hand on top at `at`, null where there is none.
func _held_at(at: Vector2) -> Node2D:
	var held: Array = _hand_ids().map(func(id: String) -> Variant: return _nodes.get(id))
	for i in range(_cards_root.get_child_count() - 1, -1, -1):
		var node: Node2D = _cards_root.get_child(i)
		var size := CardView.size_of(node.width)
		if node.visible and held.has(node) and Rect2(node.position - size / 2.0, size).has_point(at):
			return node
	return null


func _not_yet(node: Node2D) -> void:
	_sounds.play("refused")
	var ring: Color = node.ring
	node.ring = BRICK # also what is seen with reduced motion, and with the sound off
	var back := node.create_tween() # the card's own, so it goes when the card does
	back.tween_interval(0.3)
	back.tween_callback(func() -> void:
		if node.ring == BRICK:
			node.ring = ring)
	# A card on its way, or already shaking, is not shaken: it would come to rest out of its place.
	var id: String = _nodes.find_key(node)
	var flight: Tween = _motion.get(id)
	var shaking: Tween = node.get_meta("shake") if node.has_meta("shake") else null
	if not _reduced and not (flight and flight.is_running()) and not (shaking and shaking.is_running()):
		_shake(node, node.position, 0.0)
		node.set_meta("shake", _feedback.back())


## The turn's clock as the sheet says it; "" where a table shows none.
func _sheet_clock() -> String:
	return ""


## The card lies on its back until `after` seconds from now, then turns.
func _turn_over(id: String, after: float) -> void:
	var node: Node2D = _nodes.get(id)
	if node == null:
		return
	node.face_up = -1.0
	var turn := _feedback_tween(node)
	turn.tween_property(node, "face_up", 1.0, Wood.TURN_TIME).set_delay(after).set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_IN_OUT)
	turn.finished.connect(_over.queue_redraw) # the manilha's star waits for the face


func _draw_felt(canvas: Node2D) -> void:
	Wood.table(canvas, _visible.grow(2.0))


func _tag(canvas: CanvasItem, at: Vector2, text: String, _fill: Color, ink: Color, size := 17.0) -> void:
	var width := _text_width(text, size) + 22.0
	Wood.slip(canvas, Rect2(at - Vector2(width / 2.0, size * 0.85), Vector2(width, size * 1.7)), -0.025)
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


## The paper at your side: what is asked or whose turn it is, and the blocks under it.
func _sheet_rect() -> Rect2:
	var box := _sheet_box()
	if _buttons.is_empty():
		return Rect2(box.position.x, box.end.y - SHEET_STRIP, box.size.x, SHEET_STRIP)
	return box


## The sentence a card table says goes on the paper at your side, not where the felt's pill stood; once the paper of
## the end is down it says nothing.
func _status_pill(canvas: CanvasItem, _at: Vector2, text: String, _mine: bool, _won := false) -> void:
	var said := "" if _ending_due or not _paper_words.is_empty() else text if _notice.is_empty() else _notice
	if said.is_empty() and _buttons.is_empty():
		return
	var box := _sheet_rect()
	Wood.slip(canvas, box)
	var at := Vector2(box.position.x + 14.0, box.position.y + (box.size.y / 2.0 if _buttons.is_empty() else 25.0))
	var clock := _sheet_clock()
	var room := box.size.x - 24.0 - (_text_width(clock, 22.0) + 12.0 if clock != "" else 0.0)
	if clock != "": # at the right of the sentence; "!" and brick when little is left
		var beat := _pulse if _your_seat != null and _turn_seats.has(_your_seat) else 1.0
		_text(canvas, Vector2(box.end.x - 14.0, at.y), clock, 22.0 * beat, BRICK if clock.begins_with("!") else INK_WOOD, 1)
	var size := _fit_size(said, 22.0, room, 17.0)
	var lines := _two_lines(said, size, room)
	for i in lines.size():
		_text(canvas, at + Vector2(0, (i - (lines.size() - 1) / 2.0) * size * 1.15), lines[i],
				_fit_size(lines[i], size, room, 13.0), INK_WOOD, -1)


func _draw_buttons(canvas: Node2D) -> void:
	for button in _buttons:
		var rect: Rect2 = button["rect"]
		var down: bool = _pressed == button["id"] or button["held"]
		var style: String = button["style"]
		var ink := INK_WOOD if style in ["stop", "quiet"] else ON_BLOCK
		var face := Wood.block(canvas, rect, PAINT[style], down)
		if button["held"]:
			canvas.draw_rect(face.grow(1.0), CHOICE, false, 3.0)
		var sub: String = button["sub"]
		var centre := face.get_center() - Vector2(0, 0 if sub.is_empty() else 8)
		_text(canvas, centre, button["label"], _fit_size(button["label"], 22.0, rect.size.x - 8.0, 14.0), ink)
		if not sub.is_empty():
			_text(canvas, centre + Vector2(0, 19), sub, _fit_size(sub, 15.0, rect.size.x - 6.0, 13.0), ink)


## The blocks of the sheet, side by side at its foot, from the right: each {id, label, style, sub, held?}. The way
## on is wider than the others, and a block alone does not take the whole paper.
func _row(blocks: Array) -> void:
	var box := _sheet_box()
	var gap := 8.0
	var weights := blocks.map(func(block: Array) -> float: return 1.35 if block[2] == "go" else 1.0)
	var whole: float = weights.reduce(func(sum: float, weight: float) -> float: return sum + weight, 0.0)
	var room := box.size.x - 24.0 - gap * (blocks.size() - 1)
	var one := minf(room / maxf(whole, 1.0), 180.0)
	var high := 58.0 if box.size.y >= 110.0 else 52.0 # 45 px on a 390x433 canvas
	var x := box.end.x - 12.0 - one * whole - gap * (blocks.size() - 1)
	for i in blocks.size():
		var block: Array = blocks[i]
		var width: float = one * weights[i]
		_button(block[0], Rect2(x, box.end.y - high - 8.0, width, high), block[1], block[2], block[3],
				block.size() > 4 and block[4])
		x += width + gap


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
	Wood.slip(_call, rect, -0.07)
	_shout(_call, Vector2.ZERO, _call_text["title"], box["size"], BRICK)
	if not _call_text["sub"].is_empty():
		_text(_call, Vector2(0, box["size"] * 0.62 + 10.0), _call_text["sub"], box["small"], INK_WOOD)


# --- keyboard (DESIGN.md, "Keyboard") ------------------------------------------

## The cards of the hand (and a pile) that a tap would take, in reading order, as [{id: int, rect}]; each game says.
func _key_cards() -> Array:
	return []


## While the table asks something, the block the focus starts on; "" when it asks nothing.
func _key_question() -> String:
	return ""


func _notice_canvas() -> CanvasItem:
	return _over


## The cards, then the blocks. A change of what is offered disarms Enter, so that a second press, or one already on
## its way, cannot take what has just appeared.
func _key_targets() -> Array:
	var targets: Array = []
	var question := ""
	if _can_act():
		targets = _key_cards() + _buttons.map(func(button: Dictionary) -> Dictionary:
			return {"id": button["id"], "rect": button["rect"]})
		question = _key_question()
	var offer := [_seq, question, targets.map(func(target: Dictionary) -> Variant: return target["id"])]
	if offer != _key_offer:
		_key_offer = offer
		_key_armed = false
		_notice = ""
		if not question.is_empty():
			_keyboard._focus = question
	return targets


## Enter is a tap in the middle of the target, with the tap's own guards.
func _key_choose(id: Variant) -> void:
	var targets := _key_targets()
	if not _key_armed:
		_key_armed = _key_question().is_empty() # a question waits for an arrow
		_notify(_over, "Enter de novo confirma" if _key_armed else "Escolha com as setas", 2.0)
		return
	for target: Dictionary in targets:
		if typeof(target["id"]) == typeof(id) and target["id"] == id:
			var at: Vector2 = target["rect"].get_center()
			_cancel_input() # a finger's press does not outlive a key
			_press_at(at)
			_release_at(at, false)
			return


func _unhandled_input(event: InputEvent) -> void:
	var unmarked: bool = not _keyboard.visible
	super(event)
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not _keyboard.visible:
		return
	if key.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		_key_armed = true
	elif unmarked and key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and _key_question().is_empty():
		_key_armed = true # the press that showed the mark: the next one acts
