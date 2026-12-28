extends SceneTree
## Headless tests of the pure parsing and layout code:
##   godot --headless --path godot --script res://tests/run_tests.gd

const Messages := preload("res://bridge/messages.gd")
const Model := preload("res://domino/model.gd")
const ChainLayout := preload("res://domino/chain_layout.gd")
const HandLayout := preload("res://domino/hand_layout.gd")
const Seats := preload("res://domino/seats.gd")
const Duplas := preload("res://domino/duplas.gd")
const DominoTable := preload("res://domino/domino_table.gd")
const PathChoice := preload("res://checkers/path_choice.gd")
const Geometry := preload("res://shared/board_geometry.gd")
const Chess := preload("res://chess/model.gd")
const Ludo := preload("res://ludo/model.gd")
const LudoGeometry := preload("res://ludo/geometry.gd")
const PoolTable := preload("res://pool/geometry.gd")
const Aim := preload("res://pool/aim.gd")
const Tracks := preload("res://pool/tracks.gd")
const PoolModel := preload("res://pool/model.gd")
const Modes := preload("res://pool/modes.gd")
const LiveAim := preload("res://pool/live_aim.gd")
const ShotSounds := preload("res://pool/shot_sounds.gd")
const Sounds := preload("res://shared/sounds.gd")
const LoadTests := preload("res://tests/load_tests.gd")
const BoardsTests := preload("res://tests/boards_tests.gd")
const KeyboardTests := preload("res://tests/keyboard_tests.gd")
const EndTests := preload("res://tests/end_tests.gd")
const SoundTests := preload("res://tests/sound_tests.gd")
const DominoTests := preload("res://tests/domino_tests.gd")
const PoolTests := preload("res://tests/pool_tests.gd")
const Cards := preload("res://shared/cards.gd")
const CardView := preload("res://shared/card_view.gd")
const TrucoModel := preload("res://truco/model.gd")
const DiscardModel := preload("res://discard/model.gd")
const DiscardHand := preload("res://discard/hand_layout.gd")
const CardsTests := preload("res://tests/cards_tests.gd")
const DiscardTests := preload("res://tests/discard_tests.gd")
const CapoteTests := preload("res://tests/capote_tests.gd")
const EffectsTests := preload("res://tests/effects_tests.gd")
const WoodEndingTests := preload("res://tests/wood_ending_tests.gd")
const PoolEndTests := preload("res://tests/pool_end_tests.gd")
const HoldTests := preload("res://tests/hold_tests.gd")
const NamesTests := preload("res://tests/names_tests.gd")

var _failures := 0


func _init() -> void:
	_run.call_deferred() # the scene test needs a running tree


func _run() -> void:
	# Headless starts at 100 x 100, where the 13 px floor of any text would cut every name. Square, as it was.
	root.size = Vector2i(800, 800)
	_test_messages()
	_test_model()
	_test_chain_layout()
	_test_hand_layout()
	_test_path_choice()
	_test_orientation()
	_test_ghost_ball()
	_test_tracks()
	_test_touch_to_intent()
	_test_pool_parsing()
	_test_pool_panel()
	_test_seats()
	_test_duplas()
	_test_cards()
	await _test_card_cache()
	_test_truco_parsing()
	await _test_truco_table()
	await _test_truco_moments()
	await _test_truco_review()
	await _test_truco_call_room()
	_test_discard_parsing()
	_test_discard_hand()
	await _test_discard_table()
	await _test_discard_moments()
	await _test_discard_review()
	await _test_discard_crowded()
	await _test_discard_end()
	await _test_duplas_table()
	_test_trays()
	_test_ball_at_rest()
	_test_live_aim()
	await _test_pool_table()
	_test_shot_sounds()
	await LoadTests.run(root, _check)
	SoundTests.run(root, _check)
	preload("res://tests/resize_tests.gd").run(root, _check)
	PoolEndTests.run(root, _check)
	for failure in WoodEndingTests.run(root):
		_check(false, failure)
	for failure in await EffectsTests.run(root):
		_check(false, failure)
	EndTests.run(root, _check)
	NamesTests.run(root, _check)
	KeyboardTests.run(self, _check)
	BoardsTests.run(root, _check)
	DominoTests.run(root, _check)
	PoolTests.run(root, _check)
	await _test_sounds()
	await _test_checkers_sounds()
	await _test_domino_sounds()
	await _test_mode_looks()
	await HoldTests.run(root, _check)
	_test_chess_model()
	await _test_chess_table()
	await _test_told_end()
	_test_ludo_board()
	await _test_ludo_table()
	await _test_newcomer_after_the_match()
	await _test_reading()
	await _test_capote_table()
	await CardsTests.run(self)
	await DiscardTests.run(self)
	await DiscardTests.readable_turn(self)
	await DiscardTests.pile(self)
	await CapoteTests.first_deal(self)
	await CapoteTests.run(self)
	await CapoteTests.hand_then_bids(self)
	await CapoteTests.raised_hand(self)
	await CapoteTests.dealing(self)
	await CapoteTests.manilha_told(self)
	await CapoteTests.places(self)
	await CapoteTests.question(self)
	# The last sounds are let go by the audio server a few mixes later; leaving before that is an engine error.
	await create_timer(0.5).timeout
	print("FAILED: %d" % _failures if _failures else "OK")
	quit(1 if _failures else 0)


static func _capote_update(seq: int, phase: String, said: Array, secret_bid: Variant, legal: Variant,
		events: Array = []) -> Dictionary:
	var players: Array = []
	for seat in 3:
		players.append({"seat": seat, "cards": 3, "bidIn": said.has(seat), "bid": 1 if phase == "play" else null,
				"taken": 0, "errors": 0, "out": false})
	return Messages.parse(JSON.stringify({"v": 1, "type": "update", "seq": seq, "animate": false, "events": events,
		"view": {"mode": "capote", "hand": 1, "vira": "6h", "manilha": "7", "bidding": "together", "phase": phase,
			"opener": 0, "leader": 0, "turn": 0 if phase == "play" else null, "limit": 4, "trick": [], "players": players},
		"secret": {"seq": seq, "view": {"hand": ["2h", "5h", "6c"], "bid": secret_bid}, "legal": legal}}))


func _test_capote_table() -> void:
	var table: Node2D = load("res://capote/capote.tscn").instantiate()
	root.add_child(table)
	var sent: Array = []
	table.intent.connect(func(_seq: int, move: Dictionary) -> void: sent.append(move))
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": 0, "turnSeats": [0, 1, 2],
		"seats": [{"seat": 0, "name": "Leo", "connected": true}, {"seat": 1, "name": "Bia", "connected": true},
			{"seat": 2, "name": "Caio", "connected": true}]})))
	var open := {"bids": [0, 1, 2, 3], "play": []}
	table.apply_update(_capote_update(1, "bid", [], null, open))
	_check(table._buttons.size() == 4, "a button for each bid offered")
	table._press_at(_button_centre(table, "bid2"))
	table.apply_update(_capote_update(2, "bid", [1], null, open, [{"type": "bid", "seat": 1}]))
	table._release_at(_button_centre(table, "bid2"), false)
	_check(sent == [{"type": "bid", "tricks": 2}], "another's bid does not eat the tap: %s" % str(sent))
	table.apply_update(_capote_update(3, "bid", [1, 2], null, open, [{"type": "bid", "seat": 2}]))
	_check(table._buttons.is_empty(), "nor offers a second one while the first is on its way")
	table.apply_rejected({"seq": 2}) # the seq it was sent with
	_check(table._buttons.size() == 4, "a refusal brings the bids back, though later bids moved the seq on")

	table.apply_update(_capote_update(4, "play", [0, 1, 2], 1, {"bids": [], "play": ["2h", "5h", "6c"]}))
	sent.clear()
	_tap_at(table, table._rests["5h"])
	_tap_at(table, table._rests["6c"])
	_check(sent == [{"type": "play", "card": "5h"}], "one tap plays one card: %s" % str(sent))
	table.apply_update(_capote_update(5, "over", [0, 1, 2], 1, null))
	table.apply_result(Messages.parse(JSON.stringify({"v": 1, "type": "result", "result": {"reason": "draw",
		"seats": [{"seat": 0, "outcome": "draw"}, {"seat": 1, "outcome": "draw"}, {"seat": 2, "outcome": "loss"}]}})))
	_check(table._paper_words.get("title") == "Empate", "a shared win is said: %s" % table._paper_words)
	table.queue_free()

	var script: GDScript = load("res://capote/capote_table.gd")
	var constants: Dictionary = script.get_script_constant_map()
	for shape: String in ["WIDE", "TALL", "SQUARE"]:
		var layout: Dictionary = constants[shape]
		var frame := Rect2(Vector2.ZERO, layout["size"])
		var panel: Vector2 = layout["panel"]
		var paper := Rect2(Vector2(10, 8) if shape == "WIDE" else Vector2((frame.size.x - panel.x) / 2.0,
				frame.size.y - panel.y - 6.0), panel)
		var mine: Vector2 = CardView.size_of(layout["hand_card"])
		var held := Rect2(layout["hand"] - Vector2(layout["spread"] + mine.x / 2.0, mine.y / 2.0 + 14.0),
				Vector2(layout["spread"] * 2.0 + mine.x, mine.y + 14.0))
		for others: int in script.PLACES:
			var trick: Dictionary = script.trick(layout, others + 1)
			var card: Vector2 = CardView.size_of(trick["card"])
			var boxes: Array = [paper, held]
			for place: String in script.PLACES[others] + ["bottom"]:
				boxes.append(Rect2(trick["slots"][place] - card / 2.0, card))
			for i in boxes.size():
				_check(frame.encloses(boxes[i]), "%s: inside the frame %s" % [shape, boxes[i]])
				for j in i:
					_check(not boxes[i].intersects(boxes[j]), "%s, %d others: %s over %s" % [shape, others, boxes[i], boxes[j]])
		# The bids are asked with no card on the table.
		for box: Rect2 in layout["bids"] + [layout["ask"]]:
			_check(frame.encloses(box) and not box.intersects(held) and not box.intersects(paper),
					"%s: the question keeps clear of the hand and the manilha %s" % [shape, box])
	await process_frame


## What a player must be able to read and touch on a small frame, and how a match ended on the tables that did not say.
func _test_reading() -> void:
	var won := Messages.parse(JSON.stringify({"v": 1, "type": "result", "result": {"reason": "normal",
		"seats": [{"seat": 0, "outcome": "win"}, {"seat": 1, "outcome": "loss"}]}}))

	var made := _truco_scene()
	var table: Node2D = made[0]
	table.apply_update(_truco_update(1, _truco_view({"phase": "over", "turn": null}), _truco_secret(null)))
	table.apply_result(won)
	_check(table._status()[0] == "Você venceu!", "truco says who won: " + table._status()[0])
	table.scale = Vector2.ONE * 0.5
	_check(table._pixels(13.0) == 13 and table._pixels(40.0) == 20, "no text under 13 px")
	table.scale = Vector2.ONE # the names as on a 390 px phone
	var lines: PackedStringArray = table._name_lines(1, 17.0, 74.0)
	_check(lines.size() == 1, "a short name stays on one line: %s" % str(lines))
	table._names[1] = "Ana Carolina"
	lines = table._name_lines(1, 17.0, 74.0)
	_check(lines == PackedStringArray(["Ana", "Carolina"]), "a name of 12 letters is read on two lines: %s" % str(lines))
	table._names[1] = "Ana Carolina Albuquerque"
	lines = table._name_lines(1, 17.0, 74.0)
	_check(lines[0] == "Ana" and lines[1].begins_with("Carol"), "and a longer one breaks at the space: %s" % str(lines))
	table.queue_free()

	table = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [], "seats": []})
	_check(table._ended_line() == "", "pool says nothing while the match goes")
	table._finished = false
	table.apply_result(won)
	_check(table._ended_line() == "Você venceu", "and who won at its end: " + table._ended_line())
	table.scale = Vector2.ONE * 0.639 # the tall composition at its smallest
	var finger: Rect2 = table._finger(Rect2(280, 112, 44, 44))
	_check(finger.size.x * 0.639 >= 43.9, "a shot arrow takes a 44 px finger: %s" % str(finger))
	table.queue_free()

	made = _discard_scene()
	table = made[0]
	_check(table._reveal_names(374.0, 30.0, 5) == 182.0 and table._reveal_names(374.0, 30.0, 20) == 90.0,
			"revealed hands leave their room to the names")
	table.queue_free()

	for script: Script in [load("res://checkers/checkers_table.gd"), load("res://chess/chess_table.gd")]:
		var tall: Dictionary = script.get_script_constant_map()["TALL"]
		var unit: float = minf(360.0 / tall["size"].x, 548.0 / tall["size"].y)
		_check(tall["cell"] * unit >= 43.9, "a square is 44 px on a 360 px phone: %f" % (tall["cell"] * unit))
	await process_frame


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + what)


