extends "res://shared/card_table.gd"
## A card table on the wood (README.md): wooden felt, card stock, the sentence and the choices on a paper at your side,
## calls on paper, and the end thrown on the table. A game extends this and keeps only its own rules and layout.

const Wood := preload("res://shared/wood/wood.gd")
const WoodCards := preload("res://shared/wood/cards.gd")
const PAINT := {"go": "violet", "call": "brick", "stop": "tan", "quiet": "tan"} # a button's style to its block
const INK_WOOD := Wood.INK
const PAPER := Wood.PAPER
const ON_BLOCK := Wood.ON_BLOCK
const CHOICE := Wood.CHOICE
const BRICK := Wood.BRICK
const SOFT_INK := Wood.SOFT_INK
const SHEET_STRIP := 46.0 # the sheet with a sentence and no button

var _end_paper := Node2D.new() # the paper thrown over the table when the match ends
var _paper_words := {} # {title, why, ink} written on it; {} while the match goes
var _heavy := FontVariation.new()


func _init() -> void:
	_art.free()
	_art = WoodCards.new()


func _ready() -> void:
	super()
	_bold.base_font = Wood.FACE
	_bold.variation_embolden = 0.0
	_heavy.base_font = Wood.HEAVY
	_end_paper.z_index = 22
	_end_paper.draw.connect(_draw_end_paper)
	add_child(_end_paper)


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


func _put_paper_away() -> void:
	_paper_words = {}
	_end_paper.queue_redraw()


## The canvas changed (a phone turned): the paper of the end is laid again where the new layout has it, at rest.
func _set_visible_area(area: Rect2) -> void:
	super(area)
	if not _paper_words.is_empty():
		_lay_paper()


func _lay_paper() -> void:
	_end_paper.position = _end_at()
	_end_paper.rotation = -0.05
	_end_paper.scale = Vector2.ONE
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
	_paper_words = {"title": _end_words(outcome), "why": ENDED.get(_result.get("reason", ""), ""),
			"ink": CHOICE if moment == "win" else INK_WOOD}
	var at := _end_at()
	_lay_paper()
	_over.queue_redraw()
	if not motion:
		return
	var card := _end_piece()
	if card:
		card.scale = Vector2.ONE * 1.35
		_feedback_tween(card).tween_property(card, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_CUBIC) \
				.set_ease(Tween.EASE_IN)
		for other: Node2D in _end_neighbours(): # they give way to it
			if other != card:
				var aside := signf(other.position.x - card.position.x + 0.5) * 18.0
				_feedback_tween(other).tween_property(other, "position:x", other.position.x + aside, 0.16) \
						.set_delay(0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_end_paper.position = at + Vector2(0, 90)
	_end_paper.scale = Vector2.ONE * 1.25
	var thrown := _feedback_tween(_end_paper).set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	thrown.tween_property(_end_paper, "position", at, 0.36).set_delay(0.16)
	thrown.tween_property(_end_paper, "scale", Vector2.ONE, 0.36).set_delay(0.16)


## The card lies on its back until `after` seconds from now, then turns.
func _turn_over(id: String, after: float) -> void:
	var node: Node2D = _nodes.get(id)
	if node == null:
		return
	node.face_up = -1.0
	var turn := node.create_tween()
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
	var said := "" if not _paper_words.is_empty() else text
	if said.is_empty() and _buttons.is_empty():
		return
	var box := _sheet_rect()
	Wood.slip(canvas, box)
	var at := Vector2(box.position.x + 14.0, box.position.y + (box.size.y / 2.0 if _buttons.is_empty() else 25.0))
	var room := box.size.x - 24.0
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
	var high := 58.0 if box.size.y >= 110.0 else 50.0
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


func _draw_end_paper() -> void:
	if _paper_words.is_empty():
		return
	var room := _design_size().x - 60.0
	var size := _fit_size(_paper_words["title"], 56.0, room, 24.0)
	var why: String = _paper_words["why"]
	var width := _text_width(_paper_words["title"], size) + 44.0
	var high := size * 1.5 + (24.0 if not why.is_empty() else 0.0)
	Wood.slip(_end_paper, Rect2(-width / 2.0, -high / 2.0, width, high))
	_shout(_end_paper, Vector2(0, 0 if why.is_empty() else -12), _paper_words["title"], size, _paper_words["ink"])
	if not why.is_empty():
		_text(_end_paper, Vector2(0, size * 0.6), why, 17.0, INK_WOOD)
