extends RefCounted
## The sounds of the tables: every take has its level, and a full house keeps what matters.

const Sounds := preload("res://shared/sounds.gd")


static func run(root: Node, check: Callable) -> void:
	for key: String in Sounds.STREAMS:
		check.call(Sounds.STREAMS[key].all(func(take: Array) -> bool: return take[1] <= 0.0), "no take is boosted: " + key)
		check.call(Sounds.STREAMS.has(key.get_slice(".", 0)), "a plain key to fall back to: " + key)
	_choice(check)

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
