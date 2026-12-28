extends RefCounted
## Tests of the capote table; `runner` is run_tests.gd, for its checks and recorded shapes.

const CardView := preload("res://shared/card_view.gd")
const Deck := preload("res://shared/card_deck.gd")
const Table := preload("res://capote/capote_table.gd")
const Paper := preload("res://shared/wood/manilha_paper.gd")


static func run(runner: SceneTree) -> void:
	# Weak to strong: a manilha beats every rank, and the manilhas go by suit.
	var order := ["4c", "3c", "5d", "5s", "5h", "5c"]
	var sorted := order.duplicate()
	sorted.reverse()
	sorted.sort_custom(func(a: String, b: String) -> bool: return Paper.strength(a, "5") < Paper.strength(b, "5"))
	runner._check(sorted == order, "capote order: %s" % str(sorted))
	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(table)
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true},
			{"seat": 1, "name": "Bia", "connected": true}, {"seat": 2, "name": "Caio", "connected": true}]})
	table.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, {"bids": [], "play": ["2h"]}))

	# Someone who left has errors to spare: the same event as a capote, but not the same word.
	table._show_out(1, 1.2)
	runner._check(table._call_text["title"] == "Bia saiu",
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


## The deal goes one card at a time around the table from who opens, and a full table's still ends inside the
## server's 5 s after a hand.
static func dealing(runner: SceneTree) -> void:
	runner._check(Deck.turns([0, 2, 3], 2, 2) == [2, 3, 0, 2, 3, 0], "one card each around the table, from the opener")
	runner._check(Deck.turns([1, 3], -1, 1) == [1, 3], "with no opener, from the first")
	for cards: int in [7, 19]:
		var last: float = Deck.gap(cards) * (cards - 1)
		runner._check(Deck.gap(cards) <= Deck.GAP and last <= Deck.SPAN + 0.001, "%d cards: %f s" % [cards, last])

	var deck := Deck.new(null)
	runner.root.add_child(deck)
	deck.slide(Vector2(10, 10), 99.0, 0.0, 1.0)
	deck._tweens[0].custom_step(0.5)
	runner._check(deck.width == 56.0 and deck.scale.x > 1.0, "a sliding pile is scaled, not baked anew: %f" % deck.width)
	deck._tweens[0].custom_step(1.0)
	runner._check(deck.width == 99.0 and deck.scale == Vector2.ONE, "and lies at its own width: %f" % deck.width)
	deck.queue_free()

	var names := range(6).map(func(seat: int) -> Dictionary: return {"seat": seat, "name": "P%d" % seat, "connected": true})
	for gone: Array in [[], [5], [4, 5], [3, 4, 5], [2, 3, 4, 5]]:
		var table: Node2D = load("res://capote/capote.tscn").instantiate()
		runner.root.add_child(table)
		table.apply_settings({"reducedMotion": false, "sfxVolume": 0.0})
		table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": names})
		var events := [{"type": "play", "seat": 0, "card": "2h"}, {"type": "trick", "winner": 0},
				{"type": "hand_end", "players": []}]
		events.append_array(gone.map(func(seat: int) -> Dictionary: return {"type": "out", "seat": seat}))
		events.append({"type": "deal"})
		table.apply_update(_six(runner, 1, "play", []))
		table.apply_update(_six(runner, 2, "bid", events))
		var took: int = table._rest_at - Time.get_ticks_msec()
		runner._check(took <= 5000, "six at the table, %d out: the new hand is up in %d ms" % [gone.size(), took])
		table.queue_free()
	await runner.process_frame


## Gathering, shuffling and dealing say nothing of the new manilha; the vira does. Without motion, at once.
static func manilha_told(runner: SceneTree) -> void:
	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
	table.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, null))
	var after: Dictionary = table._shown.duplicate(true)
	table._show_gather()
	runner._check(table._manilha() == "", "not while the cards are gathered")
	table._show_deal(after, true)
	runner._check(table._manilha() == "", "nor while they are dealt")
	table._tell_manilha()
	runner._check(table._manilha() == "7", "the vira says it")
	table._show_deal(after, false)
	runner._check(table._manilha() == "7", "without motion, at once")
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	table._show_gather()
	runner._check(not table._gathered, "reduced motion turned on since the update: nothing is gathered")
	table._show_deal(after, true)
	runner._check(table._manilha() == "7" and not table._deck.busy(), "and the deal is there at once")
	table.queue_free()
	await runner.process_frame


