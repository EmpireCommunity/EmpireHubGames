extends RefCounted
## When a shot makes noise, read from the server's track: the keys two balls share when they meet, a key
## against a rail, and the last key of a potted ball. A still ball's track starts with the blow that moves it,
## and a blow may fall on the time of a plain sample, so a blow is told by what the ball does there. Pure.

const Table := preload("res://pool/geometry.gd")
const TURN := 0.15 # radians; a sampled ball going straight stays under this despite the rounding
const MOVED := 8.0 # sim units; too short a step has no reliable direction or speed
const JOLT := 0.25 # of the speed; cloth friction takes less than this between two samples
const TOUCH := 3.0 # sim units of slack, for the rounding of the keys
const SLOW := 80.0 # sim units a second; anything slower is not heard
const FULL := 2500.0 # the speed of a blow at full volume
const GAP_MS := 40 # the same sound twice within this is one sound
const MOST := 40
const RACK_MS := 150 # the break's take already holds the clicks of the rack this long


## tracks: ball number -> {keys, pocket}. Returns [{at: ms, sound, strength}] in time order. From a full rack
## (breaking) the first meeting of balls is the "break".
static func of(tracks: Dictionary, breaking := false) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var meetings := {} # ms -> [{at, speed, turned, first}]
	for n: int in tracks:
		var keys: PackedVector3Array = tracks[n]["keys"]
		var potted: bool = tracks[n]["pocket"] >= 0
		# The cue ball's first key is the start of the shot; a potted ball's last is the drop.
		for i in range(1 if n == 0 else 0, keys.size() - (1 if potted else 0)):
			var ms := int(keys[i].x)
			var at := Vector2(keys[i].y, keys[i].z)
			var speed := 0.0
			if i > 0:
				var seconds := maxf(keys[i].x - keys[i - 1].x, 1.0) / 1000.0
				speed = at.distance_to(Vector2(keys[i - 1].y, keys[i - 1].z)) / seconds
			if not meetings.has(ms):
				meetings[ms] = []
			meetings[ms].append({"at": at, "speed": speed, "turned": _turned(keys, i), "first": i == 0})
		if potted:
			found.append({"at": int(keys[keys.size() - 1].x), "sound": "pocket", "strength": 1.0})
	for ms: int in meetings:
		var here: Array = meetings[ms]
		for i in here.size():
			var at: Vector2 = here[i]["at"]
			var speed: float = here[i]["speed"]
			var met := false
			for j in here.size():
				if i != j and at.distance_to(here[j]["at"]) <= 2.0 * Table.BALL_RADIUS + TOUCH \
						and (here[i]["turned"] or here[j]["turned"]):
					met = true
					speed = maxf(speed, here[j]["speed"])
			var edge := Table.BALL_RADIUS + TOUCH
			var railed: bool = here[i]["turned"] and not here[i]["first"] \
					and (at.x <= edge or at.y <= edge or at.x >= Table.SIZE.x - edge or at.y >= Table.SIZE.y - edge)
			if (met or railed) and speed >= SLOW:
				found.append({"at": ms, "sound": "ball" if met else "rail", "strength": clampf(speed / FULL, 0.15, 1.0)})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	var heard: Array[Dictionary] = []
	var last := {} # sound -> ms
	for entry in found:
		if entry["at"] - last.get(entry["sound"], -GAP_MS) >= GAP_MS and heard.size() < MOST:
			last[entry["sound"]] = entry["at"]
			heard.append(entry)
	var first := heard.filter(func(entry: Dictionary) -> bool: return entry["sound"] == "ball")
	if breaking and not first.is_empty():
		var at: int = first[0]["at"]
		first[0]["sound"] = "break"
		heard = heard.filter(func(entry: Dictionary) -> bool:
			return entry["sound"] != "ball" or entry["at"] >= at + RACK_MS)
	return heard


## Whether the ball starts, stops, turns or suddenly changes speed at this key. Its last one is only where it came to rest.
static func _turned(keys: PackedVector3Array, i: int) -> bool:
	if i == 0:
		return true
	if i == keys.size() - 1:
		return false
	var before := Vector2(keys[i].y - keys[i - 1].y, keys[i].z - keys[i - 1].z)
	var after := Vector2(keys[i + 1].y - keys[i].y, keys[i + 1].z - keys[i].z)
	if before.length() < MOVED:
		return false
	if after.length() < 1.0 or absf(before.angle_to(after)) > TURN:
		return true
	if after.length() < MOVED:
		return false
	# A straight-on blow keeps the direction and changes the speed.
	var into := before.length() * 1000.0 / (keys[i].x - keys[i - 1].x)
	var out := after.length() * 1000.0 / (keys[i + 1].x - keys[i].x)
	return absf(into - out) > maxf(into * JOLT, SLOW)
