extends RefCounted
## The end of a match: which of the three sounds each person gets, and none for a match replayed as a snapshot.


static func run(root: Node, check: Callable) -> void:
	# [own seat or none, outcome of seat 0, of seat 1, what is heard]; two winners are a pair.
	for case: Array in [[0, "win", "loss", "win"], [1, "win", "loss", "loss"], [null, "win", "loss", "win"],
			[0, "draw", "draw", "tie"], [1, "win", "win", "win"], [null, "draw", "draw", "tie"]]:
		var heard := _end(root, case[0], case[1], case[2], true)
		check.call(heard == [case[3]], "seat %s with %s hears %s, not %s" % [case[0], case[1], case[3], heard])
	_name_on_phone(root, check)
	_floor_by_density(root, check)
	_paper_after_turning(root, check, "chess")
	_paper_after_turning(root, check, "checkers")
	_paper_after_turning(root, check, "ludo")
	var heard := _end(root, 0, "win", "loss", false)
	check.call(heard.is_empty(), "a snapshot of a match already over is silent: %s" % str(heard))


## What a chess table plays when the result arrives; `live` when the update before it was not a snapshot.
static func _end(root: Node, seat: Variant, first: String, second: String, live: bool) -> Array:
	var table: Node2D = load("res://chess/chess.tscn").instantiate()
	root.add_child(table)
	var heard: Array = []
	table._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.5})
	table.apply_table({"yourSeat": seat, "turnSeats": [], "seats": [{"seat": 0, "name": "Ana", "connected": true},
			{"seat": 1, "name": "Bia", "connected": true}]})
	table.before_update({"animate": live})
	table.apply_result({"result": {"reason": "normal",
			"seats": [{"seat": 0, "outcome": first}, {"seat": 1, "outcome": second}]}})
	table.queue_free()
	return heard


## A phone turned after the end: the paper is laid again, whole inside the new composition and in silence.
static func _paper_after_turning(root: Node, check: Callable, game: String) -> void:
	var window: Window = root.get_tree().root
	var before := window.size
	window.size = Vector2i(844, 390)
	var table: Node2D = load("res://%s/%s.tscn" % [game, game]).instantiate()
	root.add_child(table)
	var heard: Array = []
	table._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.5})
	table.apply_table({"yourSeat": 0, "turnSeats": [], "seats": [{"seat": 0, "name": "Ana", "connected": true},
			{"seat": 1, "name": "Bia", "connected": true}]})
	table.before_update({"animate": true})
	table.apply_result({"result": {"reason": "normal",
			"seats": [{"seat": 0, "outcome": "win"}, {"seat": 1, "outcome": "loss"}]}})
	window.size = Vector2i(390, 844)
	var design: Vector2 = table._design_size()
	var paper: Vector2 = table._ending._paper.position
	var half: float = table._ending._paper_size().x / 2.0
	check.call(design.x < design.y and paper.x + half <= design.x and paper.x - half >= 0.0,
			"%s: the paper follows a turned phone: %s in %s" % [game, paper, design])
	check.call(heard == ["win"], "%s: and says nothing twice: %s" % [game, heard])
	table.queue_free()
	window.size = before


## On a phone the banner shrinks before it cuts the winner's name.
static func _name_on_phone(root: Node, check: Callable) -> void:
	var window: Window = root.get_tree().root
	var before := window.size
	window.size = Vector2i(390, 652)
	var table: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 1, "turnSeats": [0], "seats": [{"seat": 0, "name": "ana-checkers", "connected": true},
			{"seat": 1, "name": "bia-checkers", "connected": true}]})
	var shown: String = table._end_name(0, " venceu")
	check.call(shown == "ana-checkers", "the winner's name is whole on a phone: %s" % shown)
	table.queue_free()
	window.size = before


## The least text is 13 of the page's pixels, not of the canvas's.
static func _floor_by_density(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	table.scale = Vector2.ONE * 0.5
	table._density = 3.0
	check.call(table._pixels(13.0) == 39, "13 px of the page on a dense screen: %d" % table._pixels(13.0))
	table.queue_free()
