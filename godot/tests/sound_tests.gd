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


static func _choice(check: Callable) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 289
	for count in [2, 5]:
		var last := -1
		var repeated := false
		var out := {}
		for i in 200:
			var take := Sounds.next_take(random, count, last)
			repeated = repeated or take == last
			out[take] = true
			last = take
		check.call(not repeated, "no take twice in a row of %d" % count)
		check.call(out.size() == count and out.keys().max() == count - 1, "all %d takes come out" % count)
	check.call(Sounds.next_take(random, 1, 0) == 0, "a lone take plays again")

	var table := {"a": [], "a.soft": [], "a.mid": [], "a.hard": [], "a.left": [], "a.left.hard": [], "b": []}
	for edge: Array in [[Sounds.SOFT_BELOW - 0.01, "a.soft"], [Sounds.SOFT_BELOW, "a.mid"],
			[Sounds.HARD_FROM - 0.01, "a.mid"], [Sounds.HARD_FROM, "a.hard"]]:
		check.call(Sounds.key_for(table, "a", edge[0]) == edge[1], "%s at strength %.2f" % [edge[1], edge[0]])
	check.call(Sounds.key_for(table, "a", 1.0, "left") == "a.left.hard", "a variant by strength")
	check.call(Sounds.key_for(table, "a", 0.1, "left") == "a.left", "a variant without that band")
	check.call(Sounds.key_for(table, "a", 0.1, "right") == "a.soft", "an unknown variant falls back to the band")
	check.call(Sounds.key_for(table, "b", 0.1, "left") == "b", "nothing of its own falls back to the plain key")
