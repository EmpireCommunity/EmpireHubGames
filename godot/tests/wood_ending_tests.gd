extends RefCounted
## shared/wood/ending.gd, stepped by hand: no real clock.

const Ending := preload("res://shared/wood/ending.gd")


## Returns the failures, one line each.
static func run(root: Window) -> PackedStringArray:
	var failures := PackedStringArray()
	var check := func(ok: bool, what: String) -> void:
		if not ok:
			failures.append("wood ending: " + what)
	var table := Node2D.new()
	root.add_child(table)
	var piece := Node2D.new()
	var other := Node2D.new()
	table.add_child(piece)
	table.add_child(other)
	var ending := Ending.new()
	table.add_child(ending)
	var heard: Array[String] = []
	var lay := func(middle: Vector2) -> void:
		piece.position = middle
		other.position = middle + Vector2(40, 0)
		other.rotation = 0.0
	for moment: String in Ending.LIFE:
		var options := {"piece": piece, "others": [other], "sound": func(sound: String) -> void: heard.append(sound)}
		heard.clear()
		lay.call(Vector2(100, 100))
		check.call(ending.play(moment, "Bia venceu", Vector2(195, 300), options) <= 2.0, moment + " fits in 2 s")
		check.call(heard.is_empty(), moment + " waits for the blow to sound")
		ending._process(0.45)
		# Turned in mid throw: the table lays its nodes again and says where the paper goes.
		lay.call(Vector2(300, 80))
		ending.place(Vector2(400, 200))
		check.call(ending.is_running() and other.position.x >= 340.0, moment + " goes on in the new layout")
		ending._process(5.0)
		check.call(not ending.is_running() and heard.count(moment) == 1 and heard[0] == moment and
				heard.has("call") and heard.has("knock") == (moment == "win"), moment + " rests, and each part sounded once")
		var last := [ending._paper.position, ending._paper.rotation, ending._paper.scale, other.position]
		check.call(last[0] == Vector2(400, 200) and last[2].is_equal_approx(Vector2.ONE), moment + " leaves the paper in place")
		check.call(piece.position == Vector2(300, 80) and piece.scale.is_equal_approx(Vector2.ONE), moment + " leaves the piece in place")
		ending.stop()
		check.call(other.position == Vector2(340, 80) and not ending._paper.visible, moment + " leaves nothing when stopped")
		heard.clear()
		options["motion"] = false
		ending.play(moment, "Bia venceu", Vector2(400, 200), options)
		check.call(not ending.is_running() and heard == [moment] and last == [ending._paper.position, ending._paper.rotation,
				ending._paper.scale, other.position], moment + " with reduced motion is the last frame at once")
	table.free()
	return failures