## Every card of the two games is read for what it is, and nothing else passes for a card.
func _test_cards() -> void:
	for suit: String in Cards.SUITS:
		for rank: String in Cards.RANKS:
			var what := Cards.parse(rank + suit)
			_check(what["kind"] == "french" and what["rank"] == rank and what["suit"] == suit,
					"a French card: " + rank + suit)
	for colour in 4:
		for value: String in Cards.VALUES:
			var what := Cards.parse("%d-%s" % [colour, value])
			_check(what["kind"] == "discard" and what["colour"] == colour and what["value"] == value,
					"a discard card: %d-%s" % [colour, value])
	_check(Cards.parse("wild")["kind"] == "wild" and Cards.parse("wild4")["value"] == "wild4", "the wilds")
	_check(Cards.parse("")["kind"] == "back", "no card is the back")
	for bad: String in ["8x", "1d", "11d", "d7", "4-1", "1-10", "-1", "wild5", "7dd", "10", "d", "1-"]:
		_check(Cards.parse(bad)["kind"] == "", "not a card: " + bad)


## One texture per card and size; what no card shows any more is dropped.
func _test_card_cache() -> void:
	var art: Node = Cards.new()
	root.add_child(art)
	art.fit(2.0)
	var first: Dictionary = art.face("7d", 60.0)
	var again: Dictionary = art.face("7d", 60.0)
	_check(first["key"] == again["key"] and art.get_child_count() == 1, "a card is baked once")
	_check(first["texture"].get_width() == 240, "at twice its size on screen")
	for card: String in ["", "Ks", "2-7", "0-skip", "3-reverse", "1-draw2", "wild", "wild4", "not a card"]:
		art.face(card, 60.0)
	await process_frame
	await process_frame
	art.keep({first["key"]: true})
	await process_frame
	_check(art.get_child_count() == 2, "what is not shown is freed, the back stays")
	_check(not art.fit(2.0) and art.fit(3.0), "a new scale drops the textures, the same one does not")
	await process_frame
	_check(art.get_child_count() == 0, "all of them")
	art.queue_free()


static func _truco_view(changes := {}) -> Dictionary:
	var view := {
		"mode": "paulista", "hand": 1, "vira": "Jd", "manilha": "K", "leader": 0, "turn": 0, "value": 1,
		"raise": null, "raisedBy": null, "phase": "play", "iron": false,
		"players": [{"seat": 0, "cards": 3}, {"seat": 1, "cards": 3}], "trick": [], "tricks": [],
		"sides": [{"side": 0, "seats": [0], "points": 0}, {"side": 1, "seats": [1], "points": 0}],
	}
	view.merge(changes, true)
	return view


static func _truco_secret(legal: Variant, hand: Array = ["Ah", "6h", "2d"], partner: Variant = null) -> Dictionary:
	var seat_view := {"hand": hand}
	if partner != null:
		seat_view["partner"] = partner
	return {"view": seat_view, "legal": legal}


static func _truco_legal(changes := {}) -> Dictionary:
	var legal := {"play": [], "cover": false, "raise": null, "answer": false, "decide": false}
	legal.merge(changes, true)
	return legal


static func _truco_update(seq: int, view: Dictionary, secret: Variant, events: Array = [], animate := false) -> Dictionary:
	return Messages.parse(JSON.stringify({"v": 1, "type": "update", "seq": seq, "view": view, "events": events,
		"secret": secret, "animate": animate}))


func _test_truco_parsing() -> void:
	var view := TrucoModel.view(_truco_view({"trick": [{"seat": 1, "card": null}], "tricks": [null, 1]}))
	_check(view.get("trick") == [{"seat": 1, "card": ""}] and view.get("tricks") == [-1, 1],
			"a covered card and a tied trick are read")
	for bad: Dictionary in [{"vira": "1d"}, {"value": 4}, {"phase": "shuffle"}, {"trick": [{"seat": 0, "card": "1x"}]},
			{"tricks": [2]}, {"turn": 1.5}, {"raise": {"by": 0, "to": 4}}, {"sides": [{"side": 2}]}]:
		_check(TrucoModel.view(_truco_view(bad)).is_empty(), "a bad view is refused: " + str(bad))
	var blind := TrucoModel.secret(_truco_secret(_truco_legal({"play": [0, 1]}), [null, null]))
	_check(blind.get("hand") == ["", ""] and blind["legal"]["play"] == [0, 1], "the iron hand is held unseen")
	_check(TrucoModel.secret(_truco_secret(null)).get("legal", {}).get("answer") == false, "null legal offers nothing")
	for bad: Variant in [_truco_legal({"play": [3]}), _truco_legal({"raise": 5}), {"play": []}]:
		_check(TrucoModel.secret(_truco_secret(bad)).is_empty(), "bad legal intents are refused: " + str(bad))
	var events := TrucoModel.events([{"type": "trick", "winner": null, "seat": null},
		{"type": "play", "seat": 1, "card": null}, {"type": "raise", "seat": 0, "to": 2}, {"type": "nothing"}])
	_check(events == [{"type": "trick", "winner": -1, "seat": -1}, {"type": "play", "seat": 1, "card": ""}],
			"events are read in order and what cannot be is skipped: %s" % str(events))


func _truco_scene() -> Array:
	var table: Node2D = load("res://truco/truco.tscn").instantiate()
	root.add_child(table)
	var sent: Array = []
	table.intent.connect(func(_seq: int, move: Dictionary) -> void: sent.append(move))
	table.apply_settings({"reducedMotion": false, "sfxVolume": 0.0})
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": 0, "turnSeats": [0],
		"turnMsLeft": 45000, "seats": [{"seat": 0, "name": "Leo", "connected": true},
			{"seat": 1, "name": "Bia", "connected": true}]})))
	return [table, sent]


static func _tap_at(table: Node2D, at: Vector2) -> void:
	table._press_at(at)
	table._release_at(at, false)


static func _button_centre(table: Node2D, id: String) -> Vector2:
	for button: Dictionary in table._buttons:
		if button["id"] == id:
			return button["rect"].get_center()
	return Vector2(-1000, -1000)


## Every intent the table sends is one the server offered, and one tap sends one.
func _test_truco_table() -> void:
	var made := _truco_scene()
	var table: Node2D = made[0]
	var sent: Array = made[1]
	var offer := _truco_legal({"play": [0, 1, 2], "raise": 3})
	table.apply_update(_truco_update(1, _truco_view(), _truco_secret(offer)))
	var second: Vector2 = table._rests[1]
	_tap_at(table, second)
	_tap_at(table, table._rests[2])
	_check(sent == [{"type": "play", "index": 1}], "a tap plays that card, once: %s" % str(sent))
	table.apply_rejected({"seq": 1, "code": "illegal_move"})
	_check(table._can_act() and table._hits.size() == 3, "a refused card comes back")

	sent.clear()
	table.apply_update(_truco_update(2, _truco_view(), _truco_secret(_truco_legal({"play": [0, 1, 2], "cover": true}))))
	_check(_button_centre(table, "raise").x < -999, "no raise button when none is offered")
	_tap_at(table, _button_centre(table, "cover"))
	_tap_at(table, table._rests[0])
	_check(sent == [{"type": "play", "index": 0, "covered": true}], "a covered card: %s" % str(sent))

	sent.clear()
	table.apply_update(_truco_update(3, _truco_view(), _truco_secret(offer)))
	_tap_at(table, table._rests[0])
	_check(sent == [{"type": "play", "index": 0}], "covering does not outlive the turn: %s" % str(sent))

	sent.clear()
	var asked := _truco_view({"phase": "raise", "turn": null, "raise": {"by": 1, "to": 3}})
	table.apply_update(_truco_update(4, asked, _truco_secret(_truco_legal({"answer": true, "raise": 6}))))
	_check(table._status()[0] == "Bia pediu TRUCO! Vale 3?" and table._status()[1], "the raise is asked of this person")
	_tap_at(table, table._rests[0])
	_check(sent.is_empty(), "no card while a raise waits")
	for id: String in ["run", "accept", "raise"]:
		table.apply_update(_truco_update(5, asked, _truco_secret(_truco_legal({"answer": true, "raise": 6}))))
		_tap_at(table, _button_centre(table, id))
	_check(sent == [{"type": "run"}, {"type": "accept"}, {"type": "raise"}], "the three answers: %s" % str(sent))

	sent.clear()
	var eleven := _truco_view({"phase": "eleven", "turn": null, "mode": "paulista",
		"sides": [{"side": 0, "seats": [0], "points": 11}, {"side": 1, "seats": [1], "points": 4}]})
	for id: String in ["run", "go"]:
		table.apply_update(_truco_update(6, eleven, _truco_secret(_truco_legal({"decide": true}))))
		_tap_at(table, _button_centre(table, id))
	_check(sent == [{"type": "decide", "play": false}, {"type": "decide", "play": true}],
			"the eleven is decided, not answered: %s" % str(sent))

	sent.clear()
	table.apply_update(_truco_update(7, _truco_view({"turn": 1}), _truco_secret(null)))
	_check(table._status() == ["", false], "whose turn it is, the hub's plates say: %s" % str(table._status()))
	_tap_at(table, table._hits[0]["rect"].get_center() if not table._hits.is_empty() else table._rests[0])
	_check(sent.is_empty(), "nothing to send out of turn")
	table.apply_update(_truco_update(8, _truco_view(), null))
	_check(table._hits.is_empty() and table._buttons.is_empty() and not table._nodes.has("Ah"),
			"a spectator holds no card and no button")
	table.queue_free()


## An update with several moments shows them one after another and ends as the server says, within the time the
## server waits before the next turn (4 s when a hand ends).
func _test_truco_moments() -> void:
	var made := _truco_scene()
	var table: Node2D = made[0]
	var seen: Array = []
	table.animated.connect(func(seq: int) -> void: seen.append(seq))
	var before := _truco_view({"trick": [{"seat": 1, "card": "4c"}], "tricks": [0], "turn": 0,
		"players": [{"seat": 0, "cards": 2}, {"seat": 1, "cards": 1}]})
	table.apply_update(_truco_update(1, before, _truco_secret(_truco_legal({"play": [0, 1]}), ["Ah", "6h"])))
	await process_frame
	seen.clear()
	var after := _truco_view({"hand": 2, "vira": "5c", "manilha": "6", "turn": 1,
		"sides": [{"side": 0, "seats": [0], "points": 1}, {"side": 1, "seats": [1], "points": 0}]})
	var events := [{"type": "play", "seat": 0, "card": "Ah"}, {"type": "trick", "winner": 0, "seat": 0},
		{"type": "hand_end", "winner": 0, "points": 1}, {"type": "deal", "hand": 2, "vira": "5c", "first": 1}]
	table.apply_update(_truco_update(2, after, _truco_secret(_truco_legal(), ["Kh", "6h", "Jh"]), events, true))
	await create_timer(0.1).timeout
	_check(table._shown["trick"].size() == 2 and table._shown["vira"] == "Jd", "first the card is played")
	await create_timer(0.7).timeout
	_check(table._won == 0, "then the trick is judged")
	await create_timer(1.0).timeout
	_check(table._call_text.get("title") == "Você +1" and table._gathered and table._shown["hand"].is_empty(),
			"then the hand is said, its cards back in the pile: %s" % str(table._call_text.get("title")))
	await create_timer(3.0).timeout
	_check(table._shown["vira"] == "5c" and table._nodes.has("Kh") and not table._nodes.has("Ah"), "then dealt")
	_check(table._deck.left == 33, "40 less two hands and the vira: %d" % table._deck.left)
	_check(seen == [2], "and reported animated once, within 5 s: %s" % str(seen))

	# A newer update drops what was still to be shown.
	table.apply_update(_truco_update(3, before, _truco_secret(_truco_legal(), ["Ah", "6h"])))
	table.apply_update(_truco_update(4, after, _truco_secret(_truco_legal(), ["Kh", "6h", "Jh"]), events, true))
	table.apply_update(_truco_update(5, before, _truco_secret(_truco_legal(), ["Ah", "6h"])))
	await create_timer(1.5).timeout
	_check(table._shown["vira"] == "Jd" and table._manilha() == "K" and table._call_text.is_empty(),
			"a snapshot is not overwritten by older moments")
	table.queue_free()
	await create_timer(0.2).timeout

	# Who must answer a raise: the step is reported only once the call's paper has left, so the hub's sign follows it.
	made = _truco_scene()
	table = made[0]
	table.apply_update(_truco_update(1, _truco_view(), _truco_secret(_truco_legal())))
	await process_frame
	var told: Array = []
	table.animated.connect(func(seq: int) -> void: told.append(seq))
	table.apply_update(_truco_update(2, _truco_view({"phase": "raise", "turn": null, "raise": {"by": 1, "to": 3}}),
			_truco_secret(_truco_legal({"answer": true})), [{"type": "raise", "seat": 1, "to": 3}], true))
	await create_timer(0.7).timeout
	_check(told.is_empty() and not table._call_text.is_empty(), "not while TRUCO! is on the table: %s" % str(told))
	await create_timer(0.6).timeout
	_check(told == [2] and table._call_text.is_empty(), "then reported: %s" % str(told))
	table.queue_free()

	# A portrait phone takes the upright table, also with the hub's score under it, and its blocks stay 44 px.
	var size_before := root.size
	root.size = Vector2i(390, 433)
	table = _truco_scene()[0]
	table.apply_update(_truco_update(1, _truco_view(), _truco_secret(_truco_legal({"play": [0, 1, 2], "raise": 3}))))
	_check(table._shape() == "tall" and table._buttons[0]["rect"].size.y * table.scale.y >= 44.0,
			"390x433 is upright: %s %f" % [table._shape(), table._buttons[0]["rect"].size.y * table.scale.y])
	table.queue_free()
	root.size = size_before
	await create_timer(0.2).timeout


