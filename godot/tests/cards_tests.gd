extends RefCounted
## Tests of the card tables; `runner` is run_tests.gd, for its checks and recorded shapes.


static func run(runner: SceneTree) -> void:
	await _a_new_match_drops_the_old_winner(runner)
	await _truco_end(runner)
	await _end_said_once(runner)
	await _truco_iron_card(runner)
	await _chair_changes_hands(runner)
	await _nothing_covers(runner)
	await _paper_says_it(runner)
	await _paper_follows_the_canvas(runner)
	await _truco_hand_up_first(runner)
	await _tap_before_the_table_is_ready(runner)
	await _no_shake_on_a_moving_card(runner)
	await _pairs_trick_is_seen(runner)
	await _call_follows_the_canvas(runner)
	await _clock_on_the_sheet(runner)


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


## The paper tells the result once, with a static paper for a snapshot.
static func _end_said_once(runner: SceneTree) -> void:
	for live: bool in [true, false]:
		var duno: Node2D = runner._discard_scene()[0]
		duno.apply_table({"yourSeat": 0, "turnSeats": [], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
		duno.before_update({"animate": live})
		duno.apply_result(_won())
		runner._check(duno._ending_due, "the status sheet stays quiet for the wooden ending")
		if not live:
			runner._check(not duno._paper_words.is_empty(), "the snapshot lays the result paper at once")
		duno.queue_free()
	await runner.process_frame


## The queue takes the loser's chair with the last update: the table stays where it was and the card leaves the hand.
static func _chair_changes_hands(runner: SceneTree) -> void:
	var queued := {"yourSeat": null, "turnSeats": [], "seats": [{"seat": 0, "name": "Caio", "connected": true},
			{"seat": 1, "name": "Bia", "connected": true}]}
	var truco: Node2D = runner._truco_scene()[0]
	truco.apply_update(runner._truco_update(1, runner._truco_view(),
			runner._truco_secret(runner._truco_legal({"play": [0, 1, 2]}))))
	truco.apply_table(queued)
	runner._check(truco._side_of(1, truco._seat_list()) == "top", "truco: the table does not turn round")
	truco._show_play(0, "6h")
	runner._check(truco._shown["hand"] == ["Ah", "2d"], "truco: the played card leaves: %s" % str(truco._shown["hand"]))
	truco.queue_free()

	var capote: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(capote)
	capote.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	capote.apply_table({"yourSeat": 1, "turnSeats": [1], "seats": queued["seats"]})
	capote.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, {"bids": [], "play": ["2h"]}))
	capote.apply_table(queued)
	capote._show_play(1, "5h")
	runner._check(capote._place_of(1) == "bottom" and capote._shown["cards"] == ["2h", "6c"],
			"capote: the played card leaves from the same place: %s" % str(capote._shown["cards"]))
	capote.queue_free()
	await runner.process_frame


## A call stays clear of the names, stays off the last trick, and the end's words stay off Duno's hands.
static func _nothing_covers(runner: SceneTree) -> void:
	var truco: Node2D = runner._truco_scene()[0]
	truco.apply_update(runner._truco_update(1, runner._truco_view(), runner._truco_secret(null)))
	var plate: Rect2 = truco._metrics["chips"]["top"]
	truco._show_raise(1, 3, true)
	var call: Rect2 = truco._call_box()["rect"]
	call.position += truco._call.position
	runner._check(not call.intersects(plate) and not call.intersects(truco._metrics["score"]) and not call.intersects(truco._metrics["value"]),
			"the TRUCO! paper leaves the names and the score in sight: %s" % str(call))
	truco.queue_free()

	var capote: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(capote)
	capote.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
	capote.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, null))
	capote._shown["cards"] = []
	capote._shown["trick"] = [{"seat": 1, "card": "Ks"}]
	runner._check(capote._call_spot() == capote._metrics["hand"], "the call leaves the last trick in sight")
	capote.queue_free()

	var duno: Node2D = runner._discard_scene()[0]
	duno.apply_update(runner._truco_update(1, runner._discard_view(), runner._discard_secret(["0-5"])))
	runner._check(duno._hands_top() >= duno._design_size().y / 2.0 + 40.0, "the hands start below the end's words")
	duno.queue_free()
	await runner.process_frame


