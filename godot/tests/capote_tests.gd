extends RefCounted
## Tests of the capote table; `runner` is run_tests.gd, for its checks and recorded shapes.

const CardView := preload("res://shared/card_view.gd")
const Readout := preload("res://capote/readout.gd")


static func run(runner: SceneTree) -> void:
	# Weak to strong: a manilha beats every rank, and the manilhas go by suit.
	var order := ["4c", "3c", "5d", "5s", "5h", "5c"]
	var sorted := order.duplicate()
	sorted.reverse()
	sorted.sort_custom(func(a: String, b: String) -> bool: return Readout.strength(a, "5") < Readout.strength(b, "5"))
	runner._check(sorted == order, "capote order: %s" % str(sorted))
	runner._check([Readout.words(2, 0), Readout.words(1, 1), Readout.words(0, 1)] == ["faltam 2", "certo", "passou 1"],
			"missing, made and over in words")

	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(table)
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true},
			{"seat": 1, "name": "Bia", "connected": true}, {"seat": 2, "name": "Caio", "connected": true}]})
	table.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, {"bids": [], "play": ["2h"]}))

	# The result arrives with the last update, while its last card still flies.
	table.apply_result({"result": {"reason": "normal", "seats": [{"seat": 0, "outcome": "win"},
			{"seat": 1, "outcome": "loss"}, {"seat": 2, "outcome": "loss"}]}})
	runner._check(not table._status()[0].contains("venceu"), "no winner while the card flies: " + table._status()[0])

	# Someone who left has errors to spare: the same event as a capote, but not the same word.
	table._show_out(1, 1.2)
	runner._check(table._note(table._player(1)) == "saiu" and table._call_text["title"] == "Bia saiu",
			"leaving is not a capote: %s" % table._call_text["title"])
	table._player(2)["errors"] = 4
	table._show_out(2, 1.2)
	runner._check(table._call_text["title"] == "Caio capotou!", "four errors are: %s" % table._call_text["title"])

	var one: Array[Dictionary] = [{"type": "out"}]
	var two: Array[Dictionary] = [{"type": "out"}, {"type": "out"}]
	runner._check(not table._all_fall(one), "one of three left standing is not everyone")
	table._player(1)["out"] = false
	runner._check(table._all_fall(two), "but all who stood falling at once is")
	# Who went out is said inside the hand's hold, or the next bid loses the time.
	for calls: int in [1, 3]:
		table._share_hold(calls, false)
		var held: float = table._hand_hold + table._out_hold * calls
		runner._check(is_equal_approx(held, table.HAND_HOLD), "%d calls keep the hold: %f" % [calls, held])
	table.queue_free()
	await runner.process_frame


static func _dealt_update(runner: SceneTree, seq: int, phase: String, legal: Variant, events: Array) -> Dictionary:
	var message: Dictionary = runner._capote_update(seq, phase, [] if phase == "bid" else [0, 1, 2], null, legal, events)
	message["animate"] = true
	return message


## A new hand: the last trick is read first, with reduced motion too, and the bids open once the hand is face up.
static func hand_then_bids(runner: SceneTree) -> void:
	var events := [{"type": "play", "seat": 0, "card": "2h"}, {"type": "trick", "winner": 0},
			{"type": "hand_end", "players": []}, {"type": "deal"}]
	var bids := {"bids": [0, 1, 2, 3], "play": []}
	# [reduced when the update comes, reduced by the time the deal is due]
	for motion: Array in [[true, true], [false, false], [true, false]]:
		var reduced: bool = motion[0]
		var table: Node2D = load("res://capote/capote.tscn").instantiate()
		runner.root.add_child(table)
		table.apply_settings({"reducedMotion": reduced, "sfxVolume": 0.0})
		table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
		table.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, {"bids": [], "play": ["2h"]}))
		table.apply_update(_dealt_update(runner, 2, "bid", bids, events))
		var closing: bool = table._shown["trick"].any(func(entry: Dictionary) -> bool: return entry["card"] == "2h")
		runner._check(closing and table._buttons.is_empty(), "the card that closed the trick is seen (reduced %s)" % reduced)
		table.apply_settings({"reducedMotion": motion[1], "sfxVolume": 0.0})
		var waited := 0.0
		while table._buttons.is_empty() and waited < 6.0:
			await runner.create_timer(0.05).timeout
			waited += 0.05
		var down: Array = table._shown["cards"].filter(func(card: String) -> bool:
			return table._nodes[card].face_up < 1.0)
		runner._check(table._buttons.size() == 4 and down.is_empty(), "no bid before the hand is up: %s" % str(down))
		table.queue_free()
	await runner.process_frame


## The compact row: a secret bid is told without its number, and a hand's end says what it cost.
static func compact_row(runner: SceneTree) -> void:
	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(table)
	table.apply_table({"yourSeat": null, "turnSeats": [1], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
	table.apply_update(runner._capote_update(1, "bid", [0], null, null))
	var row: Dictionary = table._player(0)
	row["bidIn"] = true
	table._shown["opener"] = 1
	runner._check(table._mine_words(row, -1)[0] == "já disse", "a watcher sees that the bid is in")
	table._shown["phase"] = "play"
	table._count_errors({0: 2})
	runner._check(table._mine_words(row, 2)[0] == "perdeu 2", "the hand's result, not what was still missing")
	table.queue_free()
	await runner.process_frame


## While everyone bids at once no plate is framed; in turn, the one to act is.
static func rims(runner: SceneTree) -> void:
	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0, 1, 2], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
	table.apply_update(runner._capote_update(1, "bid", [], null, {"bids": [0, 1], "play": []}))
	var framed: Array = table._shown["players"].filter(func(player: Dictionary) -> bool: return table._rim(player).a > 0.0)
	runner._check(framed.is_empty(), "no frame on those who all bid at once: %d" % framed.size())
	table.apply_update(runner._capote_update(2, "play", [0, 1, 2], 1, {"bids": [], "play": ["2h"]}))
	runner._check(table._rim(table._player(0)).a > 0.0 and table._rim(table._player(1)).a == 0.0, "in play, the one on turn")
	table.queue_free()
	await runner.process_frame


## In the square composition the raised hand stays under the words of your own line.
static func raised_hand(runner: SceneTree) -> void:
	var size_before: Vector2i = runner.root.size
	runner.root.size = Vector2i(500, 500)
	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
	table.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, {"bids": [], "play": ["2h", "5h", "6c"]}))
	var card: Node2D = table._nodes["2h"]
	var top: float = card.position.y - CardView.size_of(card.width).y / 2.0
	var words: float = table._metrics["mine"].get_center().y + 8.0
	runner._check(top >= words, "the raised card starts under the words: %f, %f" % [top, words])
	table.queue_free()
	runner.root.size = size_before
	await runner.process_frame
