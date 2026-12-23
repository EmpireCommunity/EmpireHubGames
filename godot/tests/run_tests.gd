extends SceneTree
## Headless tests of the pure parsing and layout code:
##   godot --headless --path godot --script res://tests/run_tests.gd

const Messages := preload("res://bridge/messages.gd")
const Model := preload("res://domino/model.gd")
const ChainLayout := preload("res://domino/chain_layout.gd")
const HandLayout := preload("res://domino/hand_layout.gd")
const PathChoice := preload("res://checkers/path_choice.gd")
const Geometry := preload("res://checkers/geometry.gd")

var _failures := 0


func _init() -> void:
	_test_messages()
	_test_model()
	_test_chain_layout()
	_test_hand_layout()
	_test_path_choice()
	_test_orientation()
	print("FAILED: %d" % _failures if _failures else "OK")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + what)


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
	var areas := [[Rect2(60, 44, 600, 316), 40.0, 28], [Rect2(60, 44, 600, 258), 40.0, 18],
			[Rect2(8, 56, 364, 296), 32.0, 28], [Rect2(8, 56, 364, 240), 32.0, 18]]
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
