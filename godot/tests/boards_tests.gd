extends RefCounted
## What the board tables must keep saying when a match is over or a move is refused.

const PathChoice := preload("res://checkers/path_choice.gd")
const DieFilm := preload("res://ludo/die_film.gd")
const Pawn := preload("res://ludo/pawn.gd")
const Piece := preload("res://checkers/piece.gd")
const Messages := preload("res://bridge/messages.gd")


static func run(root: Node, check: Callable) -> void:
	_mandatory_capture(check)
	_after_the_end(root, check)
	_draw_reason(root, check)
	_stalemate(root, check)
	_ludo_die(root, check)
	_ludo_centre(root, check)
	_ludo_tap(root, check)
	_at_rest_before_reported(root, check)
	_ludo_end(root, check)
	_refused_in_check(root, check)
	_refused_with_a_capture(root, check)
	_taken_clear_the_board(root, check)
	_mode_lines_fit(root, check)
	_lit_under_the_finger(root, check)
	_chosen_pieces(root, check)
	_still_ludo(root, check)
	_still_checkers(root, check)
	_still_chess(root, check)


static func _board(pieces: Dictionary) -> String:
	var board := ".".repeat(64)
	for square: int in pieces:
		board[square] = pieces[square]
	return board


static func _mandatory_capture(check: Callable) -> void:
	var board := _board({18: "w", 27: "b"})
	check.call(PathChoice.captures([[18, 36]], board), "a jump over a piece is a capture")
	check.call(not PathChoice.captures([[18, 25]], board), "a step is not")
	check.call(not PathChoice.captures([[0, 45]], _board({0: "W"})), "nor is a king's flight over empty squares")


static func _seats(second: String, bank: int, turn: Array) -> Dictionary:
	return {"yourSeat": 1, "turnSeats": turn, "seats": [{"seat": 0, "name": "Ana", "connected": true, "bankMs": 60_000},
			{"seat": 1, "name": second, "connected": true, "bankMs": bank}]}


