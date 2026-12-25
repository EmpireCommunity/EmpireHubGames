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
	check.call(table._ending._moment == "" and table._ended_line() == "", "and nobody has won yet")
	table._finish_play()
	check.call(table._ending._moment == "win", "the win is told as the balls stop")
	check.call(told.is_empty(), "and \"animated\" waits for the effect")
	table._wide = not table._wide
	table._refresh(false)
	check.call(table._ending._at == table._end_at(), "a turned phone takes the end's paper with the table")

	# A rematch: the next shot must not bring the old end back.
	table.before_update({"animate": true})
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": []})
	table.apply_update(Messages.parse(JSON.stringify(
			{"v": 1, "type": "update", "seq": 3, "view": view, "events": [shot], "secret": null, "animate": true})))
	table._finish_play()
	check.call(table._ending._moment == "", "no old win after a shot of the rematch")

	# A fast answer (a bot's) arrives while a shot still rolls: it waits, and so does its result.
	for seq: int in [4, 5]:
		table.take(Messages.parse(JSON.stringify(
				{"v": 1, "type": "update", "seq": seq, "view": view, "events": [shot], "secret": null, "animate": true})))
	table.take({"type": "result", "result": {"reason": "score", "seats": [{"seat": 0, "outcome": "win"}]}})
	table._press_at(Vector2.ZERO)
	var heard: Array = []
	table._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
	var seat: Variant = table._match_seat
	table._sounds.volume = 0.5
	table._match_seat = null
	table._too_early()
	check.call(heard.is_empty(), "who only watches gets no refusal")
	table._match_seat = seat
	table._too_early()
	check.call(heard.has("refused"), "a player is answered: %s" % str(heard))
	check.call(table._seq == 4 and not table._play.is_empty(), "the running shot is not cut")
	table._finish_play()
	table._release()
	check.call(table._seq == 5 and not table._play.is_empty() and table._ending._moment == "",
			"the next one rolls after it, its win not yet told")
	table._finish_play()
	check.call(table._ending._moment == "win", "and then the win")
	table.queue_free()
