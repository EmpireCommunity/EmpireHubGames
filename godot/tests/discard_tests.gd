extends RefCounted
## Regressions of the discard table; `runner` is run_tests.gd, for its checks and recorded shapes.

const Model := preload("res://discard/model.gd")


static func run(runner: SceneTree) -> void:
	# A blocked match may end with nobody ahead: the hands still show.
	var events: Array = Model.events([{"type": "end", "hands": [{"seat": 0, "cards": ["0-5"]}]}])
	runner._check(events.size() == 1, "an end without a winner is read: %s" % str(events))

	var table: Node2D = runner._discard_scene()[0]
	table.apply_update(runner._truco_update(1, runner._discard_view(), runner._discard_secret(["0-5"], [], false, true)))
	runner._check(table._status()[0] == "Nada para comprar: passe", "a dry pile is named: " + table._status()[0])

	# A refused card goes back down, without asking for the same move again.
	table.apply_update(runner._truco_update(2, runner._discard_view(), runner._discard_secret(["1-3"], ["1-3"])))
	table._selected = 0
	table._send({"type": "play", "card": "1-3"})
	table.apply_rejected({"seq": 2})
	runner._check(table._selected == -1, "a refused card is put down")

	table.apply_result({"result": {"reason": "blocked", "seats": [{"seat": 0, "outcome": "draw"},
			{"seat": 1, "outcome": "draw"}, {"seat": 2, "outcome": "loss"}]}})
	runner._check(table._status()[0] == "Mesa fechada. Empate", "a blocked tie says so: " + table._status()[0])
	table.queue_free()
	await runner.process_frame
