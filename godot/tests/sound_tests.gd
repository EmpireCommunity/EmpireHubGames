extends RefCounted
## The sounds of the tables: every take has its level, and a full house keeps what matters.

const Sounds := preload("res://shared/sounds.gd")


static func run(root: Node, check: Callable) -> void:
	for sound: String in Sounds.STREAMS:
		var gains: Array = Sounds.GAINS.get(sound, [])
		check.call(gains.size() == Sounds.STREAMS[sound].size(), "a level for each take of " + sound)
		check.call(gains.all(func(db: float) -> bool: return db <= 0.0), "no take is boosted: " + sound)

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
