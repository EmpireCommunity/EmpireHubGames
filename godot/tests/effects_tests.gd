extends RefCounted
## shared/effects.gd, stepped by hand: no real clock.

const Effects := preload("res://shared/effects.gd")
const Messages := preload("res://bridge/messages.gd")


## Returns the failures, one line each.
static func run(root: Window) -> PackedStringArray:
	var failures := PackedStringArray()
	var check := func(ok: bool, what: String) -> void:
		if not ok:
			failures.append(what)
	var table: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	var heard: Array[String] = []
	table._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
	var effects := Effects.new(table)
	table.add_child(effects)
	check.call(not effects.is_processing(), "nothing runs before the first effect")

	var drawn := [0]
	effects.draw.connect(func() -> void: drawn[0] += 1)
	for moment: String in Effects.LIFE:
		drawn[0] = 0
		effects.play(moment, Vector2(100, 100), {"text": "Bia venceu"})
		await root.get_tree().process_frame # so that it is drawn, and an error in its drawing is seen
		await root.get_tree().process_frame
		check.call(drawn[0] > 0, moment + " is drawn")
		check.call(effects.is_processing(), moment + " runs")
		effects._process(Effects.LIFE[moment] + 0.01)
		check.call(effects._shown.is_empty() and not effects.is_processing(), moment + " leaves nothing behind")

	heard.clear()
	effects.play("capture", Vector2.ZERO, {"delay": 0.2})
	effects._process(0.1)
	check.call(heard.is_empty(), "a delayed effect is silent until it starts")
	effects._process(0.11)
	check.call(heard.size() == 1 and heard[0] == "capture", "and is heard once when it does")
	effects._process(0.05)
	var moved: float = effects._phase(effects._shown[0], 0.3).x
	check.call(moved > 0.0 and moved < 1.0, "it moves")
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	check.call(effects._phase(effects._shown[0], 0.3) == Vector2.ONE, "with reduced motion it stands still")
	effects.play("capture", Vector2.ZERO)
	check.call(heard.size() == 1, "muted, nothing is heard")
	effects.play("win", Vector2.ZERO, {"delay": 1.0})
	effects.stop()
	check.call(effects._shown.is_empty() and not effects.is_processing(), "stop drops what still waits")

	table.apply_settings({"reducedMotion": false, "sfxVolume": 0.0})
	var piece := Node2D.new()
	piece.scale = Vector2(2, 2)
	table.add_child(piece)
	effects.play("win", Vector2.ZERO, {"piece": piece})
	effects._process(0.2)
	check.call(piece.scale.x > 2.0, "the winning piece hops")
	effects._on_resized()
	check.call(piece.scale == Vector2(2, 2) and effects._shown.size() == 1, "a resize lands it, and the end goes on")
	effects.play("capture", Vector2.ZERO)
	effects._on_resized()
	check.call(effects._shown.size() == 1, "a resize drops what had a place on the old layout")
	effects.play("win", Vector2.ZERO, {"piece": piece})
	effects._process(0.2)
	effects.stop()
	check.call(piece.scale == Vector2(2, 2), "a cut end leaves the piece as it was")
	table.queue_free()

	var settings := {"v": 1, "type": "settings", "sfxVolume": 1, "musicVolume": 1, "reducedMotion": false}
	check.call(not Messages.parse(JSON.stringify(settings))["light"], "a hub that says nothing of quality gets high")
	settings["quality"] = "light"
	check.call(Messages.parse(JSON.stringify(settings))["light"], "light is read")
	return failures
