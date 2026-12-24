extends RefCounted
## shared/effects.gd, stepped by hand: no real clock.

const Effects := preload("res://shared/effects.gd")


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

	for moment: String in Effects.LIFE:
		effects.play(moment, Vector2(100, 100), {"text": "Bia venceu"})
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
	table.queue_free()
	return failures
