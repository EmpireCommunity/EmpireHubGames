extends RefCounted
## From key to intent on the ludo table, and when the keyboard offers nothing. The other tables have no keys yet.

const Pawn := preload("res://ludo/pawn.gd")


static func run(root: Node, check: Callable) -> void:
	_ludo(root, check)
	_nothing_to_focus(root, check)


static func _key(table: Node2D, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	table._unhandled_input(event)


## A table of the game with this person to play, and what it sends.
static func _seated(root: Node, scene: String, sent: Array, seat: Variant = 0) -> Node2D:
	var table: Node2D = load("res://%s/%s.tscn" % [scene, scene]).instantiate()
	root.add_child(table)
	table.intent.connect(func(_seq: int, move: Dictionary) -> void: sent.append(move))
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	table.apply_table({"yourSeat": seat, "turnSeats": [0], "turnMsLeft": 9000, "seats": [
			{"seat": 0, "name": "Ana", "connected": true}, {"seat": 1, "name": "Bia", "connected": true}]})
	return table


static func _ludo(root: Node, check: Callable) -> void:
	var sent: Array = []
	var table := _seated(root, "ludo", sent)
	var view := {"mode": "ludo", "turn": 0, "phase": "roll", "die": null, "players": [
			{"seat": 0, "colour": 0, "pawns": [2, 9, -1, -1], "out": false},
			{"seat": 1, "colour": 2, "pawns": [-1, -1, -1, -1], "out": false}]}
	table.apply_update({"seq": 1, "animate": false, "events": [], "view": view,
			"secret": {"legal": {"roll": true, "pawns": []}}})
	_key(table, KEY_ENTER)
	_key(table, KEY_ENTER)
	check.call(sent == [{"type": "roll"}], "Enter rolls the die: %s" % str(sent))
	view.merge({"phase": "move", "die": 3}, true)
	table.apply_update({"seq": 2, "animate": false, "events": [], "view": view,
			"secret": {"legal": {"roll": false, "pawns": [0, 1]}}})
	var first: Variant = table._key_targets()[0]["id"]
	_key(table, KEY_RIGHT)
	_key(table, KEY_ENTER)
	check.call(sent.back()["type"] == "move" and sent.back()["pawn"] != first, "the other pawn is moved: %s" % str(sent))
	# The mark takes in the whole pawn, foot and head, whatever the set.
	table.apply_update({"seq": 3, "animate": false, "events": [], "view": view,
			"secret": {"legal": {"roll": false, "pawns": [0, 1]}}})
	for id: String in Pawn.SETS:
		Pawn.use(id)
		var place: Dictionary = table._layout()["pawns"]["0:0"]
		var marked: Rect2 = table._key_targets().filter(func(target: Dictionary) -> bool: return target["id"] == 0)[0]["rect"]
		check.call(marked.has_point(place["at"]) and marked.has_point(place["at"] - Vector2(0, place["radius"] * Pawn.head())),
				"set %s is marked whole: %s" % [id, marked])
	# A set chosen while the mark shows resizes it.
	Pawn.use(Pawn.DEFAULT)
	_key(table, KEY_RIGHT)
	var tall: float = table._keyboard._side.y
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0, "pieces": {"ludo": "5"}})
	check.call(table._keyboard._side.y < tall, "the mark follows a flat piece: %s then %s" % [tall, table._keyboard._side.y])
	Pawn.use(Pawn.DEFAULT)
	table.queue_free()


## A watcher has nothing to focus, the mark goes when the turn passes, and the other tables take no key.
static func _nothing_to_focus(root: Node, check: Callable) -> void:
	var view := {"mode": "ludo", "turn": 0, "phase": "roll", "die": null, "players": [
			{"seat": 0, "colour": 0, "pawns": [2, -1, -1, -1], "out": false},
			{"seat": 1, "colour": 2, "pawns": [-1, -1, -1, -1], "out": false}]}
	var update := {"seq": 1, "animate": false, "events": [], "view": view,
			"secret": {"legal": {"roll": true, "pawns": []}}}
	var sent: Array = []
	var table := _seated(root, "ludo", sent, null)
	table.apply_update(update.merged({"secret": null}, true))
	_key(table, KEY_RIGHT)
	_key(table, KEY_ENTER)
	check.call(not table._keyboard.visible and sent.is_empty(), "a watcher has nothing to focus")
	table.queue_free()

	table = _seated(root, "ludo", sent)
	table.apply_update(update)
	check.call(not table._keyboard.visible, "no mark before a key")
	_key(table, KEY_ENTER)
	check.call(table._keyboard.visible and sent.is_empty(), "the first key only shows where")
	# A finger does as before: the tap takes the mark away and still rolls.
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = table._metrics["die"] * table.scale.x + table.position
	table._unhandled_input(tap)
	check.call(not table._keyboard.visible and sent == [{"type": "roll"}], "a tap rolls without the mark: %s" % str(sent))
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": []})
	table.apply_update(update.merged({"seq": 2, "secret": null}, true))
	check.call(not table._keyboard.visible, "the mark goes when the turn passes")
	table.queue_free()

	sent = []
	table = _seated(root, "checkers", sent)
	var board := ".".repeat(64)
	board[18] = "w"
	table.apply_update({"seq": 1, "animate": false, "events": [], "secret": {"legal": [[18, 25], [18, 27]]},
			"view": {"mode": "brasileira", "white": 0, "black": 1, "board": board, "lastMove": null}})
	_key(table, KEY_ENTER)
	_key(table, KEY_ENTER)
	check.call(not table._keyboard.visible and sent.is_empty(), "checkers takes no key yet")
	table.queue_free()