## A match that began before this person's eyes: its first view is shuffled and dealt, with nothing gathered.
## Reduced motion, or a first view that is not animated, is the table at once.
static func first_deal(runner: SceneTree) -> void:
	for game: String in ["capote", "truco"]:
		for case: Array in [[true, false], [false, false], [true, true]]:
			var table: Node2D = load("res://%s/%s.tscn" % [game, game]).instantiate()
			runner.root.add_child(table)
			table.apply_settings({"reducedMotion": case[1], "sfxVolume": 0.0})
			table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
			var message: Dictionary = runner._capote_update(1, "bid", [], null, {"bids": [0], "play": []},
					[{"type": "deal"}]) if game == "capote" else runner._truco_update(1, runner._truco_view(),
					runner._truco_secret(runner._truco_legal({"play": [0, 1, 2]})),
					[{"type": "deal", "hand": 1, "vira": "Jd", "first": 0}])
			message["animate"] = case[0]
			table.apply_update(message)
			if case[0] and not case[1]:
				runner._check(table._gathered and table._deck.left == 40 and table._nodes.is_empty()
						and table._legal.is_empty(), "%s: the first view starts with the shuffle" % game)
				var waited := 0.0
				while table._legal.is_empty() and waited < 6.0:
					await runner.create_timer(0.1).timeout
					waited += 0.1
				runner._check(not table._legal.is_empty() and table._nodes.has("vira") and table._nodes.size() == 4,
						"%s: then dealt: %d nodes" % [game, table._nodes.size()])
			else:
				runner._check(not table._legal.is_empty() and table._nodes.size() == 4,
						"%s: at once, %s" % [game, str(case)])
			table.queue_free()
	await runner.process_frame


static func _six(runner: SceneTree, seq: int, phase: String, events: Array) -> Dictionary:
	var message: Dictionary = _dealt_update(runner, seq, phase, null, events)
	message["animate"] = not events.is_empty()
	for seat in [3, 4, 5]:
		message["view"]["players"].append(message["view"]["players"][0].merged({"seat": seat}, true))
	return message


## The pile holds what the hands and the vira left of the 40, and a plate's place is just off the canvas: in the
## phone's row left to right, in the wide low window's columns, else around the table.
static func places(runner: SceneTree) -> void:
	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
	table.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, null))
	runner._check(table._deck.left == 30, "40 less three hands and the vira: %d" % table._deck.left)
	table.queue_free()

	var area := Rect2(0, 0, 390, 520)
	var five: Array = Table.PLACES[5]
	var row := ["left_low", "left_high", "top", "right_high", "right_low"].map(
			func(place: String) -> float: return Table.plate_spot(place, five, area, true).x)
	runner._check(row == [39.0, 117.0, 195.0, 273.0, 351.0], "the phone's row, next to play last: %s" % str(row))
	var low := Rect2(0, 0, 1192, 530)
	var top: Vector2 = Table.plate_spot("top", five, low, false)
	var below: Vector2 = Table.plate_spot("left_low", five, low, false)
	runner._check(top.x > low.end.x and top.y < Table.plate_spot("right_high", five, low, false).y,
			"wide and low, the plate above goes to the head of the right column: %s" % top)
	runner._check(below.x < 0.0 and below.y < low.size.y * 2.0 / 3.0, "and yours takes the foot of the left one: %s" % below)
	var wide := Rect2(0, 0, 928, 590)
	runner._check(Table.plate_spot("top", five, wide, false).y < 0.0, "above, on a computer")
	await runner.process_frame


## While everyone bids, the question is this person's only; once their bid is in, no clock and no sentence.
static func question(runner: SceneTree) -> void:
	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0, 1, 2], "turnMsLeft": 21000,
			"seats": [{"seat": 0, "name": "Leo", "connected": true}]})
	table.apply_update(runner._capote_update(1, "bid", [], null, {"bids": [0, 1, 3], "play": []}))
	runner._check([table._question(), table._sheet_clock()] == ["Seu palpite (2 não vale)", "0:21"],
			"the bid is asked with its clock: %s %s" % [table._question(), table._sheet_clock()])
	table.apply_update(runner._capote_update(2, "bid", [0], 1, null))
	runner._check([table._question(), table._sheet_clock()] == ["", ""], "nothing more once it is said")
	table.queue_free()
	await runner.process_frame


## In the square composition the raised hand stays under the bids' blocks.
static func raised_hand(runner: SceneTree) -> void:
	var size_before: Vector2i = runner.root.size
	runner.root.size = Vector2i(500, 500)
	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	runner.root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 0, "name": "Leo", "connected": true}]})
	table.apply_update(runner._capote_update(1, "play", [0, 1, 2], 1, {"bids": [], "play": ["2h", "5h", "6c"]}))
	var card: Node2D = table._nodes["2h"]
	var top: float = card.position.y - CardView.size_of(card.width).y / 2.0
	var blocks: float = table._metrics["bids"][0].end.y
	runner._check(top >= blocks, "the raised card starts under the blocks: %f, %f" % [top, blocks])
	table.queue_free()
	runner.root.size = size_before
	await runner.process_frame