## The loser's chair goes to the next in line in the same message that ends the match.
static func _after_the_end(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	table.apply_table(_seats("Bia", 42_000, [0]))
	table.apply_update({"seq": 1, "animate": false, "events": [], "secret": null,
			"view": {"mode": "relampago", "white": 0, "black": 1, "board": _board({0: "w", 63: "b"}), "lastMove": null}})
	var next := _seats("Caio", 0, [])
	next["yourSeat"] = null
	table.apply_table(next)
	check.call(table._time_left(1, 0) == 42_000, "the clock of who played stays: %d" % table._time_left(1, 0))
	table.apply_update({"seq": 2, "animate": false, "events": [], "secret": null,
			"view": {"mode": "relampago", "white": 0, "black": 1, "board": _board({0: "w", 63: "b"}), "lastMove": null}})
	check.call(table._flipped, "and black's board does not turn round under them")
	table.queue_free()


static func _draw_reason(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	table.apply_table(_seats("Bia", 0, []))
	table.apply_update({"seq": 1, "animate": false, "secret": null,
			"events": [{"type": "draw", "reason": "repetition"}],
			"view": {"mode": "brasileira", "white": 0, "black": 1, "board": _board({0: "W", 63: "B"}), "lastMove": null}})
	table.apply_result({"result": {"reason": "draw",
			"seats": [{"seat": 0, "outcome": "draw"}, {"seat": 1, "outcome": "draw"}]}})
	check.call(table._end_reason() == "posição repetida", "a draw says why: %s" % table._end_reason())
	table.queue_free()


## Stalemate marks the king of whoever has no move: black after white's queen arrives, not white.
static func _stalemate(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://chess/chess.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": null, "turnSeats": [], "seats": []})
	table.apply_update({"seq": 1, "animate": false, "secret": null, "events": [], "view": {"mode": "xadrez",
			"white": 0, "black": 1, "board": "k......." + "..Q....." + ".K......" + ".".repeat(40), "check": null,
			"last": {"from": "c1", "to": "c7"}, "captured": {"white": "", "black": ""}, "end": "stalemate"}})
	check.call(table._stalemated_king() == 56, "the king with no move is a8: %d" % table._stalemated_king())
	table.queue_free()


## The die never shows the next person a number they did not roll, and whoever goes again keeps theirs.
static func _ludo_die(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://ludo/ludo.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Ana", "connected": true},
			{"seat": 1, "name": "Bia", "connected": true}]})
	var view := {"mode": "ludo", "turn": 0, "phase": "roll", "die": null, "players": [
			{"seat": 0, "colour": 0, "pawns": [0, -1, -1, -1], "out": false},
			{"seat": 1, "colour": 2, "pawns": [-1, -1, -1, -1], "out": false}]}
	table.apply_update({"seq": 1, "view": view, "animate": false, "secret": null, "events": [
			{"type": "pass", "seat": 1, "reason": "no_move"}]})
	check.call(table._die.value == 0, "a turn opens with no number on the die: %d" % table._die.value)
	check.call(not table._offers_roll(), "nothing to roll with before the server offers it")
	table.apply_update({"seq": 1, "view": view, "animate": false, "events": [], "secret": {"view": null,
			"legal": {"roll": true, "pawns": []}}})
	check.call(table._offers_roll(), "whoever is to roll has the block in the die's place")
	table.apply_table({"yourSeat": null, "turnSeats": [0], "seats": []})
	table.apply_update({"seq": 1, "view": view, "animate": false, "events": [], "secret": null})
	check.call(not table._offers_roll(), "who watches has nothing there, neither a die nor a pawn")
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Ana", "connected": true},
			{"seat": 1, "name": "Bia", "connected": true}]})
	for face in 6:
		table._die.aim(face)
		table._die.tumble(0.5, face + 1, 1.0)
		table._die.tumble(1.0, face + 1, 1.0)
		check.call(table._die.value == face + 1 and not table._die.is_rolling() and DieFilm.cell(DieFilm.LIFE, face + 1) < 0,
				"a throw rests on the server's face: %d" % table._die.value)
	table.apply_update({"seq": 2, "view": view, "animate": false, "secret": null, "events": [
			{"type": "roll", "seat": 0, "value": 6}, {"type": "move", "seat": 0, "pawn": 0, "from": -1, "to": 0}]})
	table.apply_update({"seq": 3, "view": view, "animate": true, "secret": null, "events": [
			{"type": "roll", "seat": 1, "value": 3}, {"type": "pass", "seat": 1, "reason": "no_move"}]})
	table._refresh(false) # the phone is turned while the throw runs
	check.call(table._note.contains("3"), "a turned phone keeps what was rolled in words: %s" % table._note)
	table.apply_update({"seq": 4, "view": view, "animate": false, "secret": null, "events": [
			{"type": "roll", "seat": 0, "value": 6}, {"type": "move", "seat": 0, "pawn": 0, "from": -1, "to": 0}]})
	check.call(table._die.value == 6 and table._note == "Tirou 6: jogue de novo",
			"the extra roll is said: %d %s" % [table._die.value, table._note])
	table.queue_free()


## The words of the end are on the board while its effect runs: only "animated" waits for the effect.
static func _at_rest_before_reported(root: Node, check: Callable) -> void:
	for scene: String in ["checkers", "chess", "ludo"]:
		var table: Node2D = load("res://%s/%s.tscn" % [scene, scene]).instantiate()
		root.add_child(table)
		var reported: Array = []
		table.animated.connect(func(seq: int) -> void: reported.append(seq))
		table._busy = true
		if scene == "ludo":
			table._view = {"turn": 0, "phase": "over", "players": []}
			table._metrics = table.WIDE
		table._settle(table._settle_round, 7, 1.3)
		check.call(not table._busy and reported.is_empty(), "%s: at rest, and not yet reported" % scene)
		table.queue_free()


## The winning arrival sounds like any other, a capture is marked before it is made, and a long sentence keeps to
## the column beside the board.
static func _ludo_end(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://ludo/ludo.tscn").instantiate()
	root.add_child(table)
	var heard: Array = []
	table._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.5})
	table.apply_table({"yourSeat": 0, "turnSeats": [], "seats": [{"seat": 0, "name": "Ana", "connected": true},
			{"seat": 1, "name": "Bia", "connected": true}]})
	var view := {"mode": "ludo", "turn": 0, "phase": "over", "die": null, "players": [
			{"seat": 0, "colour": 0, "pawns": [56, 56, 56, 56], "out": false},
			{"seat": 1, "colour": 2, "pawns": [-1, -1, -1, -1], "out": false}]}
	table.apply_update({"seq": 1, "view": view, "animate": true, "secret": null,
			"events": [{"type": "move", "seat": 0, "pawn": 3, "from": 52, "to": 56}]})
	check.call(heard == ["piece"], "the winning arrival: %s" % str(heard))
	table._view["players"][1]["pawns"] = [1, -1, -1, -1] # track cell 27
	check.call(table._would_capture(0, 27), "a pawn on the cell is taken")
	table._view["players"][1]["pawns"] = [0, -1, -1, -1] # track cell 26, a safe one
	check.call(not table._would_capture(0, 26), "but not on a safe cell")
	var said: Dictionary = table._fit_said("Guilherme capturou Fernanda: jogue de novo", 17.0, 152.0)
	var lines: PackedStringArray = said["lines"]
	check.call(lines.size() <= 3 and Array(lines).all(func(line: String) -> bool:
		return table._text_width(line, said["size"]) <= 152.0), "the sentence keeps to its column: %s" % str(said))
	table.queue_free()


