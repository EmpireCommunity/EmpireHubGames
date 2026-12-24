extends "res://shared/game_table.gd"
## What the card tables share: the felt, the cards and how they move, the seats around the table, the buttons,
## the big call in the middle and the queue of moments of an update. It knows no rule.

const Cards := preload("res://shared/cards.gd")
const CardView := preload("res://shared/card_view.gd")
const Baked := preload("res://baked.gd")

# The hub's purple night with gold.
const FELT := Color("241a40")
const FELT_LIGHT := Color("33265a")
const FELT_DEEP := Color("150f26")
const GOLD := Color("d4af37")
const GOLD_SOFT := Color("f0d77a")
const TEXT := Palette.TEXT
const MUTED := Color("c9bedd")
const INK := Palette.INK
const TURN := Palette.TURN
const PANEL := Color("14101c", 0.86)
const RAISED_FILL := Color("2a2042")
const VIOLET := Color("5b3e96")
const DANGER := Color("b3202e")

const NAME_STEP := 17.0 # between the two lines of a name
const MOVE := 0.24
const DEAL_STEP := 0.06 # between two cards leaving the deck

var _art: Node = Cards.new()
var _felt: Node2D
var _under := Node2D.new()
var _cards_root := Node2D.new()
var _over := Node2D.new()
var _call := Node2D.new() # the big call, scaled about its own centre
var _nodes := {} # id -> CardView
var _motion := {} # id -> Tween
var _buttons: Array[Dictionary] = [] # {id, rect, label, sub, style, held}
var _pressed := ""
var _call_text := {} # {title, sub, color, size}
var _call_tween: Tween
var _visible := Rect2()
var _light := _felt_light()
var _quiet := false # the end effect is saying how it ended, so the pill does not


func _ready() -> void:
	var painter := Node2D.new()
	var holder := Node2D.new()
	add_child(holder)
	holder.add_child(painter)
	painter.draw.connect(_draw_felt.bind(painter))
	_felt = Baked.new(painter)
	holder.add_child(_felt)
	add_child(_art)
	for layer: Node2D in [_under, _cards_root, _over, _call]:
		add_child(layer)
	_over.z_index = 10 # cards are stacked by z_index: words and buttons stay above them all
	_call.z_index = 20
	_under.draw.connect(func() -> void: _draw_under(_under))
	_over.draw.connect(func() -> void: _draw_over(_over))
	_call.draw.connect(_draw_call)
	super()


## What each game draws under the cards and over them.
func _draw_under(_canvas: Node2D) -> void:
	pass


func _draw_over(_canvas: Node2D) -> void:
	pass


## A button of this table was tapped.
func _on_button(_id: String) -> void:
	pass


## Which composition fits this canvas: "wide", "tall", or "square" for a frame that is neither, such as the hub's
## on a short landscape window, where a wide table would be drawn at half size.
func _shape() -> String:
	var canvas := get_viewport_rect().size
	var aspect := canvas.x / maxf(canvas.y, 1.0)
	if aspect >= 1.3:
		return "wide"
	return "square" if aspect > 0.8 else "tall"


## The middle of the playing area, where the felt is lit.
func _heart() -> Vector2:
	return _design_size() / 2.0


func _set_visible_area(area: Rect2) -> void:
	_visible = area
	_hide_call() # it stands where the old composition had it
	for layer: Node2D in [_under, _cards_root, _over]:
		layer.position = Vector2.ZERO # a jolt cut short by the new size
	_felt.fit(area, scale.x)
	if _art.fit(scale.x):
		for node: Node2D in _nodes.values():
			node.queue_redraw()


func _draw_felt(canvas: Node2D) -> void:
	canvas.draw_rect(_visible.grow(2.0), FELT_DEEP)
	var design := _design_size()
	var heart := _heart()
	# A pool of light on the cloth.
	var radii := Vector2(design.x * 0.78, design.y * 0.6)
	canvas.draw_texture_rect(_light, Rect2(heart - radii, radii * 2.0), false)
	var rail := Rect2(Vector2.ZERO, design).grow(-3.0)
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = Color(GOLD, 0.5)
	box.set_border_width_all(2)
	box.set_corner_radius_all(18)
	canvas.draw_style_box(box, rail)
	Cards.crown(canvas, heart, design.y * 0.2, Color(GOLD, 0.07))