## The manilha star is there once the card has landed, the score stops at 12 and a press does not outlive its hand.
func _test_truco_review() -> void:
	var made := _truco_scene()
	var table: Node2D = made[0]
	var sent: Array = made[1]
	var offer := _truco_legal({"play": [0, 1, 2]})
	var starred: Array = []
	table._over.draw.connect(func() -> void: starred.assign(table._starred()))
	table.apply_update(_truco_update(1, _truco_view(), _truco_secret(offer)))
	var dealt := _truco_view({"hand": 2, "vira": "5c", "manilha": "6"})
	table.apply_update(_truco_update(2, dealt, _truco_secret(offer, ["Kh", "6h", "Jh"]),
			[{"type": "deal", "hand": 2, "vira": "5c", "first": 0}], true))
	await create_timer(0.3).timeout
	_check(table._manilha() == "", "the manilha is not told before the vira turns: " + table._manilha())
	await create_timer(2.6).timeout
	_check(starred == ["6h"], "a dealt manilha is marked once it lands and turns: %s" % str(starred))

	table.apply_update(_truco_update(4, _truco_view(), _truco_secret(offer)))
	var at: Vector2 = table._rests[0]
	table._press_at(at)
	table.apply_update(_truco_update(5, dealt, _truco_secret(offer, ["Kh", "6h", "Jh"])))
	table._release_at(at, false)
	_check(sent.is_empty(), "a press on the last hand plays nothing of this one: %s" % str(sent))
	table.queue_free()
	await create_timer(0.2).timeout


const CHESS_START := "rnbqkbnr/pppppppp/......../......../......../......../PPPPPPPP/RNBQKBNR"


func _chess_view(rows: String, extra := {}) -> Dictionary:
	var view := {"mode": "xadrez", "board": rows.replace("/", ""), "white": 0, "black": 1, "turn": 0, "check": null,
		"last": null, "captured": {"white": "", "black": ""}, "history": [], "moves": 0, "end": null}
	view.merge(extra, true)
	return view


func _test_chess_model() -> void:
	var view := Chess.view(_chess_view(CHESS_START, {"check": "e1", "last": {"from": "e7", "to": "e5"}}))
	_check(view["board"][0] == "R" and view["board"][4] == "K" and view["board"][59] == "q",
			"the rows from a8 become squares from a1")
	_check(view["check"] == 4 and view["last"] == [52, 36], "squares are read from their names")
	var malformed: Array = [
		{"board": "x".repeat(64)}, {"check": "i1"}, {"last": {"from": "e2"}}, {"captured": {"white": "p", "black": ""}},
		{"captured": null}, {"white": -1},
	]
	for wrong: Dictionary in malformed:
		_check(Chess.view(_chess_view(CHESS_START, wrong)).is_empty(), "a malformed view is refused: %s" % str(wrong))
	_check(Chess.secret({"legal": ["e2e4", "e2"]}).is_empty(), "a malformed move refuses the secret")
	_check(Chess.secret({"legal": null}) == {"legal": []}, "nothing to do is an empty list")
	_check(Chess.uci("a7a8n") == {"uci": "a7a8n", "from": 48, "to": 56, "promotion": "n"}, "a promotion is read")
	var event := {"type": "move", "seat": 0, "from": "e5", "to": "d6", "piece": "P", "san": "exd6",
		"capture": {"square": "d5", "piece": "p"}}
	_check(Chess.move([event])["captured"] == 35, "en passant takes from the square beside")
	event = {"type": "move", "seat": 0, "from": "e1", "to": "g1", "piece": "K", "san": "O-O",
		"castle": {"from": "h1", "to": "f1"}}
	_check(Chess.move([event])["rook"] == [7, 5], "castling carries the rook")


## Taps become the intent, the board turns to whoever plays black, and a promotion asks for the piece first.
func _test_newcomer_after_the_match() -> void:
	var table: Node2D = load("res://chess/chess.tscn").instantiate()
	root.add_child(table)
	var message := func(you: Variant, first: String, turns: Array) -> Dictionary:
		return Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": you, "turnSeats": turns, "turnMsLeft": 9000,
				"seats": [{"seat": 0, "name": first, "connected": true, "bankMs": 0},
					{"seat": 1, "name": "Bia", "connected": true, "bankMs": 0}]}))
	var update := func(seq: int) -> Dictionary:
		return Messages.parse(JSON.stringify({"v": 1, "type": "update", "seq": seq, "view": _chess_view(CHESS_START),
				"events": [], "animate": false, "secret": null}))
	table.apply_table(message.call(null, "Ana", [0]))
	table.apply_update(update.call(1))
	# The match ends and the server gives Ana's chair to who was waiting, in the same step: the table comes first.
	table.apply_table(message.call(0, "Caio", []))
	table.apply_result(Messages.parse(JSON.stringify({"v": 1, "type": "result", "result": {"reason": "forfeit",
			"seats": [{"seat": 0, "outcome": "win"}, {"seat": 1, "outcome": "loss"}]}})))
	_check(table._winner(15.0, 200.0) == "Ana venceu", "who played won, not who sat down after: " + table._winner(15.0, 200.0))
	table.apply_table(message.call(0, "Caio", [1]))
	table.apply_update(update.call(2))
	_check(table._seat_label(0, 15.0, 200.0) == "Você", "and the next match is the newcomer's")
	table.queue_free()
	await process_frame