## A tap on the head of a pawn is that pawn, not the one standing on the square above.
static func _ludo_tap(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://ludo/ludo.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Ana", "connected": true}]})
	table.apply_update({"seq": 1, "animate": false, "events": [], "view": {"mode": "ludo", "turn": 0, "phase": "move",
			"die": 2, "players": [{"seat": 0, "colour": 0, "pawns": [5, 6, -1, -1], "out": false}]},
			"secret": {"view": null, "legal": {"roll": false, "pawns": [0, 1]}}})
	var places: Dictionary = table._layout()["pawns"]
	for pawn in 2:
		var place: Dictionary = places["0:%d" % pawn]
		var head: Vector2 = place["at"] - Vector2(0, place["radius"] * Pawn.head())
		check.call(table._pawn_at(head) == pawn and table._pawn_at(place["at"]) == pawn,
				"a tap on pawn %d, head or foot, is that pawn: %d %d" % [pawn, table._pawn_at(head), table._pawn_at(place["at"])])
	# The dot a pawn would reach is just above the head of the pawn two squares ahead of it: it is still its own.
	table.apply_update({"seq": 2, "animate": false, "events": [], "view": {"mode": "ludo", "turn": 0, "phase": "move",
			"die": 1, "players": [{"seat": 0, "colour": 0, "pawns": [24, 26, -1, -1], "out": false}]},
			"secret": {"view": null, "legal": {"roll": false, "pawns": [0, 1]}}})
	var reached: Vector2 = table._offers().filter(func(offer: Dictionary) -> bool: return offer["pawn"] == 0)[0]["at"]
	check.call(table._pawn_at(reached) == 0, "a tap on the dot of the pawn on 24 moves it: %d" % table._pawn_at(reached))
	table.queue_free()


## A pawn that arrived stays inside the triangle of its own colour, whole.
static func _ludo_centre(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://ludo/ludo.tscn").instantiate()
	root.add_child(table)
	for colour in 4:
		for pawn in 4:
			var at: Vector2 = (table._centre_spot(colour, pawn) - table._metrics["origin"]) / table._metrics["cell"]
			for i in posmod(-colour, 4):
				at = Vector2(15.0 - at.y, at.x) # back to the left triangle: corners (6, 6), (6, 9), (7.5, 7.5)
			var clear := minf(at.x - 6.0, (7.5 - at.x - absf(at.y - 7.5)) / sqrt(2.0))
			check.call(clear >= table.ARRIVED - 0.001, "colour %d, pawn %d keeps to its triangle: %f" % [colour, pawn, clear])
	table.queue_free()


static func _tap_square(table: Node2D, square: int) -> void:
	table._press_at(table._center(square))
	table._release_at(table._center(square), false)


static func _drop_on(table: Node2D, from: int, to: int) -> void:
	table._press_at(table._center(from))
	table._drag_to(table._center(to))
	table._release_at(table._center(to), false)


## In check, a square the chosen piece may not go to is answered with the reason, tapped or dropped on.
static func _refused_in_check(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://chess/chess.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": []})
	var view := {"mode": "xadrez", "white": 0, "black": 1, "board": "....r..k" + ".".repeat(48) + "....K...",
			"check": "e1", "last": null, "captured": {"white": "", "black": ""}}
	table.apply_update({"seq": 1, "animate": false, "events": [], "view": view,
			"secret": {"view": null, "legal": ["e1d1", "e1f1"]}})
	table._notice = "" # the greeting of a new board
	_drop_on(table, 4, 4)
	check.call(table._notice == "", "a piece put back where it was says nothing: %s" % table._notice)
	_tap_square(table, 12)
	check.call(table._notice == "Seu rei está em xeque", "a tap on a refused square says why: %s" % table._notice)
	table._notice = ""
	_drop_on(table, 4, 12)
	check.call(table._notice == "Seu rei está em xeque", "so does a drop: %s" % table._notice)
	table.queue_free()


## With a capture to make, the refusal says so; when it takes two, it says two, as a piece taking one is refused too.
static func _refused_with_a_capture(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": []})
	var view := {"mode": "brasileira", "white": 0, "black": 1, "lastMove": null,
			"board": _board({0: "w", 18: "w", 27: "b", 45: "b", 63: "b"})}
	var update := {"seq": 1, "animate": false, "events": [], "view": view,
			"secret": {"view": null, "legal": [[18, 36, 54]]}}
	table.apply_update(update)
	# 36 is the first of the two landings: the most natural drag there.
	for attempt: Callable in [_tap_square.bind(table, 25), _drop_on.bind(table, 18, 25), _drop_on.bind(table, 18, 36),
			_tap_square.bind(table, 0)]:
		table._notice = ""
		attempt.call()
		check.call(table._notice == "Capturar 2 peças é obrigatório", "a refusal says how many: %s" % table._notice)
	table.apply_update(update.merged({"seq": 2, "secret": {"view": null, "legal": [[18, 36]]}}, true))
	_tap_square(table, 25)
	check.call(table._notice == "Você precisa capturar", "one capture: %s" % table._notice)
	table.queue_free()


## Upright, the queen taken (the tallest picture, 121 px over its foot at 136 px a square) stays off the board's lip.
static func _taken_clear_the_board(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://chess/chess.tscn").instantiate()
	root.add_child(table)
	table._wide = false
	table._design_size()
	var metrics: Dictionary = table._metrics
	var lip: float = metrics["origin"].y + metrics["cell"] * (8.0 + metrics["rim"])
	var head: float = table._pile_spot("b", 0).y - 121.0 * metrics["icon"] / 136.0
	check.call(head >= lip, "a taken queen at the foot clears the board: %.1f over %.1f" % [head, lip])
	table.queue_free()


## On a phone lying down the sheet is narrow: a mode's line goes over two or three, whole, never past the paper.
static func _mode_lines_fit(root: Node, check: Callable) -> void:
	for scene: String in ["res://chess/chess.tscn", "res://checkers/checkers.tscn"]:
		var table: Node2D = load(scene).instantiate()
		root.add_child(table)
		table.scale = Vector2.ONE * 0.765 # 844 x 390
		var width: float = table.WIDE["sheet"].size.x - 10.0
		for title: String in table.TITLES.values():
			var lines: Array = table._wrapped([title, 14.0, Color.BLACK], width)
			var fits := lines.all(func(line: Array) -> bool: return table._text_width(line[0], line[1]) <= width)
			check.call(fits and " ".join(lines.map(func(line: Array) -> String: return line[0])) == title,
					"the mode's line fits the sheet: %s" % str(lines))
		table.queue_free()


## A dragged disc is under the finger: the square it would go to lights, and only one where a drop plays.
static func _lit_under_the_finger(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": []})
	var update := {"seq": 1, "animate": false, "events": [], "secret": {"view": null, "legal": [[18, 25], [18, 27]]},
			"view": {"mode": "brasileira", "white": 0, "black": 1, "lastMove": null, "board": _board({18: "w", 63: "b"})}}
	table.apply_update(update)
	table._press_at(table._center(18))
	table._drag_to(table._center(27))
	check.call(table._over_square == 27, "the square under the finger lights: %d" % table._over_square)
	table._drag_to(table._center(36))
	check.call(table._over_square == -1, "one where the drop would not play does not: %d" % table._over_square)
	table._drag_to(table._center(25))
	table._release_at(table._center(25), true)
	check.call(table._over_square == -1, "and nothing stays lit: %d" % table._over_square)
	table._press_at(table._center(18))
	table._drag_to(table._center(27))
	table.apply_update(update.merged({"seq": 2}, true))
	check.call(table._over_square == -1, "nor when an update ends the drag: %d" % table._over_square)
	table.queue_free()


## The hub's choice of pieces: only names get through, a table takes its own, and anything unknown is today's.
static func _chosen_pieces(root: Node, check: Callable) -> void:
	var said := Messages.parse(JSON.stringify({"v": 1, "type": "settings", "sfxVolume": 1, "musicVolume": 1,
			"reducedMotion": false, "pieces": {"ludo": "1", "checkers": 3, "domino": "4"}}))
	check.call(said.get("pieces") == {"ludo": "1", "domino": "4"}, "only names get through: %s" % said.get("pieces"))
	var table: Node2D = load("res://ludo/ludo.tscn").instantiate()
	root.add_child(table)
	table.apply_settings(said)
	check.call(Pawn.head() == 0.0, "the discs have no head to tap")
	table.apply_settings(said.merged({"pieces": {"ludo": "9"}}, true))
	check.call(Pawn.head() > 0.0, "an unknown set is today's")
	for id: String in Pawn.SETS:
		Pawn.use(id)
		check.call(load(Pawn.SETS[id]["art"]).get_width() == int(Pawn.SIZE.x) * 4, "ludo %s has four colours" % id)
	Pawn.use(Pawn.DEFAULT)
	table.queue_free()
	for id: String in Piece.SETS:
		Piece.use(id)
		check.call(load(Piece.SETS[id]["art"]).get_width() == int(Piece.SIZE.x) * 4, "checkers %s has four men" % id)
	Piece.use(Piece.DEFAULT)
	var board: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(board)
	board.apply_settings(said.merged({"pieces": {"checkers": "2"}}, true))
	board.apply_table({"yourSeat": 1, "turnSeats": [0], "seats": []})
	board.apply_update({"seq": 1, "animate": false, "events": [], "secret": null, "view": {"mode": "brasileira",
			"white": 0, "black": 1, "lastMove": null, "board": _board({0: "w", 63: "b"})}})
	check.call(board._notice == "Você joga de vermelhas", "the dark side takes its set's colour: %s" % board._notice)
	board.apply_settings(said.merged({"pieces": {"checkers": "3"}}, true))
	check.call(board._notice == "Você joga de cinza", "a greeting on screen takes the new word: %s" % board._notice)
	board._notice = "Você precisa capturar"
	board.apply_settings(said.merged({"pieces": {}}, true))
	check.call(board._notice == "Você precisa capturar", "another sentence is left as it was: %s" % board._notice)
	check.call(Piece.dark_word() == "pretas", "no choice is today's")
	board.queue_free()


## With reduced motion nothing flies, so the board itself says what moved: these keep that on screen.
static func _still_ludo(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://ludo/ludo.tscn").instantiate()
	root.add_child(table)
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": []})
	var view := {"mode": "ludo", "turn": 1, "phase": "move", "die": 3, "players": [
			{"seat": 0, "colour": 0, "pawns": [2, -1, -1, -1], "out": false},
			{"seat": 1, "colour": 2, "pawns": [8, -1, -1, -1], "out": false}]}
	table.apply_update({"seq": 1, "animate": true, "view": view, "secret": null, "events": [
			{"type": "move", "seat": 1, "pawn": 0, "from": 5, "to": 8, "auto": false}]})
	# The next roll comes at once: the move is still the one to read.
	table.apply_update({"seq": 2, "animate": true, "view": view, "secret": null, "events": [
			{"type": "roll", "seat": 0, "value": 4}]})
	var marked: Variant = table.get("_marked")
	check.call(marked is Dictionary and marked.get("from") == 5 and marked.get("to") == 8,
			"a roll leaves the last move marked: %s" % str(marked))
	table.apply_update({"seq": 9, "animate": false, "view": view, "secret": null, "events": []})
	marked = table.get("_marked")
	check.call(marked is Dictionary and marked.is_empty(), "another board starts unmarked: %s" % str(marked))
	table.queue_free()


static func _still_checkers(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": []})
	table.apply_update({"seq": 2, "animate": true, "secret": null, "events": [
			{"type": "move", "seat": 1, "path": [63, 45, 27], "captured": [54, 36]}],
			"view": {"mode": "brasileira", "white": 0, "black": 1, "board": _board({0: "w", 27: "b"}),
					"lastMove": {"path": [63, 45, 27]}}})
	check.call(table.get("_landings") == [45], "the landing between is marked: %s" % str(table.get("_landings")))
	table.queue_free()


static func _still_chess(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://chess/chess.tscn").instantiate()
	root.add_child(table)
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": []})
	table.apply_update({"seq": 2, "animate": true, "secret": null, "events": [{"type": "move", "seat": 1,
			"from": "e8", "to": "g8", "piece": "k", "castle": {"from": "h8", "to": "f8"}, "san": "O-O"}],
			"view": {"mode": "xadrez", "white": 0, "black": 1, "check": null, "end": null,
					"last": {"from": "e8", "to": "g8"}, "captured": {"white": "", "black": ""},
					"board": ".....rk." + ".".repeat(48) + "....K..."}})
	check.call(table.get("_rook") == [63, 61], "the rook that castled is marked too: %s" % str(table.get("_rook")))
	table.queue_free()