static func _felt_light() -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0.3, 1.0])
	texture.gradient.colors = PackedColorArray([FELT_LIGHT, FELT_DEEP])
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


# --- seats --------------------------------------------------------------------

## The seats in playing order from this person's (or from the first, for a spectator).
func _order_of(seats: Array) -> Array:
	var at := seats.find(_match_seat) if _match_seat != null else -1
	return seats if at <= 0 else seats.slice(at) + seats.slice(0, at)


## Where around the table a seat sits: "bottom", "right", "top" or "left". The next to play is on the right.
func _side_of(seat: int, seats: Array) -> String:
	var order := _order_of(seats)
	var at := order.find(seat)
	if at <= 0:
		return "bottom"
	var places: Array = {2: ["top"], 3: ["right", "left"], 4: ["right", "top", "left"]}.get(order.size(), ["top"])
	return places[mini(at - 1, places.size() - 1)]


## Names are user input: drawn as plain text, on one line, shortened to the width.
func _name_of(seat: int, size: float, width: float, you := "Você") -> String:
	if _is_you(seat):
		return you
	var shown: String = _names.get(seat, "Cadeira %d" % (seat + 1))
	shown = shown.replace("\n", " ")
	var whole := shown.length() <= 32
	shown = shown.left(32)
	if whole and _text_width(shown, size) <= width:
		return shown
	while shown.length() > 1 and _text_width(shown + "…", size) > width:
		shown = shown.left(shown.length() - 1)
	return shown + "…"


## A name for a narrow plate: on one line or two, broken at a space rather than inside a word.
func _name_lines(seat: int, size: float, width: float) -> PackedStringArray:
	var whole := _name_of(seat, size, INF)
	if _text_width(whole, size) <= width:
		return PackedStringArray([whole])
	if not whole.contains(" "): # one word is cut with an ellipsis, never broken in two
		return PackedStringArray([_name_of(seat, size, width)])
	var cut := whole.length()
	while cut > 1 and _text_width(whole.left(cut), size) > width:
		cut -= 1
	var space := whole.rfind(" ", cut)
	# After a very short first word, only when the rest then fits.
	if space >= 3 or space > 0 and _text_width(whole.substr(space + 1), size) <= width:
		cut = space
	var rest := whole.substr(cut).strip_edges()
	if _text_width(rest, size) > width:
		while rest.length() > 1 and _text_width(rest + "…", size) > width:
			rest = rest.left(rest.length() - 1)
		rest += "…"
	return PackedStringArray([whole.left(cut).strip_edges(), rest])


func _connected(seat: int) -> bool:
	return _seats.get(seat, {}).get("connected", true)


# --- words on the table -------------------------------------------------------

## The largest size, from `size` down to `least`, at which the text is no wider than `room`.
func _fit_size(text: String, size: float, room: float, least: float) -> float:
	while size > least and _text_width(text, size) > room:
		size -= 1.0
	return size


func _tag(canvas: CanvasItem, at: Vector2, text: String, fill: Color, ink: Color, size := 16.0) -> void:
	var width := _text_width(text, size) + 18.0
	_panel(canvas, Rect2(at - Vector2(width / 2.0, size * 0.75), Vector2(width, size * 1.5)), fill)
	_text(canvas, at, text, size, ink)


