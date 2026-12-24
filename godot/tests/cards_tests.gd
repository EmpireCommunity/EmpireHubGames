extends RefCounted
## Tests of the card tables; `runner` is run_tests.gd, for its checks and recorded shapes.


static func run(runner: SceneTree) -> void:
	await _a_new_match_drops_the_old_winner(runner)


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
