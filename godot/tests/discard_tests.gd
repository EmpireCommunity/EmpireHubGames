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

	# Turning the phone interrupts a card flip. The shared wooden table must leave it face up.
	var turned: Node2D = runner._discard_scene()[0]
	turned.apply_update(runner._truco_update(1, runner._discard_view(), runner._discard_secret(["0-5"])))
	var id: String = turned._hand_id(0)
	var card: Node2D = turned._nodes[id]
	turned._turn_over(id, 0.5)
	runner._check(card.face_up == -1.0, "a newly dealt card begins face down")
	turned._resize()
	runner._check(card.face_up == 1.0 and turned._feedback.is_empty(),
			"rotation ends the flip and leaves the card readable")
	runner.root.remove_child(turned)
	turned._resize() # A viewport notification can arrive before the loader's queue_free.
	turned.queue_free()

	# Reduced motion goes directly to the authoritative hand and offers on an animated update.
	var reduced: Node2D = runner._discard_scene()[0]
	reduced.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	reduced.apply_update(runner._truco_update(1, runner._discard_view(), runner._discard_secret(["1-5"])))
	reduced.apply_update(runner._truco_update(2, runner._discard_view(), runner._discard_secret(["1-5", "1-8"], ["1-8"]),
			[{"type": "draw", "seat": 0, "count": 1, "forced": false}], true))
	runner._check(reduced._shown["hand"] == ["1-5", "1-8"] and reduced._offer()["play"] == ["1-8"],
			"reduced motion exposes the updated cards and legal move immediately")
	reduced.queue_free()

	# The queue takes the loser's chair with the last update: the card still leaves the hand that played it.
	var queued: Node2D = runner._discard_scene()[0]
	queued.apply_update(runner._truco_update(1, runner._discard_view(), runner._discard_secret(["0-5", "1-7"], ["1-7"])))
	queued.apply_table({"yourSeat": null, "turnSeats": [], "seats": [{"seat": 0, "name": "Duda", "connected": true}]})
	queued._show_play(0, "1-7", 1)
	runner._check(queued._shown["hand"] == ["0-5"], "the played card leaves: %s" % str(queued._shown["hand"]))
	queued.queue_free()

	# The end is told once: one win on the table, and no pill repeating it. A blocked match shows its hands first.
	var ended: Node2D = runner._discard_scene()[0]
	ended.apply_update(runner._truco_update(1, runner._discard_view(), runner._discard_secret(["0-5"]),
			[{"type": "play", "seat": 1, "card": "1-7", "colour": 1},
			{"type": "end", "winner": 1, "hands": [{"seat": 0, "cards": ["0-5"]}, {"seat": 1, "cards": []}]}]))
	runner._check(not ended._blocked_end(), "a match someone finished is told at once")
	ended._names[1] = "W".repeat(70)
	ended.apply_result({"result": {"reason": "normal", "seats": [{"seat": 0, "outcome": "loss"},
			{"seat": 1, "outcome": "win"}]}})
	runner._check(ended._ending._moment == "loss" and ended._ending_due,
			"the wooden loss ending speaks while the status sheet stays quiet")
	runner._check(ended._paper_words["title"].contains("…") and ended._ending._paper_size().x <= ended._design_size().x,
			"a long winner name is cut to fit the paper")
	ended.apply_update(runner._truco_update(2, runner._discard_view(), runner._discard_secret(["0-5"]),
			[{"type": "end", "hands": [{"seat": 0, "cards": ["0-5"]}, {"seat": 1, "cards": ["1-1"]}]}]))
	runner._check(ended._blocked_end(), "a blocked one holds on the hands")
	ended.queue_free()
	await runner.process_frame


## On your turn the cards that cannot be played are dimmed; on another's, their plate is framed and nothing is.
static func readable_turn(runner: SceneTree) -> void:
	var table: Node2D = runner._discard_scene()[0]
	table.apply_update(runner._truco_update(1, runner._discard_view(),
			runner._discard_secret(["0-5", "1-7"], ["1-7"])))
	var dimmed: Array = [table._nodes[table._hand_id(0)].dim, table._nodes[table._hand_id(1)].dim]
	runner._check(dimmed == [true, false], "only what cannot be played is dimmed: %s" % str(dimmed))
	runner._check(table._to_play(0) and not table._to_play(1), "the plate of who plays is framed")
	table.queue_free()
	await runner.process_frame


## Upright, the right plate and its turn frame stay clear of the turned card on top of the pile.
static func plate_clear_of_pile(runner: SceneTree) -> void:
	var tall: Dictionary = load("res://discard/discard_table.gd").get_script_constant_map()["TALL"]
	var half: Vector2 = Vector2(tall["top_card"], tall["top_card"] * 1.4) / 2.0
	var reach: float = half.x * cos(0.06) + half.y * sin(0.06) # the card as turned
	runner._check(tall["chips"]["right"].position.x - 1.0 >= tall["top"].x + reach,
			"the plate meets the top card: %f %f" % [tall["chips"]["right"].position.x, tall["top"].x + reach])