func _test_chess_table() -> void:
	var table: Node2D = load("res://chess/chess.tscn").instantiate()
	root.add_child(table)
	var sent: Array = []
	table.intent.connect(func(_seq: int, move: Dictionary) -> void: sent.append(move["move"]))
	var seats := [{"seat": 0, "name": "a", "connected": true, "bankMs": 1000},
		{"seat": 1, "name": "b", "connected": true, "bankMs": 1000}]
	var seat_message := {"v": 1, "type": "table", "yourSeat": 0, "seats": seats, "turnSeats": [0], "turnMsLeft": 9000}
	table.apply_table(Messages.parse(JSON.stringify(seat_message)))
	var update := {"v": 1, "type": "update", "seq": 1, "view": _chess_view(CHESS_START), "events": [], "animate": false,
		"secret": {"view": null, "legal": ["e2e3", "e2e4", "g1f3"]}}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_tap(table, 12)
	_tap(table, 28)
	_check(sent == ["e2e4"], "two taps send the move: %s" % str(sent))
	_tap(table, 12)
	_check(table._selected == -1, "nothing is chosen while the move waits for the server")
	table.apply_rejected({"type": "rejected", "seq": 1, "code": "bad_intent"})
	table._press_at(table._center(6))
	table._drag_to(table._center(21))
	table._release_at(table._center(21), false)
	_check(sent == ["e2e4", "g1f3"], "a dragged piece sends the move: %s" % str(sent))

	var pawn := "......../....P.k./......../......../......../......../.....K../........"
	update.merge({"seq": 2, "view": _chess_view(pawn),
		"secret": {"view": null, "legal": ["e7e8q", "e7e8r", "e7e8b", "e7e8n"]}}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_tap(table, 52)
	_tap(table, 60)
	_check(sent.size() == 2 and table._promoting.size() == 4, "a promotion asks before sending")
	var knight: Vector2 = table._choice_rect(3).get_center()
	table._press_at(knight)
	table._release_at(knight, false)
	_check(sent.back() == "e7e8n" and table._promoting.is_empty(), "the chosen piece goes in the move: %s" % str(sent))

	var taking := "....k.../......../......../...p..../....P.../......../......../....K..."
	update.merge({"seq": 3, "view": _chess_view(taking), "secret": {"view": null, "legal": ["e4d5"]}}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	table._press_at(table._center(28))
	table._drag_to(table._center(35))
	table._release_at(table._center(35), false)
	_check(sent.back() == "e4d5" and table._nodes[28].get_index() > table._nodes[35].get_index(),
			"a piece dragged onto another stays on top while the server answers")

	update.merge({"seq": 4, "view": _chess_view(pawn),
		"secret": {"view": null, "legal": ["e7e8q", "e7e8r", "e7e8b", "e7e8n"]}}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	table._press_at(table._center(52))
	table._drag_to(table._center(60))
	table._release_at(table._center(60), false)
	update.merge({"seq": 5, "events": [{"type": "move", "seat": 1, "from": "g7", "to": "f7", "piece": "k", "san": "Kf7"}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._seq == 5 and table._promoting.is_empty(), "an update while a promotion is still being chosen is shown")
	update.merge({"events": []}, true)

	update.merge({"seq": 6, "view": _chess_view(CHESS_START), "secret": {"view": null, "legal": ["g1f3"]}}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	# Dropped off the board, the knight starts back; it is taken again before it gets there.
	table._press_at(table._center(6))
	table._drag_to(Vector2(-200, -200))
	table._release_at(Vector2(-200, -200), false)
	table._press_at(table._center(6))
	table._drag_to(table._center(21))
	await create_timer(0.1).timeout
	_check(table._nodes[6].position.is_equal_approx(table._center(21)), "a piece taken again stays under the finger")
	table._release_at(table._center(6), false)

	await process_frame
	var redraws := [0]
	table.get_node("Underlay").draw.connect(func() -> void: redraws[0] += 1)
	table._legal.clear() # as for who watches
	table.apply_result({"result": {}})
	await process_frame
	await process_frame
	_check(redraws[0] > 0, "the result draws the stopped clock")

	var white_a1: Vector2 = table._center(0)
	seat_message["yourSeat"] = 1
	table.apply_table(Messages.parse(JSON.stringify(seat_message)))
	_check(table._center(63).is_equal_approx(white_a1), "black sees h8 where white sees a1")
	table.queue_free()
	await create_timer(0.3).timeout


## The track closes on itself, the four colours are the same turned, and the safe cells are where the rules say.
func _test_ludo_board() -> void:
	var seen := {}
	for index in 52:
		var cell := LudoGeometry.track(index)
		var next := LudoGeometry.track((index + 1) % 52)
		_check(maxi(absi(cell.x - next.x), absi(cell.y - next.y)) == 1, "track cell %d touches the next" % index)
		seen[cell] = true
	_check(seen.size() == 52, "52 different cells")
	for colour in 4:
		_check(LudoGeometry.cell(colour, 0) == LudoGeometry.turned(LudoGeometry.cell(0, 0), colour), "start of %d" % colour)
		_check(LudoGeometry.cell(colour, 13) == LudoGeometry.cell((colour + 1) % 4, 0), "13 cells to the next colour")
		var last := LudoGeometry.cell(colour, 50)
		var home := LudoGeometry.cell(colour, 51)
		_check(absi(last.x - home.x) + absi(last.y - home.y) == 1, "the home column of %d leaves the track" % colour)
		_check(LudoGeometry.turned(LudoGeometry.yard(colour) + Vector2i(2, 2), LudoGeometry.turns_for(colour)).x < 6
				and LudoGeometry.turned(LudoGeometry.yard(colour) + Vector2i(2, 2), LudoGeometry.turns_for(colour)).y > 8,
				"colour %d turns to the bottom left" % colour)
	_check(Ludo.destination(-1, 5) == -2 and Ludo.destination(-1, 6) == 0, "only a six leaves the yard")
	_check(Ludo.destination(53, 3) == 56 and Ludo.destination(53, 4) == -2, "the centre needs the exact number")


## The die sends the roll, a tap on a pawn or on where it would land sends the move, and malformed data is refused.
func _test_ludo_table() -> void:
	var table: Node2D = load("res://ludo/ludo.tscn").instantiate()
	root.add_child(table)
	var sent: Array = []
	table.intent.connect(func(_seq: int, move: Dictionary) -> void: sent.append(move))
	var errors: Array = []
	table.failed.connect(func(message: String) -> void: errors.append(message))
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": 0, "turnSeats": [0],
		"turnMsLeft": 9000, "seats": [{"seat": 0, "name": "a", "connected": true},
			{"seat": 1, "name": "b", "connected": true}]})))
	var view := {"mode": "ludo", "turn": 0, "phase": "roll", "die": null, "sixes": 0, "players": [
		{"seat": 0, "colour": 0, "pawns": [-1, 4, -1, -1], "out": false},
		{"seat": 1, "colour": 2, "pawns": [-1, -1, -1, -1], "out": false}]}
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false,
		"secret": {"view": null, "legal": {"roll": true, "pawns": []}}}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	var die: Vector2 = table._metrics["die"]
	table._press_at(die)
	table._press_at(die)
	_check(sent == [{"type": "roll"}], "the die rolls once: %s" % str(sent))

	view.merge({"phase": "move", "die": 6}, true)
	update.merge({"seq": 2, "view": view, "secret": {"view": null, "legal": {"roll": false, "pawns": [0, 1]}},
		"events": [{"type": "roll", "seat": 0, "value": 6}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._die.value == 6, "the die shows what was rolled")
	table._press_at(table._cell_center(0, 10))
	_check(sent.back() == {"type": "move", "pawn": 1}, "where it would land moves the pawn: %s" % str(sent))
	table.apply_rejected({"type": "rejected", "seq": 2, "code": "bad_intent"})
	table._press_at(table._yard_spot(0, 0))
	_check(sent.back() == {"type": "move", "pawn": 0}, "a pawn in the yard is tapped: %s" % str(sent))

	view.merge({"phase": "roll", "die": null, "turn": 1}, true)
	view["players"][0]["pawns"] = [-1, 10, -1, -1]
	update.merge({"seq": 3, "view": view, "secret": null, "animate": true,
		"events": [{"type": "move", "seat": 0, "pawn": 1, "from": 4, "to": 10}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._busy, "the move is being shown")
	await create_timer(1.3).timeout
	_check(not table._busy and table._nodes["0:1"].position.is_equal_approx(table._cell_center(0, 10)),
			"the pawn ends on its cell")

	for wrong: Dictionary in [{"die": 7}, {"phase": "nap"}, {"players": [{"seat": 0, "colour": 4, "pawns": [0], "out": false}]},
			{"players": [{"seat": 0, "colour": 0, "pawns": [57], "out": false}]}]:
		_check(Ludo.view(view.merged(wrong, true)).is_empty(), "a malformed view is refused: %s" % str(wrong))
	_check(Ludo.secret({"legal": {"roll": true, "pawns": [4]}}).is_empty(), "a malformed offer is refused")
	view.merge({"phase": "roll", "die": null, "turn": 0}, true)
	view["players"][0]["pawns"] = [10, 10, -1, -1]
	update.merge({"seq": 4, "view": view, "animate": false, "events": []}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	var pawns: Dictionary = table._layout()["pawns"]
	_check(pawns["0:0"]["at"].distance_to(pawns["0:1"]["at"]) > table._metrics["cell"] * 0.3,
			"two pawns on one cell stand apart")
	# Pawns at 4 and 10 with a six: the second stands where the first would land.
	view.merge({"phase": "move", "die": 6, "turn": 0}, true)
	view["players"][0]["pawns"] = [4, 10, -1, -1]
	update.merge({"seq": 5, "view": view,
		"secret": {"view": null, "legal": {"roll": false, "pawns": [0, 1]}}}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	table._press_at(table._cell_center(0, 10))
	_check(sent.back() == {"type": "move", "pawn": 1}, "a tap on a pawn is that pawn: %s" % str(sent.back()))

	view.merge({"phase": "roll", "die": null, "turn": 1}, true)
	update.merge({"seq": 6, "view": view, "secret": null, "animate": true,
		"events": [{"type": "roll", "seat": 0, "value": 2}, {"type": "pass", "seat": 0, "reason": "no_move"}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	await create_timer(0.2).timeout
	table._refresh(false)
	_check(table._die.value == 0, "a roll cut by a resize leaves no passing face on the next one's die: %d" % table._die.value)
	update.merge({"seq": 7, "events": [{"type": "roll", "seat": 1, "value": 5}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	await create_timer(0.2).timeout
	update.merge({"seq": 8, "animate": false, "events": []}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._die.value == 0, "and so does one cut by a resync: %d" % table._die.value)
	_check(errors.is_empty(), "nothing failed on the way")
	table.queue_free()
	await create_timer(0.3).timeout


## Whoever answers a raise sees the vira, the manilha and the own hand, in each composition.
func _test_truco_call_room() -> void:
	var size_before := root.size
	for canvas: Vector2i in [Vector2i(390, 652), Vector2i(396, 390), Vector2i(1088, 740)]:
		root.size = canvas
		var made := _truco_scene()
		var table: Node2D = made[0]
		table.apply_update(_truco_update(1, _truco_view(), _truco_secret(_truco_legal({"play": [0, 1, 2]}))))
		table.apply_update(_truco_update(2, _truco_view({"phase": "raise", "turn": null, "raise": {"by": 1, "to": 3}}),
				_truco_secret(_truco_legal({"answer": true, "raise": 6})),
				[{"type": "raise", "seat": 1, "to": 3}], true))
		var rect: Rect2 = table._call_box()["rect"]
		rect.position += table._call.position
		var vira: Node2D = table._nodes["vira"]
		var vira_size: Vector2 = Vector2(vira.width, vira.width * 1.4)
		var needed: Array = [Rect2(vira.position - vira_size / 2.0, vira_size), table._panel_box(), table._sheet_box()]
		needed.append_array(table._hits.map(func(hit: Dictionary) -> Rect2: return hit["rect"]))
		for i in 3:
			var at: Vector2 = table._rests[i]
			var card: Vector2 = Vector2(table._metrics["hand_card"], table._metrics["hand_card"] * 1.4)
			needed.append(Rect2(at - card / 2.0, card))
		var covered := needed.filter(func(other: Rect2) -> bool: return rect.intersects(other))
		_check(covered.is_empty(), "the call covers nothing needed to answer at %s: %s over %s" % [str(canvas),
				str(rect), str(covered)])
		table.queue_free()
		await process_frame
	root.size = size_before


## Chess and ludo say on the table who won, and keep it until another board comes.
func _test_told_end() -> void:
	var table: Node2D = load("res://chess/chess.tscn").instantiate()
	root.add_child(table)
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": 0, "turnSeats": [1],
		"seats": [{"seat": 0, "name": "Ana", "connected": true, "bankMs": 60000},
			{"seat": 1, "name": "Maximiliano Albuquerque Sobrinho", "connected": true, "bankMs": 60000}]})))
	var update := {"v": 1, "type": "update", "seq": 4, "view": _chess_view(CHESS_START), "events": [], "secret": null, "animate": false}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._winner(14.0, 92.0) == "", "nothing is said while the match goes")
	var cut: String = table._seat_label(1, 15.0, 92.0)
	_check(cut.begins_with("Max") and cut.ends_with("…") and table._text_width(cut, 15.0) <= 92.0, "a long name is cut: " + cut)
	_check(table._seat_label(0, 15.0, 92.0) == "Você", "your own name is Você")
	var lost := {"v": 1, "type": "result", "result": {"reason": "forfeit",
		"seats": [{"seat": 0, "outcome": "win", "score": null}, {"seat": 1, "outcome": "loss", "score": null}]}}
	table.apply_result(Messages.parse(JSON.stringify(lost)))
	# Who resigned leaves the table, and the hub may send the same board again.
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": 0, "turnSeats": [],
		"seats": [{"seat": 0, "name": "Ana", "connected": true, "bankMs": 60000}]})))
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._winner(14.0, 92.0) == "Você venceu", "the winner stays said on the same board")
	_check(table._seat_label(1, 15.0, 92.0) == cut, "the name of who left is kept")
	lost["result"] = {"reason": "draw", "seats": [{"seat": 0, "outcome": "draw", "score": null}, {"seat": 1, "outcome": "draw", "score": null}]}
	table.apply_result(Messages.parse(JSON.stringify(lost)))
	_check(table._winner(14.0, 92.0) == "Empate", "a draw is a draw")
	update.merge({"seq": 0}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._winner(14.0, 92.0) == "", "the next match starts with nothing said")
	table.queue_free()

	table = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	var heard: Array = []
	table._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.5})
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": null, "turnSeats": [],
		"seats": [{"seat": 0, "name": "Ana", "connected": true}]})))
	var board := ".".repeat(64)
	board[45] = "w"
	table.apply_update(Messages.parse(JSON.stringify({"v": 1, "type": "update", "seq": 7, "events": [], "secret": null,
		"animate": false, "view": {"mode": "brasileira", "white": 0, "black": 1, "board": board, "lastMove": null}})))
	table.apply_result(Messages.parse(JSON.stringify({"v": 1, "type": "result", "result": {"reason": "normal",
		"seats": [{"seat": 0, "outcome": "win", "score": null}, {"seat": 1, "outcome": "loss", "score": null}]}})))
	await create_timer(0.4).timeout
	_check(table._winner(15.0, 70.0) == "Ana venceu" and heard == ["win"], "checkers names the winner to who watches: %s" % str(heard))
	table.queue_free()

	table = load("res://ludo/ludo.tscn").instantiate()
	root.add_child(table)
	var played: Array = []
	table._sounds.played.connect(func(sound: String) -> void: played.append(sound))
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.5})
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": 0, "turnSeats": [1],
		"seats": [{"seat": 0, "name": "Ana", "connected": true}, {"seat": 1, "name": "Bia", "connected": true}]})))
	var view := {"mode": "ludo", "turn": 1, "phase": "roll", "die": null, "sixes": 0, "players": [
		{"seat": 0, "colour": 0, "pawns": [-1, 4, -1, -1], "out": false},
		{"seat": 1, "colour": 2, "pawns": [-1, -1, -1, -1], "out": false}]}
	table.apply_update(Messages.parse(JSON.stringify({"v": 1, "type": "update", "seq": 3, "view": view, "animate": true,
		"secret": null, "events": [{"type": "pass", "seat": 0, "reason": "no_move"}]})))
	_check(played == ["knock"], "a passed turn is heard: %s" % str(played))
	table.apply_result(Messages.parse(JSON.stringify({"v": 1, "type": "result", "result": {"reason": "normal",
		"seats": [{"seat": 0, "outcome": "loss", "score": 0}, {"seat": 1, "outcome": "win", "score": 4}]}})))
	await create_timer(0.1).timeout
	_check(table._winner(17.0, 110.0) == "Bia venceu" and played == ["knock", "loss"], "the winner is named and heard: %s" % str(played))
	table.queue_free()


func _tap(table: Node2D, square: int) -> void:
	table._press_at(table._center(square))
	table._release_at(table._center(square), false)


static func _discard_view(changes := {}) -> Dictionary:
	var view := {
		"mode": "descarte", "turn": 0, "direction": 1, "top": "1-7", "colour": 1, "pile": 60, "drawn": false,
		"players": [0, 1, 2].map(func(seat: int) -> Dictionary: return {"seat": seat, "cards": 7, "out": false}),
	}
	view.merge(changes, true)
	return view


static func _discard_secret(hand: Array, play: Array = [], draw := true, passing := false, drawn: Variant = null) -> Dictionary:
	return {"view": {"hand": hand, "drawn": drawn}, "legal": {"play": play, "draw": draw, "pass": passing}}


func _test_discard_parsing() -> void:
	_check(DiscardModel.view(_discard_view()).get("colour") == 1, "a view is read")
	for bad: Dictionary in [{"top": "7d"}, {"top": "4-1"}, {"colour": 4}, {"direction": 2}, {"pile": -1},
			{"players": [{"seat": 0}]}, {"turn": null}]:
		_check(DiscardModel.view(_discard_view(bad)).is_empty(), "a bad view is refused: " + str(bad))
	var held := DiscardModel.secret(_discard_secret(["2-7", "wild", "2-7"], ["wild"]))
	_check(held.get("hand") == ["2-7", "wild", "2-7"] and held["drawn"] == "", "two equal cards are two cards")
	_check(DiscardModel.secret({"view": {"hand": [], "drawn": null}, "legal": null})["legal"]["draw"] == false,
			"null legal offers nothing")
	for bad: Dictionary in [_discard_secret(["7d"]), _discard_secret(["1-7"], ["x"]),
			{"view": {"hand": []}, "legal": null}]:
		_check(DiscardModel.secret(bad).is_empty(), "a bad secret is refused: " + str(bad))
	var events := DiscardModel.events([{"type": "draw", "seat": 1, "count": 2, "forced": true},
		{"type": "reverse", "direction": 0}, {"type": "skip", "seat": 1}])
	_check(events == [{"type": "draw", "seat": 1, "count": 2, "forced": true}, {"type": "skip", "seat": 1}],
			"events are read in order: %s" % str(events))


## The hand is held by colour and value, and any number of cards stays inside its place.
func _test_discard_hand() -> void:
	var hand := ["wild", "2-7", "0-skip", "0-9", "2-1", "wild4"]
	var shown: Array = Array(DiscardHand.order(hand)).map(func(i: int) -> String: return hand[i])
	_check(shown == ["0-9", "0-skip", "2-1", "2-7", "wild", "wild4"], "by colour, then value: %s" % str(shown))
	var area := Rect2(6, 366, 378, 208)
	for count: int in [1, 7, 10, 18, 27, 60]:
		var placed := DiscardHand.layout(count, area, 72.0)
		var half := Vector2(placed["width"], placed["width"] * 1.4) / 2.0
		var inside: bool = placed["spots"].size() == count and placed["spots"].all(func(at: Vector2) -> bool:
			return area.grow(0.5).encloses(Rect2(at - half, half * 2.0)))
		_check(inside and placed["strip"] > 0.0, "%d cards fit the hand" % count)


