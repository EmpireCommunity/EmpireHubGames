extends RefCounted
## What the dominoes table says: whose turn it is, why a tap did nothing and who won.

const DominoTable := preload("res://domino/domino_table.gd")


static func run(root: Node, check: Callable) -> void:
	_chosen_set(root, check)
	check.call(DominoTable.tall(Vector2(390, 652))["size"].y > 630.0, "a tall canvas is used")
	check.call(DominoTable.tall(Vector2(380, 420))["size"] == Vector2(380, 500), "never below the drawing's height")

	var table: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(table)
	var seats := [0, 1, 2, 3].map(func(seat: int) -> Dictionary:
		return {"seat": seat, "name": ["Leo", "Bia", "Caio", "Duda"][seat], "connected": true})
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": seats})
	table.apply_update({
		"v": 1, "type": "update", "seq": 1, "events": [], "animate": false,
		"view": {
			"mode": "duplas", "round": 1, "chain": [[6, 6]], "boneyard": 0,
			"players": [0, 1, 2, 3].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 2, "out": false}),
			"teams": [{"seats": [0, 2], "score": 0}, {"seats": [1, 3], "score": 0}],
		},
		"secret": {"seq": 1, "view": {"hand": [[1, 2], [6, 3]]}, "legal": [{"type": "play", "tile": [6, 3], "end": "right"}]},
	})
	check.call(table._status() == ["Sua vez", true], "it says it is your turn: %s" % str(table._status()))
	var unfit: Vector2 = table._hits[9].get_center()
	table._press_at(unfit)
	table._release_at(unfit, false)
	check.call(table._status()[0] == "Essa peça não encaixa", "an unfit tile is refused in words")
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": seats})
	check.call(table._status()[0] == "Vez de Bia", "and whose turn it is when not yours")
	var held: Node2D = table._nodes[9]
	held.position += Vector2(0, -50) # in a flight or under a finger
	var at: Vector2 = held.position
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": seats})
	check.call(held.position == at, "a table message alone moves no tile")

	var won := {"reason": "score", "seats": [1, 3].map(
			func(seat: int) -> Dictionary: return {"seat": seat, "outcome": "win"})}
	table.apply_result({"result": won})
	check.call(table._ending._words == "A outra dupla venceu", "a lost match says who won")
	table._match_seat = 3
	check.call(table._end_line(20.0, 300.0) == "Sua dupla venceu!", "a partner's win is yours")
	table._match_seat = null
	check.call(table._end_line(20.0, 300.0) == "Bia e Duda venceram", "a watcher reads the names")
	table.queue_free()

	# Two tied of four are named as the banner does, and a result keeps the last hand's offer from coming back.
	var tied: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(tied)
	tied.apply_table({"yourSeat": 0, "turnSeats": [], "seats": seats})
	var view := {"mode": "block", "round": 1, "chain": [[6, 6]], "boneyard": 0, "teams": [], "passed": [],
			"players": [0, 1, 2, 3].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 2, "out": false})}
	var secret := {"hand": [[6, 1]], "legal": [{"type": "play", "tile": [6, 1], "end": "right"}]}
	tied.apply_update({"v": 1, "type": "update", "seq": 1, "events": [], "animate": false, "view": view, "secret": null})
	tied.apply_result({"result": {"reason": "score", "seats": [0, 1, 2, 3].map(func(seat: int) -> Dictionary:
			return {"seat": seat, "outcome": "draw" if seat in [1, 2] else "loss"})}})
	check.call(tied._ending._words == "Bia e Caio empataram", "the tied are named on the paper: " + tied._ending._words)
	tied._deal(tied._settle_round, tied._view, secret, [] as Array[Dictionary], false, true)
	check.call(tied._legal.is_empty(), "no move is offered once the match has its result")
	tied.queue_free()

	# The result opening over the thrown paper, and a turn of the phone, leave no tile pushed and no paper too wide.
	var over: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(over)
	over.apply_table({"yourSeat": 0, "turnSeats": [], "seats": seats})
	var last := {"mode": "block", "round": 1, "chain": [[6, 6], [6, 5], [5, 4]], "boneyard": 0, "teams": [], "passed": [],
			"players": [0, 1].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 1, "out": false})}
	over.apply_update({"v": 1, "type": "update", "seq": 1, "animate": false, "view": last, "secret": null, "events": [
			{"type": "play", "seat": 0, "tile": [5, 4], "end": "right"},
			{"type": "round_end", "reason": "out", "winners": [0], "points": 0, "knock": "simples",
					"hands": [{"seat": 1, "tiles": [[1, 1]], "pips": 2}]}]})
	over.apply_result({"result": {"reason": "score", "seats": [{"seat": 0, "outcome": "win"}]}})
	over._ending._age = 1.0 # past the blow: the tiles stand pushed aside as the sheet opens
	over._ending._pose()
	over._show_reveal(over._reveal_id)
	var pushed := func() -> bool:
		return over._ending._rest.keys().any(func(node: Node2D) -> bool:
			return over._goals.values().all(func(goal: Dictionary) -> bool:
				return not goal["position"].is_equal_approx(over._ending._rest[node]["position"])))
	check.call(over._ending._moment == "win" and not pushed.call(), "the reveal keeps each tile's own place")
	over._resize()
	check.call(over._ending._moment == "win" and not over._ending.is_running() and not pushed.call(),
			"a new shape lays the end again, at rest")
	over.queue_free()

	# The result of a hand the match goes past does not stop the next hand flying in.
	var dealing: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(dealing)
	dealing.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": seats})
	var pairs := {"mode": "duplas", "round": 1, "chain": [[6, 6]], "boneyard": 0,
			"players": [0, 1, 2, 3].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 2, "out": false}),
			"teams": [{"seats": [0, 2], "score": 0}, {"seats": [1, 3], "score": 0}]}
	var kept := {"seq": 1, "view": {"hand": [[1, 2], [6, 3]]}, "legal": null}
	dealing.apply_update({"v": 1, "type": "update", "seq": 1, "events": [], "animate": false, "view": pairs, "secret": kept})
	dealing.apply_update({"v": 1, "type": "update", "seq": 2, "animate": false, "secret": kept,
			"view": pairs.merged({"round": 2, "chain": []}, true), "events": [{"type": "round_end", "reason": "out",
			"winners": [1, 3], "points": 1, "knock": "simples", "hands": [{"seat": 0, "tiles": [[1, 1]], "pips": 2}]}]})
	dealing._deal_in()
	var flying: Array = dealing._feedback.duplicate()
	dealing._show_reveal(dealing._reveal_id)
	check.call(not flying.is_empty() and flying.all(func(tween: Tween) -> bool: return tween.is_valid()),
			"the next hand keeps flying in under the result")
	dealing.queue_free()

	# The queue takes the loser's chair with the last update: the table does not turn round.
	var turned: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(turned)
	turned.apply_table({"yourSeat": 2, "turnSeats": [2], "seats": seats})
	turned.apply_update({"v": 1, "type": "update", "seq": 1, "events": [], "animate": false, "view": view, "secret": null})
	turned.apply_table({"yourSeat": null, "turnSeats": [], "seats": seats})
	check.call(turned._seating()[0]["seat"] == 2, "who played stays at the bottom")
	turned.queue_free()

	# Reduced motion and mute: the hand is simply there, and nothing is heard.
	var still: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(still)
	var heard: Array[String] = []
	still._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
	still.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	still.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": seats})
	still.apply_update({
		"v": 1, "type": "update", "seq": 1, "events": [], "animate": true,
		"view": {"mode": "block", "round": 1, "chain": [], "boneyard": 14,
				"players": [0, 1].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 7, "out": false})},
		"secret": {"seq": 1, "view": {"hand": [[1, 2], [6, 6]]}, "legal": [{"type": "play", "tile": [6, 6], "end": "right"}]},
	})
	check.call(still._nodes.values().all(func(node: Node2D) -> bool: return node.visible), "nothing flies in")
	check.call(heard.is_empty(), "muted, the deal is silent")
	still.queue_free()


## The set chosen in the hub changes the faces at once; backs and unknown names stay as today's.
static func _chosen_set(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(table)
	var choose := func(chosen: Variant) -> void:
		var pieces := {} if chosen == null else {"domino": chosen}
		table.apply_settings({"reducedMotion": false, "sfxVolume": 0.0, "pieces": pieces})
	var key := func(values: Array) -> String: return table._art.slab(values, 0.0, 40.0)["key"]
	var today: String = key.call([6, 3])
	choose.call("4")
	check.call(key.call([6, 3]) != today, "set 4 draws its own faces")
	check.call(key.call([]).begins_with("[] ") and not key.call([]).ends_with(" black"), "a back is the same in every set")
	for picture: String in ["standing", "lying", "pip"]:
		check.call(ResourceLoader.exists("res://domino/black-%s.png" % picture), "set 4 has its " + picture)
	for other: Variant in ["9", null]:
		choose.call("4")
		choose.call(other)
		check.call(key.call([6, 3]) == today, "an unknown or absent set is today's: %s" % str(other))
	table.queue_free()
