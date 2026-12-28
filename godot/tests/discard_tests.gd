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
	turned.queue_free()

	# A slow device: the step arrives while the deal is still in the air. No card stays on its back.
	var late: Node2D = runner._discard_scene()[0]
	late.apply_settings({"reducedMotion": false, "sfxVolume": 0.0})
	late.apply_update(runner._truco_update(1, runner._discard_view(), runner._discard_secret(["0-5", "1-8"])))
	var after: Dictionary = late._shown.duplicate(true)
	late._show_deal(after, 0)
	late._arrive(after, {}, true)
	var down: Array = late._nodes.keys().filter(func(key: String) -> bool:
		return not late._nodes[key].visible or late._nodes[key].face_up < 1.0)
	runner._check(not late._nodes.is_empty() and down.is_empty(), "a deal cut short leaves no card face down: %s" % str(down))
	late.queue_free()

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


## On your turn the cards that cannot be played are dimmed; whose turn it is, the hub's plates say.
static func readable_turn(runner: SceneTree) -> void:
	var table: Node2D = runner._discard_scene()[0]
	table.apply_update(runner._truco_update(1, runner._discard_view(),
			runner._discard_secret(["0-5", "1-7"], ["1-7"])))
	var dimmed: Array = [table._nodes[table._hand_id(0)].dim, table._nodes[table._hand_id(1)].dim]
	runner._check(dimmed == [true, false], "only what cannot be played is dimmed: %s" % str(dimmed))
	runner._check(table._status()[0] == "", "and no sentence about the turn: " + table._status()[0])
	table.queue_free()
	await runner.process_frame


## The pile is as high as what is left; a new match is shuffled whole and dealt before anything can be done, and a
## pile that ran out takes the discards back and is shuffled where it lies.
static func pile(runner: SceneTree) -> void:
	var table: Node2D = runner._discard_scene()[0]
	table.apply_update(runner._truco_update(1, runner._discard_view({"pile": 86}), runner._discard_secret(["0-5"])))
	runner._check(table._deck.left == 86, "the pile holds what the server says: %d" % table._deck.left)

	var made: Array = runner._discard_scene()
	var fresh: Node2D = made[0]
	var hand := ["0-1", "0-2", "0-3", "0-4", "0-5", "0-6", "0-7"]
	var dealt: Dictionary = runner._truco_update(1, runner._discard_view({"pile": 86}),
			runner._discard_secret(hand, hand), [{"type": "deal", "top": "1-7", "first": 1}], true)
	fresh.apply_update(dealt)
	await runner.create_timer(0.2).timeout
	runner._check(fresh._deck.left == 108 and fresh._nodes.is_empty() and fresh._legal.is_empty(),
			"all 108 are shuffled first: %d" % fresh._deck.left)
	var waited := 0.0
	while fresh._legal.is_empty() and waited < 6.0:
		await runner.create_timer(0.1).timeout
		waited += 0.1
	runner._check(fresh._deck.left == 86 and fresh._nodes.size() == 8 and not fresh._untold,
			"then dealt, seven to each and one turned: %d left, %d nodes" % [fresh._deck.left, fresh._nodes.size()])

	fresh.apply_update(runner._truco_update(2, runner._discard_view({"pile": 0, "turn": 0}),
			runner._discard_secret(hand)))
	fresh.apply_update(runner._truco_update(3, runner._discard_view({"pile": 29, "turn": 1}),
			runner._discard_secret(hand + ["1-1"]),
			[{"type": "shuffle", "pile": 30}, {"type": "draw", "seat": 0, "count": 1, "forced": false}], true))
	await runner.create_timer(0.1).timeout
	runner._check(fresh._call_text.get("title") == "Embaralhou" and fresh._deck.busy(),
			"the reshuffle is seen and named: %s" % str(fresh._call_text.get("title")))
	await runner.create_timer(2.0).timeout
	runner._check(fresh._deck.left == 29 and fresh._shown["hand"].size() == 8, "then the card is drawn: %d" % fresh._deck.left)
	table.queue_free()
	fresh.queue_free()
	await runner.process_frame
