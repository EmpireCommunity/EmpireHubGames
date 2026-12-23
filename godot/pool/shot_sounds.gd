extends RefCounted
## When a shot makes noise, read from the server's track: the keys two balls share when they meet, a key
## against a rail, and the last key of a potted ball. Pure.

const Table := preload("res://pool/geometry.gd")
const SAMPLE_MS := 100 # rules/pool KEY_EVERY_MS: a key on a multiple of it is a plain sample, not a blow
const TOUCH := 3.0 # sim units of slack, for the rounding of the keys
const SLOW := 80.0 # sim units a second; anything slower is not heard
const FULL := 2500.0 # the speed of a blow at full volume
const GAP_MS := 40 # the same sound twice within this is one sound
const MOST := 40


## tracks: ball number -> {keys, pocket}. Returns [{at: ms, sound, strength}] in time order.
static func of(tracks: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var blows := {} # ms -> [{at, speed}]
	for n: int in tracks:
		var keys: PackedVector3Array = tracks[n]["keys"]
		# A potted ball's last key is the drop, not a blow.
		for i in range(1, keys.size() - (1 if tracks[n]["pocket"] >= 0 else 0)):
			var ms := int(keys[i].x)
			if ms % SAMPLE_MS == 0:
				continue
			var at := Vector2(keys[i].y, keys[i].z)
			var seconds := maxf(keys[i].x - keys[i - 1].x, 1.0) / 1000.0
			var speed := at.distance_to(Vector2(keys[i - 1].y, keys[i - 1].z)) / seconds
			if not blows.has(ms):
				blows[ms] = []
			blows[ms].append({"at": at, "speed": speed})
		if tracks[n]["pocket"] >= 0:
			found.append({"at": int(keys[keys.size() - 1].x), "sound": "pocket", "strength": 1.0})
	for ms: int in blows:
		var here: Array = blows[ms]
		for i in here.size():
			var at: Vector2 = here[i]["at"]
			var speed: float = here[i]["speed"]
			var met := false
			for j in here.size():
				if i != j and at.distance_to(here[j]["at"]) <= 2.0 * Table.BALL_RADIUS + TOUCH:
					met = true
					speed = maxf(speed, here[j]["speed"])
			var edge := Table.BALL_RADIUS + TOUCH
			var railed := at.x <= edge or at.y <= edge or at.x >= Table.SIZE.x - edge or at.y >= Table.SIZE.y - edge
			if (met or railed) and speed >= SLOW:
				found.append({"at": ms, "sound": "ball" if met else "rail", "strength": clampf(speed / FULL, 0.15, 1.0)})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	var heard: Array[Dictionary] = []
	var last := {} # sound -> ms
	for entry in found:
		if entry["at"] - last.get(entry["sound"], -GAP_MS) >= GAP_MS and heard.size() < MOST:
			last[entry["sound"]] = entry["at"]
			heard.append(entry)
	return heard
