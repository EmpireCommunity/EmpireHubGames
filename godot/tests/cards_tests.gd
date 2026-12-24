extends RefCounted
## Tests of the card tables; `runner` is run_tests.gd, for its checks and recorded shapes.


static func run(runner: SceneTree) -> void:
	await _a_new_match_drops_the_old_winner(runner)
	await _truco_end(runner)
	await _end_said_once(runner)
	await _truco_iron_card(runner)


static func _won() -> Dictionary:
	return {"v": 1, "type": "result", "result": {"reason": "normal",
			"seats": [{"seat": 0, "outcome": "win"}, {"seat": 1, "outcome": "loss"}]}}


static func _a_new_match_drops_the_old_winner(runner: SceneTree) -> void:
	var truco: Node2D = runner._truco_scene()[0]
	var secret: Dictionary = runner._truco_secret(runner._truco_legal({"play": [0, 1, 2]}))
	truco.apply_update(runner._truco_update(1, runner._truco_view(), secret))
	truco.apply_result(_won())
	truco.apply_update(runner._truco_update(2, runner._truco_view(), secret))
	runner._check(truco._status()[1], "truco: the next match tells the turn, not the last winner: " + truco._status()[0])
	truco.queue_free()

	var capote: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(capote)
	capote.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	capote.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
	var legal := {"bids": [], "play": ["2h"]}
	capote.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, legal))
	capote.apply_result(_won())
	capote.apply_update(runner._capote_update(2, "play", [0, 1, 2], 1, legal))
	runner._check(capote._status()[1], "capote: the next match tells the turn, not the last winner: " + capote._status()[0])
	capote.queue_free()
	await runner.process_frame


## The winner is told once the last card is at rest, in the words of pairs when there are pairs.
static func _truco_end(runner: SceneTree) -> void:
	var truco: Node2D = runner._truco_scene()[0]
	truco.apply_update(runner._truco_update(1, runner._truco_view(), runner._truco_secret(null)))
	truco.apply_result(_won())
	runner._check(not truco._status()[0].contains("venceu"), "no winner while the card flies: " + truco._status()[0])
	truco.apply_update(runner._truco_update(1, runner._truco_view({"phase": "over", "turn": null}),
			runner._truco_secret(null)))
	runner._check(truco._status()[0] == "Você venceu!", "then it is told: " + truco._status()[0])

	var pairs: Dictionary = runner._truco_view({"mode": "paulista-duplas", "phase": "over", "turn": null,
			"players": [{"seat": 0, "cards": 0}, {"seat": 1, "cards": 0}, {"seat": 2, "cards": 0}, {"seat": 3, "cards": 0}],
			"sides": [{"side": 0, "seats": [0, 2], "points": 12}, {"side": 1, "seats": [1, 3], "points": 3}]})
	truco.apply_update(runner._truco_update(2, pairs, runner._truco_secret(null)))
	truco.apply_result({"result": {"reason": "normal", "seats": [{"seat": 0, "outcome": "win"},
			{"seat": 1, "outcome": "loss"}, {"seat": 2, "outcome": "win"}, {"seat": 3, "outcome": "loss"}]}})
	var said: Array = [truco._end_words("win"), truco._end_words("loss")]
	runner._check(said == ["Sua dupla venceu!", "A outra dupla venceu"], "the words of pairs: %s" % str(said))
	truco.queue_free()
	await runner.process_frame


## In the iron hand the card played leaves the place it was tapped, though its face was not known there.
static func _truco_iron_card(runner: SceneTree) -> void:
	var truco: Node2D = runner._truco_scene()[0]
	truco.apply_update(runner._truco_update(1, runner._truco_view({"iron": true}),
			runner._truco_secret(runner._truco_legal({"play": [0, 1, 2]}), [null, null, null])))
	var first: Vector2 = truco._rests[0]
	truco._last_index = 0
	truco._show_play(0, "7d")
	runner._check(truco._nodes["7d"].position.is_equal_approx(first), "the tapped card is the one that leaves")
	truco.queue_free()
	await runner.process_frame


## The pill is silent while the end effect says the same words; a snapshot has no effect, so it speaks at once.
static func _end_said_once(runner: SceneTree) -> void:
	for live: bool in [true, false]:
		var truco: Node2D = runner._truco_scene()[0]
		truco.apply_table({"yourSeat": 0, "turnSeats": [], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
		truco.before_update({"animate": live})
		truco.apply_result(_won())
		var quiet: bool = Time.get_ticks_msec() < truco._quiet_until
		runner._check(quiet == live, "the pill is quiet %s while the effect runs, not %s" % [live, quiet])
		truco.queue_free()
	await runner.process_frame