func _discard_scene() -> Array:
	var table: Node2D = load("res://discard/discard.tscn").instantiate()
	root.add_child(table)
	var sent: Array = []
	table.intent.connect(func(_seq: int, move: Dictionary) -> void: sent.append(move))
	table.apply_settings({"reducedMotion": false, "sfxVolume": 0.0})
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": 0, "turnSeats": [0],
		"turnMsLeft": 45000, "seats": [0, 1, 2].map(func(seat: int) -> Dictionary:
			return {"seat": seat, "name": "p%d" % seat, "connected": true})})))
	return [table, sent]


func _test_discard_table() -> void:
	var made := _discard_scene()
	var table: Node2D = made[0]
	var sent: Array = made[1]
	var hand := ["1-3", "0-5", "wild", "2-7"]
	var turn := _truco_update(1, _discard_view(), _discard_secret(hand, ["1-3", "2-7", "wild"]))
	table.apply_update(turn)
	_tap_at(table, table._rests[1])
	_check(sent.is_empty(), "a card that does not match stays")
	_tap_at(table, table._rests[3])
	_check(sent == [{"type": "play", "card": "2-7"}], "a tap plays a card that matches: %s" % str(sent))

	sent.clear()
	table.apply_update(turn)
	_tap_at(table, table._rests[2])
	_check(sent.is_empty() and table._picking == "wild", "a wild asks for its colour first")
	_tap_at(table, table._rests[0])
	_check(sent.is_empty(), "no card is played under the choice")
	_tap_at(table, _button_centre(table, "back"))
	_check(table._picking.is_empty(), "the choice can be left")
	_tap_at(table, table._rests[2])
	_tap_at(table, _button_centre(table, "colour3"))
	_check(sent == [{"type": "play", "card": "wild", "colour": 3}], "a wild with its colour: %s" % str(sent))

	sent.clear()
	table.apply_update(turn)
	_tap_at(table, _button_centre(table, "draw"))
	table.apply_update(turn)
	_tap_at(table, table._pile_rect().get_center())
	table.apply_update(_truco_update(2, _discard_view({"drawn": true}),
			_discard_secret(hand, ["1-3"], false, true, "1-3")))
	_tap_at(table, table._pile_rect().get_center())
	_tap_at(table, _button_centre(table, "pass"))
	_check(sent == [{"type": "draw"}, {"type": "draw"}, {"type": "pass"}], "draw and pass: %s" % str(sent))

	sent.clear()
	table.apply_update(turn)
	var held: Vector2 = table._rests[3]
	table._press_at(held)
	table.apply_update(_truco_update(2, _discard_view(), _discard_secret(["0-1", "0-2", "0-3", "1-9"], ["1-9"])))
	table._release_at(held, false)
	_check(sent.is_empty(), "a press on the last hand plays nothing of this one: %s" % str(sent))

	table.apply_update(_truco_update(3, _discard_view(), null))
	_check(table._hits.is_empty() and table._buttons.is_empty(), "a spectator holds nothing")

	# A long hand, with little of each card to see: one tap chooses, the next plays.
	sent.clear()
	var long: Array = []
	for i in 24:
		long.append("1-%d" % (i % 10))
	table.apply_update(_truco_update(4, _discard_view(), _discard_secret(long, long)))
	table._strip = 20.0
	var at: Vector2 = table._hits[-1]["rect"].get_center()
	_tap_at(table, at)
	_check(sent.is_empty() and table._selected >= 0, "the first tap chooses")
	_tap_at(table, table._hits.filter(func(hit: Dictionary) -> bool: return hit["index"] == table._selected)[0]["rect"].get_center())
	_check(sent.size() == 1, "the second plays: %s" % str(sent))
	table.queue_free()


func _test_discard_moments() -> void:
	var made := _discard_scene()
	var table: Node2D = made[0]
	var seen: Array = []
	table.animated.connect(func(seq: int) -> void: seen.append(seq))
	table.apply_update(_truco_update(1, _discard_view({"turn": 2}), _discard_secret(["0-5"])))
	await process_frame
	seen.clear()
	var after := _discard_view({"turn": 1, "top": "1-draw2", "pile": 58,
		"players": [{"seat": 0, "cards": 3, "out": false}, {"seat": 1, "cards": 7, "out": false},
			{"seat": 2, "cards": 6, "out": false}]})
	table.apply_update(_truco_update(2, after, _discard_secret(["0-5", "0-2", "3-3"]),
			[{"type": "play", "seat": 2, "card": "1-draw2", "colour": 1}, {"type": "draw", "seat": 0, "count": 2,
				"forced": true}, {"type": "skip", "seat": 0}], true))
	await create_timer(0.1).timeout
	_check(table._shown["top"] == "1-draw2" and table._shown["hand"] == ["0-5"], "first the card is played")
	await create_timer(0.4).timeout
	_check(table._shown["hand"].size() == 3 and table._call_text.get("title") == "+2",
			"then what it costs: %s" % str(table._call_text.get("title")))
	await create_timer(1.3).timeout
	_check(seen == [2] and table._call_text.is_empty(), "then the table is at rest: %s" % str(seen))
	table.queue_free()
	await create_timer(0.2).timeout


## A press dragged away plays nothing, and the end of the match closes the colour choice and is said.
func _test_discard_review() -> void:
	var made := _discard_scene()
	var table: Node2D = made[0]
	var sent: Array = made[1]
	var hand := ["1-3", "wild"]
	var turn := _truco_update(1, _discard_view(), _discard_secret(hand, hand))
	table.apply_update(turn)
	var felt := Vector2(20, 20)
	for i in hand.size():
		table._press_at(table._rests[i])
		table._release_at(felt, false)
	_check(sent.is_empty() and table._picking.is_empty(), "a press dragged away plays nothing: %s" % str(sent))

	_tap_at(table, table._rests[1])
	_check(table._picking == "wild", "the choice of colour is open")
	table.apply_result(Messages.parse(JSON.stringify({"v": 1, "type": "result", "result": {"reason": "forfeit",
		"seats": [{"seat": 0, "outcome": "win", "score": null}, {"seat": 1, "outcome": "loss", "score": null}]}})))
	_check(table._picking.is_empty() and table._buttons.is_empty(), "the end closes the choice")
	_check(table._status()[0] == "Desistência. Você venceu!", "a forfeit is said, not the turn: %s" % table._status()[0])
	table.apply_update(_truco_update(2, _discard_view(), _discard_secret(hand, hand)))
	_check(table._status()[0] == "", "the next board starts over: %s" % table._status()[0])
	table.apply_update(_truco_update(3, _discard_view(), _discard_secret(hand),
			[{"type": "end", "winner": 1, "hands": [{"seat": 0, "cards": hand}]}]))
	table.apply_result({"result": {"reason": "normal",
			"seats": [{"seat": 0, "outcome": "loss"}, {"seat": 1, "outcome": "win"}]}})
	_check(table._status()[0] == "p1 venceu", "an end without animation names who won: " + table._status()[0])
	table.queue_free()
	await create_timer(0.2).timeout


## With a hundred cards, two taps on any card's visible edge, high or low, choose it and then play it.
func _test_discard_crowded() -> void:
	var made := _discard_scene()
	var table: Node2D = made[0]
	var sent: Array = made[1]
	var hand: Array = []
	for i in 100:
		hand.append("1-%d" % (i % 10))
	var wrong: Array = []
	for height: float in [0.3, 0.97]:
		for slot in hand.size():
			table.apply_update(_truco_update(slot + 1, _discard_view(), _discard_secret(hand, hand)))
			var hit: Dictionary = table._hits[slot]
			var rect: Rect2 = hit["rect"]
			# low down only the front row shows: the rows behind are under it
			if height > 0.5 and slot < 68: # where the front row of three starts
				continue
			var at := rect.position + Vector2(table._strip / 2.0, rect.size.y * height)
			sent.clear()
			_tap_at(table, at)
			var chosen: int = table._selected
			_tap_at(table, at)
			if chosen != hit["index"] or sent.size() != 1:
				wrong.append([height, slot])
	_check(wrong.is_empty(), "two taps play the card tapped: %d wrong, first %s" % [wrong.size(), str(wrong.slice(0, 4))])
	table.queue_free()
	await create_timer(0.2).timeout


## The hands are up before the hub's window (1.5 s), also after cards to draw, and stay until another match.
func _test_discard_end() -> void:
	var made := _discard_scene()
	var table: Node2D = made[0]
	table.apply_update(_truco_update(1, _discard_view({"turn": 2}), _discard_secret(["0-5"])))
	var over := _discard_view({"top": "wild4", "players": [{"seat": 0, "cards": 5, "out": false},
		{"seat": 1, "cards": 0, "out": false}, {"seat": 2, "cards": 3, "out": false}]})
	var hands := [{"seat": 0, "cards": ["0-5", "0-1", "1-1", "2-2", "3-3"]}]
	table.apply_update(_truco_update(2, over, _discard_secret(hands[0]["cards"]),
			[{"type": "play", "seat": 1, "card": "wild4", "colour": 1},
				{"type": "draw", "seat": 0, "count": 4, "forced": true}, {"type": "skip", "seat": 0},
				{"type": "end", "winner": 1, "hands": hands}], true))
	await create_timer(0.5).timeout
	_check(table._shown["reveal"].size() == 1 and table._shown["hand"].size() == 5,
			"the hands show well before the window: %s" % str(table._shown["reveal"]))
	table.apply_update(_truco_update(2, over, _discard_secret(hands[0]["cards"])))
	_check(table._shown["reveal"].size() == 1 and table._call_text.is_empty(),
			"and stay when the board is sent again, with no banner of the table's own")
	table.apply_update(_truco_update(3, _discard_view(), _discard_secret(["1-3"])))
	_check(table._shown["reveal"].is_empty() and table._call_text.is_empty(), "the next match starts clean")
	table.apply_update(_truco_update(2, _discard_view(), _discard_secret(["1-3"])))
	_check(table._shown["reveal"].is_empty(), "also if its count comes round to the old one")
	table.queue_free()
	await create_timer(0.2).timeout


## What sets Relâmpago and Bloqueio apart is kept by the table: the two clocks and who passed.
func _test_mode_looks() -> void:
	var table: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	var board := ".".repeat(64)
	board[45] = "w"
	board[18] = "b"
	var view := {"mode": "relampago", "white": 0, "black": 1, "board": board, "lastMove": null}
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": 0, "turnSeats": [1],
		"turnMsLeft": 9000, "seats": [{"seat": 0, "name": "a", "connected": true, "bankMs": 102000},
			{"seat": 1, "name": "b", "connected": true, "bankMs": 9400}]})))
	table.apply_update(Messages.parse(JSON.stringify(
			{"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "secret": null, "animate": false})))
	var said: int = table._turn_at
	_check(table._time_left(1, said + 2000) == 7000, "the running clock counts down from what the hub said")
	_check(table._time_left(0, said + 2000) == 102000, "the other one stands at its bank")
	_check(table._side_at("bottom_note") == "w" and table._side_at("top_note") == "b", "each clock at its own end")
	table.apply_result({"result": {}})
	var stopped: int = table._time_left(1, said + 60000)
	_check(stopped > 0 and stopped <= 9000, "the clock stops at the result")
	# Seat 1 resigns, so the hub takes it off the table; seat 0 is still there, with nothing left.
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": 0, "turnSeats": [],
		"seats": [{"seat": 0, "name": "a", "connected": true, "bankMs": 0}]})))
	_check(table._time_left(1, said) < 0, "a seat nobody holds has no time to show")
	_check(table._time_left(0, said) == 0, "a held seat that ran out reads zero")
	table.queue_free()

	table = load("res://domino/domino.tscn").instantiate()
	root.add_child(table)
	var domino := {"mode": "block", "round": 1, "chain": [[6, 6]], "ends": [6, 6], "boneyard": 14, "scores": [],
		"players": [{"seat": 0, "tiles": 7, "out": false}, {"seat": 1, "tiles": 6, "out": false}], "passed": [1]}
	# A table that was just loaded: nothing to remember, the view says it.
	var update := {"v": 1, "type": "update", "seq": 1, "view": domino, "animate": false, "secret": null, "events": []}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._view["passed"] == [1], "who passed comes with the view")
	domino.erase("passed")
	update.merge({"seq": 2}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._seq == 2 and table._view["passed"] == [], "a view without the field still draws")
	await create_timer(0.3).timeout
	table.queue_free()
	await create_timer(0.3).timeout


func _test_messages() -> void:
	var update := {
		"v": 1, "type": "update", "seq": 3, "view": {}, "events": [], "secret": null, "animate": false,
	}
	_check(Messages.parse(JSON.stringify(update)).get("seq") == 3, "a valid update parses")
	var table := {"v": 1, "type": "table", "yourSeat": null, "seats": [], "turnSeats": [0], "turnMsLeft": 5}
	_check(Messages.parse(JSON.stringify(table)).get("turnSeats") == [0], "a spectator table parses")

	var malformed: Array = [
		null, 7, "", "not json", "[]", "{}",
		JSON.stringify({"type": "load", "gameId": "domino", "mode": "draw"}),
		JSON.stringify({"v": 2, "type": "load", "gameId": "domino", "mode": "draw"}),
		JSON.stringify({"v": 1, "type": "nope"}),
		JSON.stringify({"v": 1, "type": "load", "gameId": 1, "mode": "draw"}),
		JSON.stringify(update.merged({"seq": -1}, true)),
		JSON.stringify(update.merged({"seq": 1.5}, true)),
		JSON.stringify(update.merged({"events": [1]}, true)),
		JSON.stringify(update.merged({"secret": {}}, true)),
		JSON.stringify(table.merged({"seats": [{"seat": 0}]}, true)),
		JSON.stringify({"v": 1, "type": "settings", "sfxVolume": 1, "musicVolume": 1}),
		JSON.stringify({"v": 1, "type": "result", "result": {"reason": "normal"}}),
	]
	for payload: Variant in malformed:
		_check(Messages.parse(payload).is_empty(), "ignored: %s" % str(payload))


