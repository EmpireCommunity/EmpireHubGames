extends RefCounted
## Tests of the capote table; `runner` is run_tests.gd, for its checks and recorded shapes.


static func run(runner: SceneTree) -> void:
	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(table)
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true},
			{"seat": 1, "name": "Bia", "connected": true}, {"seat": 2, "name": "Caio", "connected": true}]})
	table.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, {"bids": [], "play": ["2h"]}))

	# The result arrives with the last update, while its last card still flies.
	table.apply_result({"result": {"reason": "normal", "seats": [{"seat": 0, "outcome": "win"},
			{"seat": 1, "outcome": "loss"}, {"seat": 2, "outcome": "loss"}]}})
	runner._check(not table._status()[0].contains("venceu"), "no winner while the card flies: " + table._status()[0])

	# Someone who left has errors to spare: the same event as a capote, but not the same word.
	table._show_out(1, 1.2)
	runner._check(table._note(table._player(1)) == "saiu" and table._call_text["title"] == "Bia saiu",
			"leaving is not a capote: %s" % table._call_text["title"])
	table._player(2)["errors"] = 4
	table._show_out(2, 1.2)
	runner._check(table._call_text["title"] == "Caio capotou!", "four errors are: %s" % table._call_text["title"])

	var one: Array[Dictionary] = [{"type": "out"}]
	var two: Array[Dictionary] = [{"type": "out"}, {"type": "out"}]
	runner._check(not table._all_fall(one), "one of three left standing is not everyone")
	table._player(1)["out"] = false
	runner._check(table._all_fall(two), "but all who stood falling at once is")
	# Who went out is said inside the hand's hold, or the next bid loses the time.
	for calls: int in [1, 3]:
		table._share_hold(calls, false)
		var held: float = table._hand_hold + table._out_hold * calls
		runner._check(is_equal_approx(held, table.HAND_HOLD), "%d calls keep the hold: %f" % [calls, held])
	table.queue_free()
	await runner.process_frame
