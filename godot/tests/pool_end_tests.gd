extends RefCounted
## Pool: the end of a match is told only when the last shot has stopped.

const Messages := preload("res://bridge/messages.gd")


static func run(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	var told: Array[int] = []
	table.animated.connect(func(seq: int) -> void: told.append(seq))
	table.apply_table({"yourSeat": 0, "turnSeats": [], "seats": []})
	var view := {"mode": "bola-9", "balls": [{"n": 0, "x": 450, "y": 500}], "ballInHand": null, "scores": [],
			"fouls": [], "ballOn": null}
	var shot := {"type": "shot", "durationMs": 1000, "tracks": [
		{"n": 0, "keys": [[0, 450, 500], [1000, 900, 500]], "pocket": null},
	]}
	table.apply_update(Messages.parse(JSON.stringify(
			{"v": 1, "type": "update", "seq": 2, "view": view, "events": [shot], "secret": null, "animate": true})))
	table.apply_result({"result": {"reason": "score", "seats": [{"seat": 0, "outcome": "win"}]}})
	check.call(not table._play.is_empty(), "the shot is rolling")
	check.call(table._effects._shown.is_empty() and table._ended_line() == "", "and nobody has won yet")
	table._finish_play()
	check.call(table._effects._shown.map(func(entry: Dictionary) -> String: return entry["moment"]) == ["win"],
			"the win is told as the balls stop")
	check.call(told.is_empty(), "and \"animated\" waits for the effect")

	# A rematch: the next shot must not bring the old end back.
	table.before_update({"animate": true})
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": []})
	table.apply_update(Messages.parse(JSON.stringify(
			{"v": 1, "type": "update", "seq": 3, "view": view, "events": [shot], "secret": null, "animate": true})))
	table._finish_play()
	check.call(table._effects._shown.is_empty(), "no old win after a shot of the rematch")
	table.queue_free()