func _test_model() -> void:
	var secret := {"seq": 1, "view": {"hand": [[2, 5]]}, "legal": [{"type": "play", "tile": [2.0, 5.0], "end": "left"}]}
	var parsed := Model.secret(secret)
	# The intent goes back to a strict server: exact keys, integers.
	_check(JSON.stringify(parsed["legal"][0], "", false) == '{"type":"play","tile":[2,5],"end":"left"}', "intent shape")
	_check(Model.secret({"view": {"hand": [[7, 0]]}, "legal": null}).is_empty(), "a pip above 6 is refused")
	_check(Model.secret({"view": {"hand": []}, "legal": [{"type": "play"}]}).is_empty(), "a broken intent is refused")


func _test_chain_layout() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var tiles: Array = []
	for a in 7:
		for b in range(a, 7):
			tiles.append([a, b])
	# The chain areas of the two compositions. The shorter ones sit behind a two-row hand (9 tiles or more),
	# which leaves at most 18 of the 28 tiles for the chain.
	var areas := [[DominoTable.WIDE["chain"], 40.0, 28], [Rect2(96, 64, 564, 238), 40.0, 18],
			[Rect2(8, 56, 364, 296), 32.0, 28], [Rect2(8, 56, 364, 240), 32.0, 18],
			[DominoTable.TALL_PAIRS_CHAIN, 32.0, 28]]
	for run in 60:
		for i in range(tiles.size() - 1, 0, -1):
			var j := random.randi_range(0, i)
			var held: Array = tiles[i]
			tiles[i] = tiles[j]
			tiles[j] = held
		var length := 28 if run % 3 == 0 else random.randi_range(1, 28)
		var anchor: int = [0, length - 1, length / 2, random.randi_range(0, length - 1)][run % 4]
		for entry: Array in areas:
			var chain := tiles.slice(0, mini(length, entry[2]))
			var area: Rect2 = entry[0]
			var layout := ChainLayout.layout(chain, anchor, area, entry[1])
			var rects: Array[Rect2] = [layout["left"], layout["right"]]
			for piece: Dictionary in layout["tiles"]:
				rects.append(ChainLayout.rect_of(piece["center"], piece["axis"], piece["width"]))
			var context := "run %d, %d tiles, anchor %d, area %s" % [run, chain.size(), anchor, area.size]
			_check(layout["scale"] >= 0.6, "scale stays at 60%% or more (%s)" % context)
			for i in rects.size():
				_check(area.grow(0.5).encloses(rects[i]), "inside the area (%s)" % context)
				for j in i:
					_check(not rects[i].grow(-0.5).intersects(rects[j].grow(-0.5)), "no overlap (%s)" % context)
			if _failures:
				return


func _test_hand_layout() -> void:
	for wide: bool in [true, false]:
		var max_width := 780.0 if wide else 368.0
		for count in range(1, 22):
			var hand := HandLayout.layout(count, wide, max_width / 2.0, max_width, 444.0 if wide else 438.0)
			var width: float = hand["width"]
			var rects: Array[Rect2] = []
			for slot: Vector2 in hand["slots"]:
				rects.append(Rect2(slot - Vector2(width / 2.0, width), Vector2(width, width * 2.0)))
			_check(rects.size() == count, "one slot per tile")
			for i in rects.size():
				_check(rects[i].position.x >= -0.5 and rects[i].end.x <= max_width + 0.5, "hand fits (%d)" % count)
				for j in i:
					_check(not rects[i].grow(-0.5).intersects(rects[j].grow(-0.5)), "hand tiles apart (%d)" % count)


func _test_path_choice() -> void:
	# One simple move, and three captures from the same square sharing the first landing.
	var paths := [[0, 9], [2, 16, 34, 52], [2, 16, 34, 48], [2, 16, 30, 44]]
	_check(PathChoice.starts(paths) == [0, 2], "starts")
	_check(PathChoice.tap(paths, [0], 9) == {"move": [0, 9]}, "a simple move completes on its square")
	_check(PathChoice.options(paths, [2]) == {"way": [2, 16], "forks": [34, 30]}, "shared run, then the forks")
	_check(PathChoice.tap(paths, [2], 16) == {"prefix": [2]}, "a shared square chooses nothing")
	_check(PathChoice.tap(paths, [2], 34) == {"prefix": [2, 16, 34]}, "a shared fork narrows")
	_check(PathChoice.tap(paths, [2, 16, 34], 48) == {"move": [2, 16, 34, 48]}, "the last fork completes")
	_check(PathChoice.tap(paths, [2], 30) == {"prefix": [2, 16, 30]}, "a unique branch shows its way")
	_check(PathChoice.tap(paths, [2, 16, 30], 44) == {"move": [2, 16, 30, 44]}, "its last square completes")
	_check(PathChoice.tap(paths, [2], 52) == {}, "beyond a fork is not offered yet")
	_check(PathChoice.tap(paths, [2], 63) == {}, "another square means nothing")
	_check(PathChoice.drop(paths, [2], 52) == {"move": [2, 16, 34, 52]}, "a drop on a unique end plays it")
	var same_end := [[2, 16, 34], [2, 20, 34]]
	_check(PathChoice.drop(same_end, [2], 34) == {}, "a drop on a shared end does not guess")
	var twice := [[0, 18, 36], [0, 18, 36]]
	_check(PathChoice.tap(twice, [0], 36) == {"move": [0, 18, 36]}, "a repeated path is one choice")


func _test_orientation() -> void:
	_check(Geometry.cell(0, false) == Vector2i(0, 7), "white sees a1 at the bottom left")
	_check(Geometry.cell(0, true) == Vector2i(7, 0), "black sees a1 at the top right")
	_check(Geometry.cell(63, true) == Vector2i(0, 7), "black sees h8 at the bottom left")
	for flipped: bool in [false, true]:
		for square in 64:
			var at := Geometry.center(square, flipped, Vector2(16, 76), 43.4)
			_check(Geometry.square_at(at, flipped, Vector2(16, 76), 43.4) == square, "square %d round trip" % square)
	_check(Geometry.square_at(Vector2(0, 0), false, Vector2(16, 76), 43.4) == -1, "off the board")


func _test_ghost_ball() -> void:
	var straight := Aim.ghost({0: Vector2(400, 500), 3: Vector2(900, 500)}, 0.0)
	_check(straight["target"] == 3 and straight["point"].is_equal_approx(Vector2(824, 500)), "stops one diameter short")
	_check(straight["path_end"].is_equal_approx(Vector2(900 + Aim.PATH, 500)), "the target goes straight on")
	var nearest := Aim.ghost({0: Vector2(400, 500), 3: Vector2(900, 500), 5: Vector2(700, 500)}, 0.0)
	_check(nearest["target"] == 5, "the first ball on the line is the one touched")
	var cut := Aim.ghost({0: Vector2(400, 500), 3: Vector2(900, 553.74)}, 0.0)
	_check(absf(cut["point"].distance_to(Vector2(900, 553.74)) - 76.0) < 0.01, "a cut shot touches at one diameter")
	var past := Aim.ghost({0: Vector2(400, 500), 3: Vector2(900, 600), 4: Vector2(100, 500)}, 0.0)
	_check(past["target"] == -1 and past["point"].is_equal_approx(Vector2(1962, 500)), "misses, and stops at the cushion")
	var near_rail := Aim.ghost({0: Vector2(1600, 500), 3: Vector2(1900, 500)}, 0.0)
	_check(near_rail["path_end"].is_equal_approx(Vector2(2000, 500)), "the path ends at the edge of the cloth")
	_check(is_equal_approx(Aim.first_aim({0: Vector2(0, 0), 2: Vector2(900, 0), 3: Vector2(0, 100)}, [2, 3]), PI / 2.0),
			"first aim at the nearest ball that may be touched")


func _test_tracks() -> void:
	var keys := PackedVector3Array([Vector3(100, 10, 20), Vector3(200, 110, 20), Vector3(400, 110, 220)])
	_check(Tracks.sample(keys, 0.0) == Vector2(10, 20), "still before the first key")
	_check(Tracks.sample(keys, 150.0).is_equal_approx(Vector2(60, 20)), "half way between two keys")
	_check(Tracks.sample(keys, 200.0) == Vector2(110, 20), "on a key")
	_check(Tracks.sample(keys, 300.0).is_equal_approx(Vector2(110, 120)), "on the next segment")
	_check(Tracks.sample(keys, 9000.0) == Vector2(110, 220), "stays after the last key")
	_check(Tracks.departure(keys).is_equal_approx(Vector2(1000, 0)), "leaves at this speed")
	_check(Tracks.departure(PackedVector3Array([Vector3(0, 1, 1)])) == Vector2.ZERO, "a ball that never moves")


func _test_touch_to_intent() -> void:
	var shot := Aim.shot(TAU + 0.5, 0.58349, Vector2(0.25, -0.5), -1)
	_check(shot.keys() == ["type", "angle", "power", "spin"], "no pocket key unless one is called")
	_check(is_equal_approx(shot["angle"], 0.5) and shot["power"] == 0.583, "angle wrapped, power rounded")
	_check(Aim.shot(0.0, 1.0, Vector2.ZERO, 4)["calledPocket"] == 4, "called pocket")
	# The server refuses a point outside the unit circle, and 32-bit floats round upwards.
	for step in 360:
		var rim := Aim.spin(Vector2.from_angle(deg_to_rad(step)) * 999.0, 80.0)
		var sent: Dictionary = Aim.shot(0.0, 0.5, rim, -1)["spin"]
		_check(sent["x"] * sent["x"] + sent["y"] * sent["y"] <= 1.0 + 1e-9, "spin inside the circle at %d" % step)
	_check(Aim.spin(Vector2(0, -40), 80.0) == Vector2(0, 0.5), "up on screen is follow")
	_check(Aim.power(319.0, 319.0, 711.0) == 0.0 and Aim.power(900.0, 319.0, 711.0) == 1.0, "power is clamped")
	_check(Aim.power(325.0, 319.0, 711.0) == 0.0, "back near zero cancels")
	_check(is_equal_approx(Aim.fine(0.0, 2), deg_to_rad(0.5)), "fine steps of a quarter degree")
	_check(Aim.place(Vector2(300.4, 499.6)) == {"type": "place", "x": 300, "y": 500}, "place in whole units")
	var balls := {0: Vector2(100, 100), 1: Vector2(400, 500)}
	_check(Aim.spot_is_free(Vector2(100, 100), balls, "anywhere"), "the cue ball does not block itself")
	_check(not Aim.spot_is_free(Vector2(460, 500), balls, "anywhere"), "on top of a ball")
	_check(not Aim.spot_is_free(Vector2(20, 500), balls, "anywhere"), "over a cushion")
	_check(not Aim.spot_is_free(Vector2(600, 100), balls, "kitchen"), "past the head string")
	_check(Aim.spot_is_free(Vector2(300, 500), balls, "d") and not Aim.spot_is_free(Vector2(300, 700), balls, "d"),
			"inside the D only")
	for wide: bool in [true, false]:
		var to_design := PoolTable.sim_to_design(wide)
		var at := Vector2(1234, 321)
		_check((to_design.affine_inverse() * (to_design * at)).is_equal_approx(at), "touch round trip")
	_check((PoolTable.sim_to_design(false) * Vector2(2000, 0)).y > (PoolTable.sim_to_design(false) * Vector2.ZERO).y,
			"on a narrow screen the table is turned: its length runs down")


## The hub's frames of a phone lying down give 396x390 and 620x390: the panel is read there, with the table as large as
## before; the other canvases keep the drawing's own metrics.
func _test_pool_panel() -> void:
	for canvas: Vector2 in [Vector2(396, 390), Vector2(620, 390)]:
		var fitted := PoolTable.fitted(canvas)
		var size: Vector2 = fitted["size"]
		var unit := minf(canvas.x / size.x, canvas.y / size.y)
		var own: Vector2 = PoolTable.WIDE["size"]
		_check(is_equal_approx(unit, minf(canvas.x / own.x, canvas.y / own.y)), "the table keeps its size at %s" % canvas)
		_check(fitted["font"] * unit >= PoolTable.PANEL_PIXELS, "the panel is read at %s" % canvas)
		for rect: Rect2 in fitted["trays"] + fitted["versus"] + [fitted["sequence"]]:
			_check(rect.end.y <= size.y, "the strip is inside the composition at %s" % canvas)
	for canvas: Vector2 in [Vector2(1024, 528), Vector2(1120, 708), Vector2(390, 652)]:
		_check(PoolTable.fitted(canvas) == PoolTable.metrics(canvas.x >= canvas.y), "%s keeps the drawing's metrics" % canvas)


