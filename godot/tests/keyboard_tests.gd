extends RefCounted
## From key to intent on the three board tables, and when the keyboard offers nothing.


static func run(root: Node, check: Callable) -> void:
	_checkers(root, check)
	_chess(root, check)
	_ludo(root, check)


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


static func _checkers(root: Node, check: Callable) -> void:
	var board := ".".repeat(64)
	board[18] = "w"
	board[22] = "w"
	var update := {"seq": 1, "animate": false, "events": [], "secret": {"legal": [[18, 25], [18, 27], [22, 29], [22, 31]]},
			"view": {"mode": "brasileira", "white": 0, "black": 1, "board": board, "lastMove": null}}
	var sent: Array = []
	var table := _seated(root, "checkers", sent)
	table.apply_update(update)
	check.call(not table._keyboard.visible, "no mark before a key")
	_key(table, KEY_ENTER)
	check.call(table._keyboard.visible and sent.is_empty() and table._prefix.is_empty(), "the first key only shows where")
	_key(table, KEY_ENTER)
	check.call(table._prefix == [18], "Enter takes the piece: %s" % str(table._prefix))
	_key(table, KEY_ESCAPE)
	check.call(table._prefix.is_empty(), "Esc lets it go")
	_key(table, KEY_ENTER)
	_key(table, KEY_RIGHT)
	_key(table, KEY_ENTER)
	check.call(sent == [{"type": "move", "path": [18, 27]}], "the second square is sent: %s" % str(sent))
	check.call(not table._keyboard.visible, "and nothing is offered while it waits")
	table.queue_free()

	sent = []
	table = _seated(root, "checkers", sent, null)
	table.apply_update(update.merged({"secret": null}, true))
	_key(table, KEY_RIGHT)
	_key(table, KEY_ENTER)
	check.call(not table._keyboard.visible and sent.is_empty(), "a watcher has nothing to focus")
	table.queue_free()

	sent = []
	table = _seated(root, "checkers", sent)
	table.apply_update(update)
	_key(table, KEY_RIGHT)
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": []})
	table.apply_update(update.merged({"seq": 2, "secret": null}, true))
	check.call(not table._keyboard.visible, "the mark goes when the turn passes")
	table.queue_free()


static func _chess(root: Node, check: Callable) -> void:
	var sent: Array = []
	var table := _seated(root, "chess", sent)
	var view := {"mode": "xadrez", "white": 0, "black": 1, "check": null, "last": null, "end": null,
			"captured": {"white": "", "black": ""},
			"board": "........" + ".".repeat(40) + "....P..." + "......N."}
	table.apply_update({"seq": 1, "animate": false, "events": [], "view": view,
			"secret": {"legal": ["e2e3", "e2e4", "g1f3"]}})
	_key(table, KEY_ENTER)
	_key(table, KEY_ENTER)
	_key(table, KEY_ESCAPE)
	check.call(table._selected == -1, "Esc lets the piece go")
	_key(table, KEY_ENTER)
	_key(table, KEY_RIGHT) # from e3 round to e4
	_key(table, KEY_ENTER)
	check.call(sent == [{"type": "move", "move": "e2e4"}], "piece, then square: %s" % str(sent))

	view["board"] = "........" + "....P..." + ".".repeat(48)
	table.apply_update({"seq": 2, "animate": false, "events": [], "view": view,
			"secret": {"legal": ["e7e8q", "e7e8r", "e7e8b", "e7e8n"]}})
	_key(table, KEY_ENTER) # the piece
	_key(table, KEY_ENTER) # its square
	for i in 3:
		_key(table, KEY_RIGHT)
	_key(table, KEY_SPACE)
	check.call(sent.back() == {"type": "move", "move": "e7e8n"}, "the promotion is chosen too: %s" % str(sent))
	table.queue_free()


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
	table.queue_free()
