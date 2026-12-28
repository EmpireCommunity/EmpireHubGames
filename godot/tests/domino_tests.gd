extends RefCounted
## What the dominoes table says: whose turn it is, why a tap did nothing and who won.

const DominoTable := preload("res://domino/domino_table.gd")
const Deal := preload("res://domino/deal.gd")
const HandLayout := preload("res://domino/hand_layout.gd")


static func run(root: Node, check: Callable) -> void:
	_chosen_set(root, check)
	_new_hand(check)
	_first_view(root, check)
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
	check.call(table._status() == ["", false], "the turn alone is the plate's to say: %s" % str(table._status()))
	var unfit: Vector2 = table._hits[9].get_center()
	table._press_at(unfit)
	table._release_at(unfit, false)
	check.call(table._status()[0] == "Essa peça não encaixa", "an unfit tile is refused in words")
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": seats})
	check.call(table._status() == ["", false], "nor is another's turn said on the table")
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

	# Reduced motion: nothing to gather, so the hands left over lie over the next hand, past its opener's play.
	var dealing: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(dealing)
	dealing.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	dealing.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": seats})
	var pairs := {"mode": "duplas", "round": 1, "chain": [[6, 6]], "boneyard": 0,
			"players": [0, 1, 2, 3].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 2, "out": false}),
			"teams": [{"seats": [0, 2], "score": 0}, {"seats": [1, 3], "score": 0}]}
	var kept := {"seq": 1, "view": {"hand": [[1, 2], [6, 3]]}, "legal": null}
	dealing.apply_update({"v": 1, "type": "update", "seq": 1, "events": [], "animate": false, "view": pairs, "secret": kept})
	dealing.apply_update({"v": 1, "type": "update", "seq": 2, "animate": false, "secret": kept,
			"view": pairs.merged({"round": 2, "chain": []}, true), "events": [{"type": "round_end", "reason": "out",
			"winners": [1, 3], "points": 1, "knock": "simples", "hands": [{"seat": 0, "tiles": [[1, 1]], "pips": 2}]}]})
	dealing.apply_update({"v": 1, "type": "update", "seq": 3, "animate": false, "secret": kept,
			"view": pairs.merged({"round": 2, "chain": [[5, 5]]}, true),
			"events": [{"type": "play", "seat": 1, "tile": [5, 5], "end": "right"}]})
	check.call(dealing._reveal_shown and not dealing._reveal.is_empty(), "the opener's play does not close the result")
	dealing._close_reveal(dealing._reveal_id)
	check.call(dealing._reveal.is_empty(), "its time does")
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


## The first view of a match that began with this person at the table is dealt in sight, whatever the mode; who
## arrives late or reconnects (not animated) finds it as it stands, and reduced motion moves nothing.
static func _first_view(root: Node, check: Callable) -> void:
	var players := [0, 1, 2, 3].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 6, "out": false})
	for mode: String in ["draw", "block", "duplas"]:
		for case: Array in [[true, false, true], [false, false, false], [true, true, false]]: # animate, reduced, deals
			var table: Node2D = load("res://domino/domino.tscn").instantiate()
			root.add_child(table)
			table.apply_settings({"reducedMotion": case[1], "sfxVolume": 0.0})
			table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": players.map(
					func(player: Dictionary) -> Dictionary: return {"seat": player["seat"], "name": "P", "connected": true})})
			var view := {"mode": mode, "round": 1, "chain": [], "boneyard": 4, "players": players}
			if mode == "duplas":
				view["teams"] = [{"seats": [0, 2], "score": 0}, {"seats": [1, 3], "score": 0}]
			table.take({"v": 1, "type": "update", "seq": 1, "events": [], "animate": case[0], "view": view,
					"secret": {"seq": 1, "view": {"hand": [[1, 2], [6, 6]]}, "legal": null}})
			var hand: Array = [9, 48].map(func(key: int) -> bool: return table._nodes[key].visible)
			check.call(table._deal_move.running() == case[2] and hand == [not case[2], not case[2]],
					"first view, %s: %s" % [mode, case])
			table.queue_free()


## What a new hand decides: the order of the deal, that it fits the server's hold, and what is left in the boneyard.
static func _new_hand(check: Callable) -> void:
	var turns := Deal.turns([[2, 2], [0, 3]])
	check.call(turns == [2, 0, 2, 0, 0], "one at a time around the table, to each as many as they hold: %s" % str(turns))
	var whole: float = DominoTable.MOVE + DominoTable.CLOSE_HOLD + DominoTable.REVEAL_READ + Deal.length(28, true)
	check.call(whole < 5.0, "a hand of pairs ends, shows, shuffles and deals inside the server's 5 s: %.2f" % whole)
	for wide: bool in [true, false]:
		var area: Rect2 = (DominoTable.WIDE if wide else DominoTable.TALL)["boneyard"]
		var pile := HandLayout.pile(14, wide, area) # the most there can be: two players
		check.call(pile.size() == 14 and pile.all(func(tile: Dictionary) -> bool: return area.has_point(tile["position"])),
				"every tile of the boneyard is there, in its place")
