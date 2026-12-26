extends RefCounted
## From key to intent on the three board tables, and when the keyboard offers nothing.

const Pawn := preload("res://ludo/pawn.gd")


static func run(root: Node, check: Callable) -> void:
	_ludo(root, check)
	_checkers(root, check)
	_chess(root, check)
	_domino(root, check)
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


## A watcher has nothing to focus, and the mark goes when the turn passes.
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


static func _checkers(root: Node, check: Callable) -> void:
	var board := ".".repeat(64)
	for square: int in [0, 18, 22]:
		board[square] = "w"
	var update := {"seq": 1, "animate": false, "events": [], "secret": {"legal": [[18, 25], [18, 27], [22, 29]]},
			"view": {"mode": "brasileira", "white": 0, "black": 1, "board": board, "lastMove": null}}
	var sent: Array = []
	var table := _seated(root, "checkers", sent)
	table.apply_update(update)
	table._notice = "" # the greeting of a new board
	_key(table, KEY_ENTER)
	check.call(table._keyboard.visible and table._prefix.is_empty() and table._notice.begins_with("Setas"),
			"the first key shows where and says the keys: %s" % table._notice)
	_key(table, KEY_ENTER)
	check.call(table._prefix == [18], "Enter takes the piece: %s" % str(table._prefix))
	check.call(table._keyboard.z_index < table._overlay.z_index, "a sentence on the table lies over the mark")
	_key(table, KEY_ESCAPE)
	check.call(table._prefix.is_empty(), "Esc lets it go")
	_key(table, KEY_ENTER)
	_key(table, KEY_RIGHT)
	_key(table, KEY_ENTER)
	check.call(sent == [{"type": "move", "path": [18, 27]}], "the second square is sent: %s" % str(sent))

	# A finger holds a piece while a key lets the choice go: its release moves nothing.
	sent.clear()
	table.apply_update(update.merged({"seq": 2}, true))
	table._press_at(table._center(18))
	table._drag_to(table._center(29))
	_key(table, KEY_ESCAPE)
	table._release_at(table._center(29), false)
	check.call(sent.is_empty() and table._press.is_empty(), "no other piece moves on release: %s" % str(sent))

	# Another match says the keys again, to a person who never touched the screen.
	table.apply_result({"result": {"reason": "normal",
			"seats": [{"seat": 0, "outcome": "win"}, {"seat": 1, "outcome": "loss"}]}})
	table.apply_update(update.merged({"seq": 3}, true))
	table._notice = ""
	_key(table, KEY_RIGHT)
	check.call(table._notice.begins_with("Setas"), "the keys are said again: %s" % table._notice)

	# A capture of two, one step at a time, by the only piece that may: chosen for the person already.
	board = ".".repeat(64)
	for square: int in [0, 18]:
		board[square] = "w"
	for square: int in [27, 45]:
		board[square] = "b"
	sent.clear()
	table.apply_update(update.merged({"seq": 4, "secret": {"legal": [[18, 36, 54]]},
			"view": {"mode": "brasileira", "white": 0, "black": 1, "board": board, "lastMove": null}}, true))
	table._notice = ""
	_key(table, KEY_RIGHT)
	check.call(table._notice == "Capturar 2 peças é obrigatório", "a key is told why too: %s" % table._notice)
	table._notice = ""
	_key(table, KEY_RIGHT)
	check.call(table._notice == "", "once a step: %s" % table._notice)
	_key(table, KEY_ENTER)
	check.call(table._prefix == [18, 36] and sent.is_empty(), "the first landing: %s" % str(table._prefix))
	_key(table, KEY_ENTER)
	check.call(sent == [{"type": "move", "path": [18, 36, 54]}], "the second sends both: %s" % str(sent))
	table.queue_free()


static func _chess_update(seq: int, rows: String, legal: Array, check: Variant = null) -> Dictionary:
	return {"seq": seq, "animate": false, "events": [], "secret": {"legal": legal}, "view": {"mode": "xadrez",
			"white": 0, "black": 1, "check": check, "last": null, "end": null,
			"captured": {"white": "", "black": ""}, "board": rows}}


static func _chess(root: Node, check: Callable) -> void:
	var sent: Array = []
	var table := _seated(root, "chess", sent)
	var empty := "........"
	table.apply_update(_chess_update(1, empty.repeat(6) + "....P..." + "......N.", ["e2e3", "e2e4", "g1f3"]))
	_key(table, KEY_ENTER)
	_key(table, KEY_ENTER)
	_key(table, KEY_ESCAPE)
	check.call(table._selected == -1, "Esc lets the piece go")
	_key(table, KEY_ENTER)
	_key(table, KEY_RIGHT) # from e3 round to e4
	_key(table, KEY_ENTER)
	check.call(sent == [{"type": "move", "move": "e2e4"}], "piece, then square: %s" % str(sent))

	# A promotion: the four pieces are offered, and the mark lies over their panel.
	table.apply_update(_chess_update(2, empty + "....P..." + empty.repeat(6), ["e7e8q", "e7e8r", "e7e8b", "e7e8n"]))
	_key(table, KEY_ENTER) # the piece
	_key(table, KEY_ENTER) # its square
	check.call(table._keyboard.z_index > table._overlay.z_index, "the mark is over the promotion panel")
	for i in 3:
		_key(table, KEY_RIGHT)
	_key(table, KEY_SPACE)
	check.call(sent.back() == {"type": "move", "move": "e7e8n"}, "the promotion is chosen: %s" % str(sent))

	# Castling is the king's move two squares over, among its squares.
	table.apply_update(_chess_update(3, empty.repeat(7) + "....K..R", ["e1d1", "e1g1"]))
	_key(table, KEY_ENTER)
	_key(table, KEY_RIGHT) # d1, then g1
	_key(table, KEY_ENTER)
	check.call(sent.back() == {"type": "move", "move": "e1g1"}, "the king castles: %s" % str(sent))

	# In check a key is told why the other pieces are passed by; a finger's press does not outlive Esc.
	sent.clear()
	table.apply_update(_chess_update(4, "....r..k" + empty.repeat(5) + "........" + "R...K...", ["e1d1", "e1f1"],
			"e1"))
	table._notice = ""
	_key(table, KEY_RIGHT)
	check.call(table._notice == "Seu rei está em xeque", "said to a key too: %s" % table._notice)
	table._press_at(table._center(4))
	table._drag_to(table._center(5))
	_key(table, KEY_ESCAPE)
	table._release_at(table._center(5), false)
	check.call(sent.is_empty() and table._press.is_empty(), "the release after Esc moves nothing: %s" % str(sent))
	table.queue_free()


