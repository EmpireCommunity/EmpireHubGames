extends RefCounted
## The sounds of the tables: every take has its level, and a full house keeps what matters.

const Sounds := preload("res://shared/sounds.gd")


static func run(root: Node, check: Callable) -> void:
	for key: String in Sounds.STREAMS:
		check.call(Sounds.STREAMS[key].all(func(take: Array) -> bool: return take[1] <= 0.0), "no take is boosted: " + key)
		check.call(Sounds.STREAMS.has(key.get_slice(".", 0)), "a plain key to fall back to: " + key)
	_choice(check)
	_round2(root, check)
	_extras(root, check)
	check.call(Sounds.key_for(Sounds.STREAMS, "shuffle.cards", 1.0) == "shuffle.cards", "cards are not shuffled as tiles")
	for take: Array in Sounds.STREAMS["shuffle.cards"]:
		var seconds: float = take[0].get_length()
		check.call(seconds <= preload("res://shared/card_deck.gd").SHUFFLE + 0.01, "over with the riffle: %.2f s" % seconds)

	var sounds := Sounds.new()
	var played: Array[String] = []
	sounds.played.connect(func(sound: String) -> void: played.append(sound))
	root.add_child(sounds)
	for i in Sounds.VOICES:
		sounds.play("tile")
	sounds.play("win")
	check.call(played.back() == "win", "a result takes a voice from a tile")
	for i in Sounds.VOICES - 1:
		sounds.play("loss")
	played.clear()
	sounds.play("tile")
	check.call(played.is_empty(), "a tile does not cut a result")
	sounds.volume = 0.0
	sounds.queue_free()
	_crowding(root, check)


static func _choice(check: Callable) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 289
	for count in [2, 5]:
		var takes := range(count).map(func(_i: int) -> Array: return [null, 0.0])
		var last := -1
		var repeated := false
		var out := {}
		for i in 200:
			var take := Sounds.next_take(random, takes, last)
			repeated = repeated or take == last
			out[take] = true
			last = take
		check.call(not repeated, "no take twice in a row of %d" % count)
		check.call(out.size() == count and out.keys().max() == count - 1, "all %d takes come out" % count)
	check.call(Sounds.next_take(random, [[null, 0.0]], 0) == 0, "a lone take plays again")

	var thirds := 0
	var before := -1
	for i in 2000:
		before = Sounds.next_take(random, Sounds.STREAMS["tile"], before)
		thirds += int(before == 2)
	check.call(thirds > 850 and thirds < 1000, "the third tile is about half of them: %d of 2000" % thirds)

	var table := {"a": [], "a.soft": [], "a.mid": [], "a.hard": [], "a.left": [], "a.left.hard": [], "b": []}
	for edge: Array in [[Sounds.SOFT_BELOW - 0.01, "a.soft"], [Sounds.SOFT_BELOW, "a.mid"],
			[Sounds.HARD_FROM - 0.01, "a.mid"], [Sounds.HARD_FROM, "a.hard"]]:
		check.call(Sounds.key_for(table, "a", edge[0]) == edge[1], "%s at strength %.2f" % [edge[1], edge[0]])
	check.call(Sounds.key_for(table, "a", 1.0, "left") == "a.left.hard", "a variant by strength")
	check.call(Sounds.key_for(table, "a", 0.1, "left") == "a.left", "a variant without that band")
	check.call(Sounds.key_for(table, "a", 0.1, "right") == "a.soft", "an unknown variant falls back to the band")
	check.call(Sounds.key_for(table, "b", 0.1, "left") == "b", "nothing of its own falls back to the plain key")


## The soft and hard blows are apart at half strength, a hand is shuffled once, and the two knocks are domino's.
static func _round2(root: Node, check: Callable) -> void:
	for sound: String in ["ball", "strike"]:
		check.call(Sounds.key_for(Sounds.STREAMS, sound, Sounds.HARD_FROM - 0.01) == sound, "a soft " + sound)
		check.call(Sounds.key_for(Sounds.STREAMS, sound, Sounds.HARD_FROM) == sound + ".hard", "a hard " + sound)
	check.call(Sounds.key_for(Sounds.STREAMS, "knock", 1.0) == "knock", "the other tables keep their knock")

	var table: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(table)
	var played: Array[String] = []
	table._sounds.played.connect(func(sound: String) -> void: played.append(sound))
	var view := {"mode": "block", "round": 1, "chain": [], "boneyard": 14,
			"players": [0, 1].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 7, "out": false})}
	var update := {"v": 1, "type": "update", "seq": 1, "events": [], "animate": true, "view": view, "secret": null}
	table.apply_update(update)
	check.call(played.count("shuffle") == 1, "a new hand is shuffled: %s" % str(played))
	update.merge({"seq": 2, "events": [{"type": "pass", "seat": 0}]}, true)
	table.apply_update(update)
	check.call(played.count("shuffle") == 1, "once a hand")
	check.call(table._sounds._last.has("knock.domino"), "a domino pass is the tile's two knocks")
	update.merge({"seq": 3, "events": [], "view": view.merged({"round": 2}, true)}, true)
	table.apply_update(update)
	check.call(played.count("shuffle") == 2, "and again for the next hand")
	table._sounds.volume = 0.0
	table.queue_free()