func _test_pool_parsing() -> void:
	var view := {
		"mode": "bola-8", "balls": [{"n": 0.0, "x": 500.0, "y": 500.0}], "ballInHand": null, "groups": null,
		"scores": [],
	}
	_check(PoolModel.view(view).get("ball_in_hand") == "", "a pool view parses")
	_check(PoolModel.view(view.merged({"balls": []}, true)).is_empty(), "a view without the cue ball")
	_check(PoolModel.view(view.merged({"ballInHand": "roof"}, true)).is_empty(), "an unknown ball in hand")
	var event := {"type": "shot", "durationMs": 10.0, "tracks": [{"n": 0.0, "keys": [[0.0, 1.0, 2.0], [10.0, 3.0, 4.0]]}]}
	_check(PoolModel.shot([event]).get("tracks", []).size() == 1, "a shot parses")
	event["tracks"][0]["keys"] = [[10.0, 1.0, 2.0], [0.0, 3.0, 4.0]]
	_check(PoolModel.shot([event]).get("tracks", [{}])[0].get("keys", []).size() == 1, "a key out of order is left out")


func _test_seats() -> void:
	var players := [{"seat": 0}, {"seat": 1}, {"seat": 2}, {"seat": 3}]
	var order := Seats.order(players, 1).map(func(player: Dictionary) -> int: return player["seat"])
	_check(order == [1, 2, 3, 0], "own seat first, then the playing order")
	for wide: bool in [true, false]:
		var places := Seats.places(3, wide)
		var right: Vector2 = places[0]["center"]
		var across: Vector2 = places[1]["center"]
		var left: Vector2 = places[2]["center"]
		_check(left.x < across.x and across.x < right.x, "next player right, partner across, previous left")


func _test_duplas() -> void:
	var teams := [{"seats": [0, 2], "score": 3}, {"seats": [1, 3], "score": 1}]
	var ordered := Duplas.teams_in_order(teams, 3)
	_check(ordered == [{"seats": [3, 1], "score": 1}, {"seats": [0, 2], "score": 3}], "the bottom seat's team first")
	_check(Duplas.headline("out", "la_e_lo", "Bia") == "Bia bateu lá e lô", "the way of going out is named")
	_check(Duplas.headline("blocked", "", "") == "Mesa fechada", "a blocked hand names nobody")
	_check(Duplas.award(2, "Você + Bia") == "+2 para Você + Bia", "points and who got them")
	_check(Duplas.award(0, "") == "Empate: ninguém pontua", "a tie gives nothing")


## The pairs table takes a whole hand ending from parsed messages, and the reveal closes on a tap.
func _test_duplas_table() -> void:
	var view := {
		"mode": "duplas", "round": 1, "chain": [[6, 6]], "boneyard": 0, "scores": [],
		"players": [0, 1, 2, 3].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 6, "out": false}),
		"teams": [{"team": 0, "seats": [0, 2], "score": 0}, {"team": 1, "seats": [1, 3], "score": 0}],
	}
	_check(Model.view(view.merged({"teams": [{"seats": [0, 2]}]}, true)).is_empty(), "a team without score is refused")
	var table: Node2D = load("res://domino/domino.tscn").instantiate()
	var failures: Array[String] = []
	table.failed.connect(func(message: String) -> void: failures.append(message))
	root.add_child(table)
	var update := {
		"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false,
		"secret": {"seq": 1, "view": {"hand": [[1, 2]]}, "legal": null},
	}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	update["seq"] = 2
	update["view"] = view.merged({"round": 2, "chain": []}, true)
	update["events"] = [{
		"type": "round_end", "reason": "out", "winners": [2, 0], "points": 2, "knock": "carroca",
		"hands": [0, 1, 2, 3].map(func(seat: int) -> Dictionary:
			return {"seat": seat, "tiles": [] if seat == 2 else [[3, 4]], "pips": 0 if seat == 2 else 7}),
	}]
	table.apply_update(Messages.parse(JSON.stringify(update)))
	await process_frame
	await process_frame
	_check(failures.is_empty(), "the pairs view is accepted")
	_check(table._reveal.get("points") == 2 and table._reveal.get("knock") == "carroca", "the hand's end is kept")
	table._press_at(table._reveal_panel().get_center())
	_check(table._reveal.is_empty(), "a tap closes the reveal, over the next hand")
	table.queue_free()
	await _test_hand_ending(view)
	_test_match_ending(view)


## The closing tile is seen before the next hand, and the result outlives the next player's move.
func _test_hand_ending(view: Dictionary) -> void:
	_check(Duplas.closed_chain([[6, 6]], [3, 6], "right") == [[6, 6], [6, 3]], "turned to meet on the right")
	_check(Duplas.closed_chain([[6, 6]], [6, 3], "left") == [[3, 6], [6, 6]], "and on the left")
	var table: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 1, "turnSeats": [2], "seats": [0, 1, 2, 3].map(
			func(seat: int) -> Dictionary: return {"seat": seat, "name": "P%d" % seat, "connected": true})})
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false, "secret": null}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	for wide: bool in [true, false]:
		table._wide = wide
		var chips: Dictionary = table._chips()
		_check(chips.keys() == [2, 3, 0], "chips follow the playing order from the bottom seat")
		_check(chips[0]["center"].x < chips[3]["center"].x and chips[3]["center"].x < chips[2]["center"].x,
				"next on the right, partner across")
	update.merge({"seq": 2, "animate": true, "view": view.merged({"round": 2, "chain": []}, true), "events": [
		{"type": "play", "seat": 2, "tile": [6, 1], "end": "right"},
		{"type": "round_end", "reason": "out", "winners": [2, 0], "points": 1, "knock": "simples",
			"hands": [{"seat": 2, "tiles": [], "pips": 0}]},
	]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._view["chain"] == [[6, 6], [6, 1]] and not table._reveal_shown,
			"the finished chain stays, with the closing tile")
	await create_timer(table.MOVE + table.CLOSE_HOLD + 0.1).timeout
	_check(table._view["round"] == 2 and table._reveal_shown, "then the next hand, under the result")
	update.merge({"seq": 3, "view": view.merged({"round": 2, "chain": [[5, 5]]}, true),
			"events": [{"type": "play", "seat": 0, "tile": [5, 5], "end": "right"}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._reveal_shown and not table._reveal.is_empty(), "the opener's play does not close the result")
	table._close_reveal(table._reveal_id)
	_check(table._reveal.is_empty(), "its time does")
	_check(table._name_fit(0, 15.0, 4000.0) == "P0", "a short name is whole")
	table._names[0] = "x".repeat(40)
	_check(table._name_fit(0, 15.0, 4000.0) == "x".repeat(32) + "…", "a cut name says so")
	table.queue_free()


func _test_trays() -> void:
	var view := {"mode": "bola-8", "groups": [{"seat": 0, "group": "solids"}, {"seat": 1, "group": "stripes"}]}
	var trays := Modes.trays(view, [0, 1, 2, 8, 9, 10, 11, 12, 13, 14, 15], 1)
	_check(trays[0]["seat"] == 1 and trays[0]["group"] == "stripes" and trays[0]["left"] == 7, "own group first")
	_check(trays[1]["left"] == 2, "balls left to pot")
	var down: Array = trays[1]["balls"].filter(func(ball: Dictionary) -> bool: return ball["down"])
	_check(down.map(func(ball: Dictionary) -> int: return ball["n"]) == [3, 4, 5, 6, 7], "the pocketed ones")
	var open := Modes.trays({"mode": "bola-8", "groups": []}, [0, 1, 8, 9], 0)
	_check(open.size() == 1 and open[0]["group"] == "open" and open[0]["balls"].size() == 12,
			"an open table keeps one row with what is down, the 8 apart")
	var nine := Modes.versus({"mode": "bola-9", "fouls": [{"seat": 0, "value": 0}, {"seat": 1, "value": 2}],
			"scores": [], "ball_on": 3}, [0, 3, 9], 1)
	_check(nine["players"].map(func(player: Dictionary) -> Array: return [player["seat"], player["note"]])
			== [[1, "2 faltas: a 3ª perde"], [0, "sem faltas"]], "own fouls first, with the warning")
	_check(nine["balls"].size() == 9 and nine["balls"].filter(func(ball: Dictionary) -> bool: return ball["on"]).map(
			func(ball: Dictionary) -> int: return ball["n"]) == [3], "nine balls, the next one marked")
	var seven := Modes.versus({"mode": "regra-brasileira", "scores": [{"seat": 0, "value": 1}, {"seat": 1, "value": 7}],
			"fouls": [], "ball_on": 2}, [0, 2], null)
	_check(seven["players"][0]["note"] == "1 ponto" and seven["players"][1]["note"] == "7 pontos", "points by name")
	_check(seven["balls"].size() == 7, "seven balls in Regra brasileira")
	_check(Modes.foul_line("scratch", "") == "Sua falta: a branca caiu", "own foul")
	_check(Modes.foul_line("no_rail", "Bia") == "Falta de Bia: nenhuma bola foi à tabela", "the other's foul")
	_check(Modes.foul_line("rebreak", "Bia") == "Saída repetida", "a break taken again is no foul")


## Turned any other way a 6 reads as a 9.
func _test_ball_at_rest() -> void:
	var ball: Node2D = load("res://pool/ball.gd").new()
	root.add_child(ball)
	ball.radius = 10.0
	ball.roll(Vector2(13, 7))
	ball.roll(Vector2(-4, 21))
	ball.face_up(0.0)
	_check(ball._turn.is_equal_approx(Basis.IDENTITY), "a ball at rest shows its number upright")
	ball.queue_free()


func _test_live_aim() -> void:
	var live := LiveAim.new()
	var first := LiveAim.preview(1.0, 0.0, Vector2.ZERO, Vector2.INF)
	var second := LiveAim.preview(1.1, 0.5, Vector2.ZERO, Vector2.INF)
	_check(first.keys() == ["angle", "power", "spin"], "no cue key unless it is being placed")
	_check(LiveAim.preview(0.0, 0.0, Vector2.ZERO, Vector2(10.4, 20.6))["cue"] == {"x": 10, "y": 21}, "cue spot")
	_check(live.to_send(first, 1000) == first, "a new aim is sent")
	_check(live.to_send(second, 1199).is_empty(), "not twice within 200 ms")
	_check(live.to_send(second, 1200) == second, "the change goes out after that")
	_check(live.to_send(second, 5000).is_empty(), "nothing when nothing changed")
	_check(not live.receive({"angle": "left", "power": 0, "spin": {"x": 0, "y": 0}}), "a malformed aim is refused")
	_check(live.receive({"angle": 3.1, "power": 0.0, "spin": {"x": 0, "y": 0}}), "an aim is taken")
	live.receive({"angle": -3.1, "power": 1.0, "spin": {"x": 0, "y": 0}})
	live.step(0.05, false)
	_check(absf(live.shown["angle"]) > 3.1, "it eases the short way round")
	for i in 60:
		live.step(0.05, false)
	_check(is_equal_approx(live.shown["angle"], -3.1) and live.shown["power"] == 1.0, "and arrives")
	live.reset()
	_check(live.shown.is_empty(), "the next update clears it")
	var message := {"v": 1, "type": "preview", "seq": 2, "seat": 1, "preview": {}}
	_check(Messages.parse(JSON.stringify(message)).get("seat") == 1, "a preview message parses")
	_check(Messages.parse(JSON.stringify(message.merged({"preview": 3}, true))).is_empty(), "a broken one is ignored")


## The other seat's aim is shown for this update only; a late one is dropped.
func _test_pool_table() -> void:
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	var failures: Array[String] = []
	table.failed.connect(func(message: String) -> void: failures.append(message))
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": []})
	var view := {
		"mode": "bola-8", "balls": [{"n": 0, "x": 450, "y": 500}, {"n": 3, "x": 900, "y": 500}], "ballInHand": null,
		"groups": [{"seat": 0, "group": "solids"}, {"seat": 1, "group": "stripes"}], "scores": [],
	}
	var update := {"v": 1, "type": "update", "seq": 4, "view": view, "events": [], "secret": null, "animate": false}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	var aim := {"angle": 1.0, "power": 0.4, "spin": {"x": 0.0, "y": 0.0}}
	table.apply_preview({"seq": 3, "seat": 1, "preview": aim})
	_check(table._live.shown.is_empty(), "a preview of an older update is dropped")
	table.apply_preview({"seq": 4, "seat": 1, "preview": aim})
	_check(table._live.shown.get("power") == 0.4, "the other seat's aim is shown")
	await process_frame
	update["seq"] = 5
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._live.shown.is_empty(), "and cleared by the next update")
	await process_frame
	_check(failures.is_empty(), "the pool view is accepted")
	table.queue_free()
	await _test_pool_moments()


## A foul is told until the next shot, the drawn ring of a pocket calls it, and a result ends the "next ball".
func _test_pool_moments() -> void:
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": []})
	var view := {"mode": "bola-9", "balls": [{"n": 0, "x": 450, "y": 500}, {"n": 3, "x": 900, "y": 500}],
		"ballInHand": null, "scores": [], "fouls": [{"seat": 0, "count": 0}, {"seat": 1, "count": 1}], "ballOn": 3}
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "animate": false,
		"events": [{"type": "foul", "seat": 1, "code": "scratch"}],
		"secret": {"seq": 1, "view": null, "legal": {"shot": true, "place": false, "targets": [3], "mustCallPocket": true}}}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._foul == {"seat": 1, "code": "scratch"}, "the foul is kept to be told")
	table.scale = Vector2.ONE # the headless window is tiny, and the finger reach would swallow the whole ring
	var cloth: Node2D = table.get_node("Cloth")
	var pocket: Vector2 = cloth.transform * PoolTable.POCKET_SPOTS[5]
	var in_ring: Vector2 = Vector2(-1, -1).normalized() * table.POCKET_RING * cloth.scale.x
	_check(table._pocket_under(pocket + in_ring) == 5, "the edge of the drawn ring calls the pocket")
	var angle: float = table._angle
	table._press_at(pocket + in_ring)
	_check(table._pocket == 5 and table._angle == angle, "and does not turn the cue")
	_check(table._wide, "the headless table is the landscape one")
	table._press_at(cloth.transform * PoolTable.POCKET_SPOTS[4] + Vector2(0, table.POCKET_RING * cloth.scale.x - 0.5))
	_check(table._pocket == 4 and table._drag != "power", "the foot of the middle ring is not the power bar")
	update["secret"]["legal"]["place"] = true
	table.apply_update(Messages.parse(JSON.stringify(update)))
	table._press_at(pocket)
	_check(table._pocket == 5 and table._drag != "place", "with ball in hand a pocket is still called")
	update["secret"]["legal"]["place"] = false
	update.merge({"seq": 2, "events": []}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(not table._foul.is_empty(), "an update without a shot keeps the foul in sight")
	table.apply_result({"result": {}})
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._finished, "the result ends the match, also when the same step comes again")
	update.merge({"seq": 3}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(not table._finished and table._foul.is_empty(), "a rematch starts clean")
	await process_frame
	table.queue_free()
	await _test_punished()


## Regra brasileira: the colours that cost a foul are marked for whoever shoots, and only until the shot.
func _test_punished() -> void:
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": []})
	var view := {"mode": "regra-brasileira", "balls": [{"n": 0, "x": 450, "y": 500}, {"n": 2, "x": 900, "y": 500},
		{"n": 5, "x": 1000, "y": 500}], "ballInHand": null, "scores": [], "ballOn": 2}
	var legal := {"shot": true, "place": false, "targets": [2, 5], "punished": [5], "mustCallPocket": false}
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "animate": false, "events": [],
		"secret": {"seq": 1, "view": null, "legal": legal}}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._risky() == [5], "the punished colour is marked")
	var theirs := update.duplicate()
	theirs.merge({"seq": 2, "secret": null}, true)
	table.apply_update(Messages.parse(JSON.stringify(theirs)))
	_check(table._risky().is_empty(), "not while the other seat plays")
	update["seq"] = 3
	update["secret"]["seq"] = 3
	table.apply_update(Messages.parse(JSON.stringify(update)))
	table.apply_result({"result": {}})
	_check(table._risky().is_empty(), "nor after the result")
	legal.erase("punished")
	_check(PoolModel.secret({"legal": legal})["legal"]["punished"] == [], "the other modes send none")
	legal["punished"] = ["5"]
	_check(PoolModel.secret({"legal": legal}).is_empty(), "a punished list that is not of balls is refused")
	await process_frame
	table.queue_free()