static func _domino_update(seq: int, hand: Array, chain: Array, legal: Array, boneyard := 3) -> Dictionary:
	return {"v": 1, "type": "update", "seq": seq, "events": [], "animate": false,
			"view": {"mode": "draw", "round": 1, "chain": chain, "boneyard": boneyard, "teams": [],
					"players": [{"seat": 0, "tiles": hand.size(), "out": false}, {"seat": 1, "tiles": 7, "out": false}]},
			"secret": {"seq": seq, "view": {"hand": hand}, "legal": legal}}


static func _domino(root: Node, check: Callable) -> void:
	var sent: Array = []
	var table := _seated(root, "domino", sent)
	var ids := func() -> Array:
		return table._key_targets().map(func(target: Dictionary) -> int: return target["id"])
	var hand := [[6, 1], [6, 2], [3, 3]]
	var legal := [{"type": "play", "tile": [6, 1], "end": "left"}, {"type": "play", "tile": [6, 1], "end": "right"},
			{"type": "play", "tile": [6, 2], "end": "left"}]
	table.apply_update(_domino_update(1, hand, [[6, 6]], legal))
	var both: int = table.Model.key([6, 1])
	var one: int = table.Model.key([6, 2])
	check.call(ids.call() == [both, one], "only the tiles that have a play: %s" % str(ids.call()))

	# A tile that fits both ends: chosen, then an end; Esc lets it go, a held key does nothing.
	_key(table, KEY_ENTER)
	_key(table, KEY_ENTER)
	check.call(ids.call() == [both, one, table.KEY_LEFT_END, table.KEY_RIGHT_END] and sent.is_empty(),
			"the two ends are offered, nothing is sent: %s %s" % [ids.call(), sent])
	_key(table, KEY_UP)
	_key(table, KEY_ESCAPE)
	check.call(table._selected == -1 and table._keyboard.visible and table._keyboard._focus == both,
			"Esc keeps the mark on the tile: %s %s" % [table._selected, table._keyboard._focus])
	for end: int in [table.KEY_LEFT_END, table.KEY_RIGHT_END]:
		sent.clear()
		table.apply_update(_domino_update(2 - end, hand, [[6, 6]], legal))
		table._keyboard._shown = true
		table._keyboard._focus = both
		_key(table, KEY_ENTER)
		table._keyboard._focus = end
		var held := InputEventKey.new()
		held.keycode = KEY_ENTER
		held.pressed = true
		held.echo = true
		table._unhandled_input(held)
		_key(table, KEY_ENTER)
		_key(table, KEY_ENTER)
		var side := "left" if end == table.KEY_LEFT_END else "right"
		check.call(sent == [{"type": "play", "tile": [6, 1], "end": side}], "one play on the %s end: %s" % [side, sent])

	# Enter and a tap send the same.
	sent.clear()
	table.apply_update(_domino_update(5, hand, [[6, 6]], legal))
	var at: Vector2 = table._hits[one].get_center()
	table._press_at(at)
	table._release_at(at, false)
	table.apply_update(_domino_update(6, hand, [[6, 6]], legal))
	table._keyboard._shown = true
	table._keyboard._focus = one
	_key(table, KEY_ENTER)
	check.call(sent.size() == 2 and sent[0] == sent[1], "Enter sends what the tap sends: %s" % str(sent))

	# The offer changes under the focus: the pile goes, a tile comes, and the next Enter only shows it.
	sent.clear()
	var stuck := [[3, 3], [1, 2]]
	table.apply_update(_domino_update(7, stuck, [[6, 6]], [{"type": "draw"}]))
	_key(table, KEY_ENTER)
	_key(table, KEY_ENTER)
	check.call(sent == [{"type": "draw"}], "Enter draws from the pile: %s" % str(sent))
	table.apply_update(_domino_update(8, stuck + [[6, 5]], [[6, 6]], [{"type": "play", "tile": [6, 5], "end": "left"}], 2))
	check.call(not table._keyboard.visible, "the mark does not move by itself onto the drawn tile")
	_key(table, KEY_ENTER)
	check.call(table._keyboard.visible and sent.size() == 1, "the next Enter only shows: %s" % str(sent))
	table.apply_update(_domino_update(9, stuck, [[6, 6]], [{"type": "pass"}], 0))
	_key(table, KEY_ENTER)
	_key(table, KEY_ENTER)
	check.call(sent.back() == {"type": "pass"}, "Enter passes: %s" % str(sent))
	table.queue_free()