## The break keeps its voice through a shot's worth of blows, a chain of captures is all heard, and one roll
## at a time.
static func _crowding(root: Node, check: Callable) -> void:
	var sounds := Sounds.new()
	var played: Array[String] = []
	sounds.played.connect(func(sound: String) -> void: played.append(sound))
	root.add_child(sounds)
	sounds.play("strike", 0.0, 1.0)
	sounds.play("break")
	for i in 40:
		sounds.play("ball" if i % 2 else "rail")
	var breaks: Array = Sounds.STREAMS["break"].map(func(take: Array) -> AudioStream: return take[0])
	check.call(sounds._voices.any(func(voice: AudioStreamPlayer) -> bool:
			return voice.playing and voice.stream in breaks), "the blows after it do not cut the break")
	sounds.play("pocket_roll")
	sounds.play("pocket_roll")
	check.call(played.count("pocket_roll") == 1, "never two rolls at once")
	played.clear()
	sounds.play("man_move")
	sounds.play("man_take")
	for i in 11:
		sounds.play("man_chain")
	check.call(played.size() == 13, "a whole chain of captures is heard: %d" % played.size())
	sounds.volume = 0.0
	sounds.queue_free()


## A take left out of the pack is added only from the very bytes its entry names.
static func _extras(root: Node, check: Callable) -> void:
	# The decoder that plays them measures them, the length included.
	for key: String in Sounds.EXTRA:
		for row: Array in Sounds.EXTRA[key]:
			var bytes := FileAccess.get_file_as_bytes(
					ProjectSettings.globalize_path("res://").path_join("../sounds-extra/" + str(row[0])))
			check.call(Fetch._decoded(row, HTTPRequest.RESULT_SUCCESS, 200, bytes) != null, "accepted: " + str(row[0]))

	var path := "../sounds-extra/" + str(Sounds.EXTRA["break"][0][0])
	var good := FileAccess.get_file_as_bytes(ProjectSettings.globalize_path("res://").path_join(path))
	var entry: Array = Sounds.EXTRA["break"][0]
	var changed := good.duplicate()
	changed[good.size() / 2] ^= 1
	var success := HTTPRequest.RESULT_SUCCESS
	for case: Array in [
		["one byte changed", success, 200, changed],
		["a cut file", success, 200, good.slice(0, good.size() - 10)],
		["a page instead of the file", success, 200, "<!doctype html>".to_utf8_buffer()],
		["not found", success, 404, PackedByteArray()],
		["a timeout", HTTPRequest.RESULT_TIMEOUT, 0, PackedByteArray()],
	]:
		var refused := Fetch.new({"break": [entry]})
		refused.done(case[1], case[2], case[3])
		check.call(Sounds.live["break"].size() == 1, "today's takes stay: " + case[0])
		refused.free()

	var fetch := Fetch.new({"break": [entry], "new_moment": [entry]})
	root.add_child(fetch)
	fetch.origin = "https://hub.example"
	fetch.volume = 1.0
	check.call(fetch.asked.is_empty(), "nothing is asked for before a table is drawn")
	fetch._drawn = true
	fetch.volume = 0.0
	check.call(fetch.asked.is_empty(), "nor at no volume")

	var sounds := Sounds.new()
	var played: Array[String] = []
	sounds.played.connect(func(sound: String) -> void: played.append(sound))
	root.add_child(sounds)
	sounds.play("new_moment")
	check.call(played.is_empty() and not sounds._voices.any(func(voice: AudioStreamPlayer) -> bool:
			return voice.playing), "a moment whose file has not come is silent and takes no voice")

	fetch.volume = 1.0
	check.call(fetch.asked == ["https://hub.example/godot/" + str(entry[0])], "one at a time: %s" % str(fetch.asked))
	fetch.done(success, 200, good)
	check.call(Sounds.live["break"].size() == 2 and Sounds.live["break"][1][1] == entry[3], "the right bytes are added")
	check.call(Sounds.STREAMS["break"].size() == 1, "beside the pack's, not in it")
	fetch.done(success, 200, good)
	sounds.play("new_moment")
	check.call(played == ["new_moment"], "and heard once it has come")

	var bad: Array = ["../x.ogg", entry[1], entry[2], 0.0]
	var tired := Fetch.new({"break": [bad, entry, entry, entry, entry]})
	root.add_child(tired)
	tired.origin = "https://hub.example"
	tired._drawn = true
	tired.volume = 1.0
	for i in Fetch.GIVE_UP_AFTER:
		tired.done(success, 404, PackedByteArray())
	check.call(tired.asked.size() == Fetch.GIVE_UP_AFTER, "three failures in a row stop it, a bad name is never asked")

	var slow := Fetch.new({"break": [entry, entry]})
	root.add_child(slow)
	slow.origin = "https://hub.example"
	slow._drawn = true
	slow.volume = 1.0
	slow.done(HTTPRequest.RESULT_TIMEOUT, 0, PackedByteArray())
	check.call(slow.asked.size() == 1, "nothing more is asked for after a timeout")

	var here := Fetch.new()
	root.add_child(here)
	here._drawn = true
	here.volume = 1.0
	check.call(here.origin == "" and here.asked.is_empty(), "outside the web nothing is asked for")

	sounds.volume = 0.0
	for node: Node in [sounds, fetch, tired, slow, here]:
		node.queue_free()
	Sounds.live = Sounds.STREAMS.duplicate(true)


class Fetch extends "res://shared/sound_fetch.gd":
	var asked: Array[String] = []

	func _send(url: String, _size: int) -> Error:
		asked.append(url)
		return OK
