extends Node2D
## Play by keyboard, for every table (DESIGN.md, "Keyboard"). The table says what may be chosen (`_key_targets`) and what
## Enter and Esc do to it (`_key_choose`, `_key_give_up`); this moves the focus among them and marks it. It never chooses
## among empty squares, shows nothing before a key is used and hides again at a tap.

const Palette := preload("res://shared/palette.gd")

const KEYS := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]
const WORDS := "Setas escolhem, Enter joga, Esc desiste"
const WORDS_FOR := 4.0
const SLIDE := 0.12
const AWAY := 4.0 # table units from the target to the brackets

var _table: Node2D # a game_table.gd
var _shown := false # a key was the last thing used
var _told := false # the keys were said in this match
var _why_at := -1 # the step whose reason was said
var _focus: Variant = null # the id of the target in focus
var _from: Variant = null # where the focus was before the last choice, for Esc
var _side := Vector2.ZERO # the size of the focused target
var _slide: Tween


func _init(table: Node2D) -> void:
	_table = table
	visible = false


## True when the key was the keyboard's.
func press(event: InputEventKey) -> bool:
	if not event.pressed or not event.keycode in KEYS:
		return false
	var targets: Array = _table._key_targets()
	if targets.is_empty():
		return false
	_focus = targets[_find(targets, _focus)]["id"] # the offer may have changed since the focus was set
	var confirms := event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	if not _shown:
		if event.keycode == KEY_ESCAPE:
			return false
		# The first key only shows where the focus is: nothing unseen is ever confirmed.
		_shown = true
		sync()
		if not _told:
			_say()
			return true
	elif confirms:
		if not event.echo:
			_from = _focus
			_table._key_choose(_focus)
			sync()
	elif event.keycode == KEY_ESCAPE:
		_table._key_give_up()
		_focus = _from
		sync()
	else:
		_move(targets, event.keycode)
		sync(true)
	_say_why()
	return true


## Left and right go through every target in reading order, so none is out of reach; up and down jump to the nearest
## one that way.
func _move(targets: Array, key: Key) -> void:
	var at := _find(targets, _focus)
	var from: Vector2 = targets[at]["rect"].get_center()
	if key == KEY_LEFT or key == KEY_RIGHT:
		var order: Array = range(targets.size())
		order.sort_custom(func(a: int, b: int) -> bool:
			var first: Vector2 = targets[a]["rect"].get_center()
			var second: Vector2 = targets[b]["rect"].get_center()
			return first.x < second.x if absf(first.y - second.y) < 1.0 else first.y < second.y)
		var step := 1 if key == KEY_RIGHT else -1
		_focus = targets[order[posmod(order.find(at) + step, order.size())]]["id"]
		return
	var way := -1.0 if key == KEY_UP else 1.0
	var best := INF
	for target: Dictionary in targets:
		var away: Vector2 = target["rect"].get_center() - from
		var cost := away.y * way + absf(away.x) * 2.0
		if away.y * way > 1.0 and cost < best:
			best = cost
			_focus = target["id"]


static func _find(targets: Array, id: Variant) -> int:
	for i in targets.size():
		if typeof(targets[i]["id"]) == typeof(id) and targets[i]["id"] == id:
			return i
	return 0


## A tap takes the mark away until the next key.
func dismiss() -> void:
	_shown = false
	visible = false


## Another match says the keys again, at its first key.
func forget() -> void:
	_told = false
	dismiss()


## Puts the mark where the focus is now, or hides it when nothing is offered. Call it whenever the offer may have changed.
func sync(slide := false) -> void:
	var targets: Array = _table._key_targets() if _shown else []
	if targets.is_empty():
		visible = false
		return
	var target: Dictionary = targets[_find(targets, _focus)]
	_focus = target["id"]
	# Over the pieces and the die, under the layer of the table's sentences, which the brackets must not cross. A
	# button (the die, a promotion's pieces) may be drawn on that very layer: the mark goes over it.
	var said: CanvasItem = _table._notice_canvas()
	var button: bool = target["id"] is String
	z_index = said.z_index + (1 if button else -1) if said else 30
	var rect: Rect2 = target["rect"]
	if _slide:
		_slide.kill()
		_slide = null
	if slide and visible and not _table._reduced:
		_slide = create_tween().set_parallel()
		_slide.tween_property(self, "position", rect.get_center(), SLIDE)
		_slide.tween_method(_resize_to, _side, rect.size, SLIDE)
	else:
		position = rect.get_center()
		_resize_to(rect.size)
	visible = true


func _resize_to(side: Vector2) -> void:
	_side = side
	queue_redraw()


func _say() -> void:
	if _told:
		return
	_told = true
	var words: String = _table._key_words()
	_table._notify(_table._notice_canvas(), words if not words.is_empty() else WORDS, WORDS_FOR)


func _say_why() -> void:
	var why: String = _table._key_reason()
	if why.is_empty() or _why_at == _table._seq:
		return
	_why_at = _table._seq
	_table._notify(_table._notice_canvas(), why)


## Four corner brackets: a light stroke over a dark one, so that the pair shows on any square, card or wood.
func _draw() -> void:
	var half := _side / 2.0 + Vector2.ONE * AWAY
	var arm := minf(_side.x, _side.y) / 4.0
	for stroke: Array in [[Palette.INK, 6.0], [Palette.TEXT, 3.0]]:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var at := half * corner
			draw_polyline(PackedVector2Array([at - Vector2(arm * corner.x, 0), at, at - Vector2(0, arm * corner.y)]),
					stroke[0], stroke[1])