## The wood table says the end once, on a paper, and the sheet beside it says nothing.
static func _paper_says_it(runner: SceneTree) -> void:
	var truco: Node2D = runner._truco_scene()[0]
	truco.apply_update(runner._truco_update(1, runner._truco_view({"phase": "over", "turn": null}),
			runner._truco_secret(null)))
	runner._check(truco._paper_words.is_empty(), "no paper before the result")
	truco.apply_result(_won())
	runner._check(truco._ending_due, "the sheet stays silent from the result on")
	runner._check(truco._paper_words.get("title") == "Você venceu!", "the paper says it: %s" % str(truco._paper_words))
	truco.apply_update(runner._truco_update(2, runner._truco_view(), runner._truco_secret(null)))
	runner._check(truco._paper_words.is_empty(), "and goes with the next match")
	truco.queue_free()
	await runner.process_frame


## A phone turned after the end: the paper moves with the layout, whole and at rest.
static func _paper_follows_the_canvas(runner: SceneTree) -> void:
	var size_before: Vector2i = runner.root.size
	runner.root.size = Vector2i(800, 500)
	var truco: Node2D = runner._truco_scene()[0]
	truco.apply_update(runner._truco_update(1, runner._truco_view({"phase": "over", "turn": null}),
			runner._truco_secret(null)))
	truco.apply_result(_won())
	runner.root.size = Vector2i(390, 652)
	truco._resize()
	var wide: float = truco._ending._options["room"]
	runner._check(truco._ending._at.is_equal_approx(truco._end_at()) and wide <= truco._design_size().x,
			"the paper is laid again, no wider than the canvas: %s %f" % [str(truco._ending._at), wide])
	truco.queue_free()
	runner.root.size = size_before
	await runner.process_frame


## A new hand in truco: nothing is offered until the hand is face up.
static func _truco_hand_up_first(runner: SceneTree) -> void:
	var truco: Node2D = runner._truco_scene()[0]
	truco.apply_settings({"reducedMotion": false, "sfxVolume": 0.0})
	truco.apply_update(runner._truco_update(1, runner._truco_view(), runner._truco_secret(null)))
	var dealt: Dictionary = runner._truco_view({"hand": 2, "vira": "5c", "manilha": "6"})
	truco.apply_update(runner._truco_update(2, dealt,
			runner._truco_secret(runner._truco_legal({"play": [0, 1, 2]}), ["Kh", "6h", "Jh"]),
			[{"type": "deal", "hand": 2, "vira": "5c", "first": 0}], true))
	var waited := 0.0
	while truco._legal.is_empty() and waited < 6.0:
		await runner.create_timer(0.05).timeout
		waited += 0.05
	var down: Array = ["Kh", "6h", "Jh"].filter(func(card: String) -> bool: return truco._nodes[card].face_up < 1.0)
	runner._check(not truco._legal.is_empty() and down.is_empty(), "no move before the hand is up: %s" % str(down))
	truco.queue_free()
	await runner.process_frame


## You won the trick and lead: a tap while it is still on the table is answered, never swallowed in silence.
static func _tap_before_the_table_is_ready(runner: SceneTree) -> void:
	var truco: Node2D = runner._truco_scene()[0]
	var sent: Array = []
	truco.intent.connect(func(_seq: int, move: Dictionary) -> void: sent.append(move))
	truco.apply_settings({"reducedMotion": false, "sfxVolume": 0.0})
	truco.apply_update(runner._truco_update(1, runner._truco_view({"trick": [{"seat": 1, "card": "4h"}]}),
			runner._truco_secret(null)))
	var led: Dictionary = runner._truco_view({"tricks": [0]})
	truco.apply_update(runner._truco_update(2, led, runner._truco_secret(runner._truco_legal({"play": [0, 1]}), ["6h", "2d"]),
			[{"type": "play", "seat": 0, "card": "Ah"}, {"type": "trick", "winner": 0, "seat": 0}], true))
	await runner.create_timer(0.5).timeout
	var card: Node2D = truco._nodes[truco._hand_id(0, "6h")] if truco._nodes.has(truco._hand_id(0, "6h")) else null
	var before: int = truco._feedback.size()
	truco._press_at(card.position)
	truco._release_at(card.position, false)
	runner._check(sent.is_empty() and truco._feedback.size() > before, "a tap too early shakes the card: %s" % str(sent))
	truco.queue_free()
	await runner.process_frame


## The turn's time is on truco's sheet while someone is to act, and gone when the match is.
static func _clock_on_the_sheet(runner: SceneTree) -> void:
	var truco: Node2D = runner._truco_scene()[0]
	runner._check(truco._sheet_clock() == "0:45", "the sheet says the time: " + truco._sheet_clock())
	truco.apply_result(_won())
	runner._check(truco._sheet_clock() == "", "no clock after the end")
	truco.queue_free()
	await runner.process_frame