func _test_shot_sounds() -> void:
	var track := func(keys: Array, pocket := -1) -> Dictionary:
		var packed := PackedVector3Array()
		for key: Array in keys:
			packed.append(Vector3(key[0], key[1], key[2]))
		return {"keys": packed, "pocket": pocket}
	# As the server sends them: a still ball's first key is the blow that moves it.
	var heard := ShotSounds.of({
		0: track.call([[0, 500, 500], [100, 700, 500], [200, 800, 500], [260, 800, 500]]),
		1: track.call([[200, 876, 500], [450, 1962, 500], [750, 1500, 500]]),
		2: track.call([[0, 300, 300], [325, 40, 40]], 0),
	})
	_check(heard.map(func(entry: Dictionary) -> String: return entry["sound"]) == ["ball", "pocket", "rail"],
			"a meeting on a sample's time, a pot and a rail, in time order")
	_check(heard[0]["at"] == 200 and heard[0]["strength"] > 0.3, "the meeting is as loud as the faster ball")
	var rack := {
		0: track.call([[0, 500, 500], [200, 800, 500]]),
		1: track.call([[200, 876, 500], [300, 1100, 500], [400, 1100, 500]]),
		2: track.call([[260, 952, 500], [300, 1100, 560], [400, 1100, 560]]),
		3: track.call([[300, 1176, 500], [500, 1500, 500]]),
	}
	var sounds_of := func(entry: Dictionary) -> String: return entry["sound"]
	var broken := ShotSounds.of(rack, true).map(sounds_of)
	_check(broken.count("break") == 1 and broken[0] == "break",
			"a full rack's first contact breaks once: %s" % str(broken))
	_check(not ShotSounds.of(rack).map(sounds_of).has("break"), "no break once the rack is open")
	var rolling := ShotSounds.of({
		4: track.call([[0, 300, 500], [100, 400, 500], [200, 500, 500]]),
		5: track.call([[0, 376, 500], [100, 476, 500], [200, 576, 500]]),
	})
	_check(rolling.is_empty(), "two balls rolling on together are not heard at every sample")
	var straight := ShotSounds.of({
		6: track.call([[0, 100, 500], [100, 300, 500], [200, 330, 500]]),
		7: track.call([[0, 376, 500], [100, 376, 500], [200, 540, 500]]),
	})
	_check(straight.any(func(entry: Dictionary) -> bool: return entry["sound"] == "ball" and entry["at"] == 100),
			"a straight-on blow is heard though nothing turns")
	var resting := ShotSounds.of({3: track.call([[0, 40, 500], [1555, 40, 500]])})
	_check(resting.is_empty(), "a ball that lies against a rail is silent")


## Volume zero is silence, a hushed delay never plays, and a shot is heard at the hub's volume.
func _test_sounds() -> void:
	var sounds := Sounds.new()
	var played: Array[String] = []
	sounds.played.connect(func(sound: String) -> void: played.append(sound))
	root.add_child(sounds)
	for sound: String in Sounds.STREAMS:
		sounds.play(sound)
	_check(played.size() == Sounds.STREAMS.size(), "every sound has a stream that plays")
	played.clear()
	sounds.volume = 0.0
	sounds.play("tile")
	sounds.volume = 1.0
	sounds.play("ball", 0.05)
	sounds.hush()
	await create_timer(0.15).timeout
	_check(played.is_empty(), "nothing at volume zero, nothing after a hush")
	sounds.play("points")
	sounds.volume = 0.0
	_check(not sounds._voices.any(func(voice: AudioStreamPlayer) -> bool: return voice.playing), "muting stops a clip")
	played.clear()
	sounds.queue_free()

	var rack: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(rack)
	rack._sounds.played.connect(func(sound: String) -> void: played.append(sound))
	var full := {"mode": "bola-8", "breaking": true, "ballInHand": null, "scores": [], "fouls": [], "groups": [],
			"balls": [{"n": 0, "x": 500, "y": 500}, {"n": 1, "x": 876, "y": 500}]}
	var shot := {"v": 1, "type": "update", "seq": 1, "view": full, "events": [], "animate": false, "secret": null}
	rack.apply_update(Messages.parse(JSON.stringify(shot)))
	shot.merge({"seq": 2, "animate": true, "view": full.merged({"breaking": false}, true),
			"events": [{"type": "shot", "seat": 0, "durationMs": 400, "tracks": [
				{"n": 0, "keys": [[0, 500, 500], [200, 800, 500]], "pocket": null},
				{"n": 1, "keys": [[200, 876, 500], [400, 1100, 500]], "pocket": null}]}]}, true)
	rack.apply_update(Messages.parse(JSON.stringify(shot)))
	await create_timer(1.0).timeout
	_check(played.count("break") == 1 and not played.has("ball"), "the table breaks a full rack: %s" % str(played))
	played.clear()
	rack.queue_free()

	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	table._sounds.played.connect(func(sound: String) -> void: played.append(sound))
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.5})
	var view := {
		"mode": "bola-8", "balls": [{"n": 0, "x": 450, "y": 500}], "ballInHand": null, "groups": [], "scores": [],
	}
	table.apply_update(Messages.parse(JSON.stringify({
		"v": 1, "type": "update", "seq": 1, "view": view, "secret": null, "animate": true,
		"events": [{"type": "shot", "seat": 1, "durationMs": 100,
				"tracks": [{"n": 0, "keys": [[0, 450, 500], [100, 700, 500]]}]}],
	})))
	await create_timer(0.3).timeout # the cue's blow
	_check(played == ["strike"] and table._sounds.volume == 0.5, "the shot is heard at the hub's volume")
	table.queue_free()
	await create_timer(0.3).timeout # the audio server lets go of stopped voices a moment later


## A piece is heard when it lands, what it took when it reaches the tray, then the crowning.
func _test_checkers_sounds() -> void:
	var board := ".".repeat(64)
	board[45] = "w"
	board[54] = "b"
	var view := {"mode": "brasileira", "white": 0, "black": 1, "board": board, "lastMove": null}
	var table: Node2D = load("res://checkers/checkers.tscn").instantiate()
	root.add_child(table)
	var played: Array[String] = []
	table._sounds.played.connect(func(sound: String) -> void: played.append(sound))
	# The match goes on: a crowning that ended it would leave the end to speak alone.
	table.apply_table(Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": null, "turnSeats": [1],
		"seats": []})))
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "secret": null, "animate": false}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	var after := ".".repeat(64)
	after[63] = "W"
	update.merge({"seq": 2, "view": view.merged({"board": after}, true), "animate": true,
		"events": [{"type": "move", "seat": 0, "path": [45, 63], "captured": [54], "promoted": true}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(played.is_empty(), "nothing is heard while the piece is in the air")
	await create_timer(1.0).timeout
	_check(played.size() == 3 and played.has("man_move") and played.has("man_take") and played.back() == "crown",
			"landing and capture, then the crown: %s" % str(played))
	played.clear()
	table._sound_move({"path": [45, 27, 9, 27], "captured": [36, 18, 18]}, 0.0, false, false)
	_check(played == ["man_move", "man_take", "man_chain", "man_chain"],
			"a chain from the second jump: %s" % str(played))
	table.queue_free()
	await create_timer(0.3).timeout


## A tile is heard when it lands, not when the update arrives.
func _test_domino_sounds() -> void:
	var view := {
		"mode": "draw", "chain": [[6, 6]], "boneyard": 14, "scores": [],
		"players": [0, 1].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 6, "out": false}),
	}
	var table: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(table)
	var played: Array[String] = []
	table._sounds.played.connect(func(sound: String) -> void: played.append(sound))
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "secret": null, "animate": false}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	update.merge({"seq": 2, "view": view.merged({"chain": [[6, 6], [6, 1]]}, true), "animate": true,
		"events": [{"type": "play", "seat": 1, "tile": [6, 1], "end": "right"}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(played.is_empty(), "the tile is not heard before it lands")
	await create_timer(0.5).timeout
	_check(played == ["tile"], "the tile is heard as it lands: %s" % str(played))
	played.clear()
	var double: Array[Dictionary] = [{"type": "play", "seat": 1, "tile": [6, 6], "end": "left"}]
	table._sound_events(double, 0.0, 0.0, false)
	_check(played == ["double"], "a double sounds as one: %s" % str(played))
	table.queue_free()
	await create_timer(0.3).timeout


## The last hand's result goes away with a rematch, and a table opened right after a hand still closes its own.
func _test_match_ending(view: Dictionary) -> void:
	var ended := {"type": "round_end", "reason": "out", "winners": [0, 2], "points": 1, "knock": "simples",
		"hands": [{"seat": 0, "tiles": [], "pips": 0}]}
	var update := {"v": 1, "type": "update", "seq": 9, "view": view.merged({"round": 5}, true), "events": [ended],
		"secret": null, "animate": false}
	var table: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(table)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._reveal_shown and not table._reveal_closes, "the last hand's result stays")
	update.merge({"seq": 1, "view": view.merged({"chain": []}, true), "events": []}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	_check(table._reveal.is_empty(), "until the rematch arrives")
	table.queue_free()

	var late: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(late)
	update.merge({"seq": 4, "view": view.merged({"round": 2, "chain": []}, true), "events": [ended]}, true)
	late.apply_update(Messages.parse(JSON.stringify(update)))
	_check(late._reveal_shown and late._reveal_closes, "a late entry's panel closes by itself too")
	late.queue_free()