## The mark of a manilha.
func _star(canvas: CanvasItem, at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var reach := radius if i % 2 == 0 else radius * 0.48
		points.append(at + Vector2(0, -reach).rotated(TAU * i / 10.0))
	canvas.draw_colored_polygon(points, GOLD)
	points.append(points[0])
	canvas.draw_polyline(points, INK, 2.0, true)


# --- the turn and the end -----------------------------------------------------

## The manilha's star, inside the top right corner of its card: past the edge it ran into pills and plates.
func _star_on(canvas: CanvasItem, node: Node2D, radius: float) -> void:
	var half := CardView.size_of(node.width) / 2.0
	_star(canvas, node.position + Vector2(half.x - radius - 2.0, radius + 2.0 - half.y), radius)


## Where each seat sits, for the end effect to open there; each game overrides it.
func _seat_spot(_seat: int) -> Vector2:
	return _heart()


func _winner_spot(seat: int) -> Vector2:
	return _heart() if seat < 0 else _seat_spot(seat)


func before_update(message: Dictionary) -> void:
	super(message)
	_quiet = false


## The end waits for the last card to rest, so that the card that decided it is there to hop. It is said once: the
## pill stays silent while the effect runs, and keeps the line after it.
func _play_end() -> void:
	if _replayed:
		return
	_quiet = true
	_over.queue_redraw()
	_later(maxf(0.0, (_rest_at - Time.get_ticks_msec()) / 1000.0), _tell_end)


func _tell_end() -> void:
	super._play_end()
	_later(Effects.LIFE["win"] + _end_pause(), _speak)


func _speak() -> void:
	_quiet = false
	_over.queue_redraw()


## Just above a hand of cards this wide, centred at `hand`: where the turn's line opens.
static func _above(hand: Vector2, width: float) -> Vector2:
	return hand - Vector2(0, CardView.size_of(width).y / 2.0 + 10.0)


## This person's outcome in the match that ended, "" while only watching.
func _outcome() -> String:
	for entry: Dictionary in _result.get("seats", []):
		if _match_seat != null and int(entry["seat"]) == _match_seat:
			return entry["outcome"]
	return ""


## The seats that won the match shown; two in a pair.
func _winners() -> Array:
	return _result.get("seats", []).filter(func(entry: Dictionary) -> bool: return entry["outcome"] == "win") \
			.map(func(entry: Dictionary) -> int: return int(entry["seat"]))


## The line that stays on the table after the end effect: its words, after what ended the match.
func _end_line() -> String:
	if _result.is_empty():
		return "Fim da partida"
	var why: String = ENDED.get(_result.get("reason", ""), "")
	var words := _end_words(_outcome())
	return words if why.is_empty() else "%s. %s" % [why, words]


# --- words on the table, continued --------------------------------------------

## The sentence that says whose turn it is and what is asked; yellow when it is this person's to act, gold
## when it says they won.
func _status_pill(canvas: CanvasItem, at: Vector2, text: String, mine: bool, won := false) -> void:
	if text.is_empty() or _quiet:
		return
	var room: float = _design_size().x - 20.0
	var size := _fit_size(text, 19.0, room - 24.0, 16.0)
	var width := minf(room, _text_width(text, size) + 30.0)
	_panel(canvas, Rect2(at - Vector2(width / 2.0, 16), Vector2(width, 32)), GOLD if won else TURN if mine else PANEL)
	_text(canvas, at, text, size, INK if mine or won else TEXT)


# --- cards --------------------------------------------------------------------

## The ids of the cards that are not on their way somewhere.
func _at_rest() -> Array:
	return _nodes.keys().filter(func(id: String) -> bool:
		return not _motion.has(id) or not _motion[id].is_valid() or not _motion[id].is_running())

## goals: id -> {card, position, width, rotation, ring, dim, lift, z, delay}. What is not in goals goes away. A
## card that is new flies in from `from[id]` when it is there, `delay` seconds from now.
func _place(goals: Dictionary, motion: bool, from: Dictionary = {}) -> void:
	for id: String in _nodes.keys():
		if not goals.has(id):
			_drop(id)
	for id: String in goals:
		var goal: Dictionary = goals[id]
		var node: Node2D = _nodes.get(id)
		var fresh := node == null
		if fresh:
			node = CardView.new(_art)
			_cards_root.add_child(node)
			_nodes[id] = node
		node.card = goal["card"]
		node.width = goal["width"]
		node.ring = goal.get("ring", Color.TRANSPARENT)
		node.dim = goal.get("dim", false)
		node.z_index = goal.get("z", 0)
		var angle: float = goal.get("rotation", 0.0)
		var lift: float = goal.get("lift", 0.0)
		if fresh:
			var start: Variant = from.get(id) if motion else null
			node.position = goal["position"] if start == null else start
			node.rotation = angle
			node.scale = Vector2.ONE if start == null else Vector2.ONE * 0.6
			node.lift = lift
			if start == null:
				continue
		elif motion and _motion.has(id) and _motion[id].is_valid():
			_motion[id].kill()
		var wait: float = goal.get("delay", 0.0) if fresh else 0.0
		if motion and (not node.position.is_equal_approx(goal["position"]) or not node.scale.is_equal_approx(Vector2.ONE)
				or not is_equal_approx(node.rotation, angle) or not is_equal_approx(node.lift, lift)):
			var tween := node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(node, "position", goal["position"], MOVE).set_delay(wait)
			tween.tween_property(node, "rotation", angle, MOVE).set_delay(wait)
			tween.tween_property(node, "scale", Vector2.ONE, MOVE).set_delay(wait)
			tween.tween_property(node, "lift", lift, MOVE).set_delay(wait)
			# Marks over a card are drawn once it rests (`_at_rest`), so look again when it does.
			tween.finished.connect(_over.queue_redraw)
			_motion[id] = tween
		else:
			if _motion.has(id):
				_motion[id].kill()
				_motion.erase(id)
			node.position = goal["position"]
			node.rotation = angle
			node.scale = Vector2.ONE
			node.lift = lift


func _drop(id: String) -> void:
	if _motion.has(id):
		_motion[id].kill()
		_motion.erase(id)
	_nodes[id].queue_free()
	_nodes.erase(id)


## Cards leaving the table towards a point: they fly there, shrink and are gone.
func _sweep(ids: Array, to: Vector2, motion: bool) -> void:
	for id: String in ids:
		if not _nodes.has(id):
			continue
		var node: Node2D = _nodes[id]
		if _motion.has(id):
			_motion[id].kill()
			_motion.erase(id)
		_nodes.erase(id)
		if not motion:
			node.queue_free()
			continue
		var tween := node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(node, "position", to, MOVE)
		tween.tween_property(node, "scale", Vector2.ONE * 0.4, MOVE)
		tween.tween_property(node, "modulate:a", 0.0, MOVE)
		tween.chain().tween_callback(node.queue_free)


func _clear_cards() -> void:
	for id: String in _nodes.keys():
		_drop(id)


## Without this a long evening keeps a texture for every card and size ever shown.
func _drop_unused_art() -> void:
	var shown := {}
	for node: Node2D in _cards_root.get_children():
		shown[node.art_key] = true
		shown["%s %.1f" % [node.card, node.width]] = true
	_art.keep(shown)


## A card that only crosses the table, `delay` from now, and is gone when it lands.
func _fly(card: String, from: Vector2, to: Vector2, width: float, delay := 0.0) -> void:
	var node := CardView.new(_art)
	node.card = card
	node.width = width
	node.position = from
	node.visible = false
	_over.add_child(node)
	var tween := node.create_tween()
	tween.tween_interval(maxf(delay, 0.001))
	tween.tween_callback(node.show)
	tween.tween_property(node, "position", to, MOVE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(node, "scale", Vector2.ONE * 0.6, MOVE)
	tween.tween_callback(node.queue_free)


# --- moments ------------------------------------------------------------------

## Runs an action this long after now, unless a newer update has arrived by then.
func _later(delay: float, action: Callable) -> void:
	if delay <= 0.0:
		action.call()
		return
	get_tree().create_timer(delay).timeout.connect(_run_moment.bind(_settle_round, action))


func _run_moment(round_id: int, action: Callable) -> void:
	if round_id == _settle_round:
		action.call()


## The big words in the middle of the table: the call of a raise, the points of a hand.
func _show_call(title: String, sub: String, color: Color, at: Vector2, size: float, motion: bool) -> void:
	_call_text = {"title": title, "sub": sub, "color": color, "size": size}
	if _call_tween:
		_call_tween.kill()
		_call_tween = null
	_call.position = at
	_call.scale = Vector2.ONE
	_call.modulate.a = 1.0
	_call.queue_redraw()
	_under.queue_redraw()
	if motion:
		_call.scale = Vector2.ONE * 2.2
		_call.modulate.a = 0.0
		_call_tween = _call.create_tween().set_parallel()
		_call_tween.tween_property(_call, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_call_tween.tween_property(_call, "modulate:a", 1.0, 0.1)


func _hide_call() -> void:
	if _call_tween:
		_call_tween.kill()
		_call_tween = null
	_call_text = {}
	_call.queue_redraw()
	_under.queue_redraw()


## Whether the call on the table lies over this place: what is there is left out while it does.
func _under_call(box: Rect2) -> bool:
	if _call_text.is_empty():
		return false
	var rect: Rect2 = _call_box()["rect"]
	return Rect2(_call.position + rect.position, rect.size).intersects(box)


## The words of the call as drawn: {rect, size, small}, the rect about the call's own position.
func _call_box() -> Dictionary:
	var title: String = _call_text["title"]
	var sub: String = _call_text["sub"]
	var room := _design_size().x - 48.0
	var size := _fit_size(title, _call_text["size"], room, 24.0)
	var small := _fit_size(sub, 20.0, room, 14.0)
	var width := minf(_design_size().x - 24.0, maxf(_text_width(title, size), _text_width(sub, small)) + 48.0)
	var height := size * 1.3 + (42.0 if not sub.is_empty() else 0.0)
	return {"rect": Rect2(-width / 2.0, -size * 0.65, width, height), "size": size, "small": small}


func _draw_call() -> void:
	if _call_text.is_empty():
		return
	var box := _call_box()
	var rect: Rect2 = box["rect"]
	var size: float = box["size"]
	var small: float = box["small"]
	var title: String = _call_text["title"]
	var sub: String = _call_text["sub"]
	_panel(_call, rect, Color(INK, 0.94), _call_text["color"], 4)
	# A dark edge behind the letters, so that they read on anything.
	for offset: Vector2 in [Vector2(0, 5), Vector2(3, 3), Vector2(-3, 3)]:
		_text(_call, offset, title, size, Color(0, 0, 0, 0.55))
	_text(_call, Vector2.ZERO, title, size, _call_text["color"])
	if not sub.is_empty():
		_text(_call, Vector2(0, size * 0.6 + 18.0), sub, small, TEXT)


## The table jolts, as under a fist.
func _jolt() -> void:
	for layer: Node2D in [_under, _cards_root, _over]:
		var tween := _feedback_tween(layer)
		for offset: Vector2 in [Vector2(0, 7), Vector2(-5, -4), Vector2(4, 3), Vector2(-2, -1), Vector2.ZERO]:
			tween.tween_property(layer, "position", offset, 0.035)


# --- buttons ------------------------------------------------------------------

## style: "go" (gold), "call" (red and gold), "quiet" (violet), "stop" (outline), or "colour0".."colour3", a
## colour of the discard game with its symbol beside the label.
func _button(id: String, rect: Rect2, label: String, style: String, sub := "", held := false) -> void:
	_buttons.append({"id": id, "rect": rect, "label": label, "style": style, "sub": sub, "held": held})


func _draw_buttons(canvas: Node2D) -> void:
	for button in _buttons:
		var rect: Rect2 = button["rect"]
		var down: bool = _pressed == button["id"] or button["held"]
		var style: String = button["style"]
		var colour := style.substr(6).to_int() if style.begins_with("colour") else -1
		var fill: Color = Cards.COLOURS[colour] if colour >= 0 else \
				{"go": TURN, "call": DANGER, "quiet": VIOLET, "stop": RAISED_FILL}[style]
		var ink: Color = INK if style == "go" or colour == 2 else TEXT
		var edge: Color = TEXT if colour >= 0 else \
				{"go": Color("fff0a8"), "call": GOLD_SOFT, "quiet": Color("8b6bcb"), "stop": Color("7f6cac")}[style]
		var face := Rect2(rect.position + Vector2(0, 3 if down else 0), rect.size - Vector2(0, 4))
		_panel(canvas, Rect2(rect.position + Vector2(0, 4), rect.size - Vector2(0, 4)), fill.darkened(0.45))
		_panel(canvas, face, fill, edge, 3 if button["held"] else 2)
		var room := rect.size.x - (48.0 if colour >= 0 else 10.0)
		var size := _fit_size(button["label"], 22.0 if rect.size.x >= 150.0 else 19.0, room, 14.0)
		var lift := 0.0 if button["sub"].is_empty() else 9.0
		var centre := face.get_center()
		if colour >= 0:
			Cards.colour_symbol(canvas, colour, Vector2(face.position.x + 30, centre.y), 34.0, ink, fill)
			centre.x += 18.0
		_text(canvas, centre - Vector2(0, lift), button["label"], size, ink)
		if not button["sub"].is_empty():
			_text(canvas, face.get_center() + Vector2(0, 13), button["sub"],
					_fit_size(button["sub"], 16.0, rect.size.x - 10.0, 12.0), ink)


func _button_at(at: Vector2) -> String:
	for button in _buttons:
		if button["rect"].has_point(at):
			return button["id"]
	return ""


func _press_at(at: Vector2) -> void:
	_pressed = _button_at(at)
	if not _pressed.is_empty():
		_over.queue_redraw()


func _release_at(at: Vector2, canceled: bool) -> void:
	var id := _pressed
	_pressed = ""
	if id.is_empty():
		return
	_over.queue_redraw()
	if not canceled and not id.is_empty() and _button_at(at) == id:
		_on_button(id)


func _cancel_input() -> void:
	_pressed = ""