## A refused tap flashes a card in flight, or one already shaking, without moving where it comes to rest.
static func _no_shake_on_a_moving_card(runner: SceneTree) -> void:
	var truco: Node2D = runner._truco_scene()[0]
	truco.apply_settings({"reducedMotion": false, "sfxVolume": 0.0})
	truco.apply_update(runner._truco_update(1, runner._truco_view(), runner._truco_secret(null)))
	var id: String = truco._hand_id(0, "Ah")
	var card: Node2D = truco._nodes[id]
	var flight: Tween = card.create_tween()
	flight.tween_property(card, "position", card.position + Vector2(0, 90), 5.0)
	truco._motion[id] = flight
	var before: int = truco._feedback.size()
	truco._release_at(card.position, false)
	runner._check(truco._feedback.size() == before and card.ring == truco.BRICK, "in flight it only flashes")
	flight.kill()
	truco._motion.erase(id)
	truco._release_at(card.position, false)
	truco._release_at(card.position, false)
	runner._check(truco._feedback.size() == before + 1, "a second tap does not shake a shaking card: %d" % (truco._feedback.size() - before))
	truco.queue_free()
	await runner.process_frame


## In pairs the four cards of a trick lie apart: none hides a tenth of another, in any composition.
static func _pairs_trick_is_seen(runner: SceneTree) -> void:
	var size_before: Vector2i = runner.root.size
	for canvas: Vector2i in [Vector2i(390, 652), Vector2i(500, 500), Vector2i(960, 608)]:
		runner.root.size = canvas
		var truco: Node2D = runner._truco_scene()[0]
		var trick: Array = [0, 1, 2, 3].map(func(seat: int) -> Dictionary: return {"seat": seat, "card": "%dh" % (seat + 4)})
		var players: Array = [0, 1, 2, 3].map(func(seat: int) -> Dictionary: return {"seat": seat, "cards": 2})
		truco.apply_update(runner._truco_update(1, runner._truco_view({"mode": "paulista-duplas", "players": players,
				"sides": [{"side": 0, "seats": [0, 2], "points": 0}, {"side": 1, "seats": [1, 3], "points": 0}],
				"trick": trick}), runner._truco_secret(null, ["2h", "3h"])))
		var boxes: Array = trick.map(func(entry: Dictionary) -> Rect2:
			var node: Node2D = truco._nodes[entry["card"]]
			var size := Vector2(node.width, node.width * 1.4)
			return Rect2(node.position - size / 2.0, size))
		for i in boxes.size():
			for j in i:
				var shared: float = boxes[i].intersection(boxes[j]).get_area() / boxes[i].get_area()
				runner._check(shared < 0.1, "%s: a card hides %d%% of another" % [str(canvas), roundi(shared * 100.0)])
			for paper: Rect2 in [truco._manilha_rect(), truco._metrics["score"], truco._metrics["value"]]:
				runner._check(not boxes[i].intersects(paper), "%s: a card over a paper: %s on %s" % [str(canvas), str(boxes[i]), str(paper)])
		var hand_top: float = truco._metrics["hand"].y - truco._metrics["hand_card"] * 0.7
		var watched: float = truco._metrics["chips"]["bottom"].position.y - 3.0 # the turn frame of a watcher's near name
		for box: Rect2 in boxes:
			runner._check(box.end.y <= minf(hand_top, watched), "%s: a trick card reaches the hand or the near name: %f" % [str(canvas), box.end.y])
		truco.queue_free()
		await runner.process_frame
	runner.root.size = size_before


## A phone turned with a call up: the call goes to its place in the new composition.
static func _call_follows_the_canvas(runner: SceneTree) -> void:
	var size_before: Vector2i = runner.root.size
	runner.root.size = Vector2i(960, 608)
	var truco: Node2D = runner._truco_scene()[0]
	truco.apply_update(runner._truco_update(1, runner._truco_view(), runner._truco_secret(null)))
	truco._show_call("Correu!", "", Color.WHITE, truco._metrics["call"], 52.0, false)
	runner.root.size = Vector2i(390, 652)
	truco._resize()
	runner._check(truco._call.position == truco._metrics["call"], "the call moves with the layout: " + str(truco._call.position))
	truco.queue_free()
	runner.root.size = size_before
	await runner.process_frame
