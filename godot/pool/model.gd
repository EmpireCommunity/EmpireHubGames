extends RefCounted
## Parsing of the pool view, legal object and shot event (rules/pool types). Pure.
## It checks shapes only: what is legal is whatever the server says.

const Messages := preload("res://bridge/messages.gd")

const MODES: Array[String] = ["bola-8", "bola-9", "regra-brasileira"]
const HANDS: Array[String] = ["anywhere", "kitchen", "d"]
const HIGHEST_BALL := 15
const SPARE_MS := 100.0 # a shot's stated length may pass its last key by this much
const LONGEST_MS := 20_000.0 # no shot of the server runs longer (maxMs in physics.ts)


## {mode, breaking, balls: {n: Vector2 in sim units}, ball_in_hand: "" | "anywhere" | "kitchen" | "d",
##  groups: [{seat, group}], scores: [{seat, value}], fouls: [{seat, value}], ball_on: int or -1} or {}.
static func view(value: Dictionary) -> Dictionary:
	var mode: Variant = value.get("mode")
	var list: Variant = value.get("balls")
	if not mode is String or not mode in MODES or not list is Array:
		return {}
	var balls := {}
	for entry: Variant in list:
		if not entry is Dictionary or not _is_ball(entry.get("n")) or not Messages.is_number(entry.get("x")) \
				or not Messages.is_number(entry.get("y")):
			return {}
		balls[int(entry["n"])] = Vector2(entry["x"], entry["y"])
	if not balls.has(0):
		return {}
	var hand: Variant = value.get("ballInHand")
	if hand != null and not (hand is String and hand in HANDS):
		return {}
	var groups: Array = []
	var offered: Variant = value.get("groups")
	if offered != null:
		if not offered is Array:
			return {}
		for entry: Variant in offered:
			if not entry is Dictionary or not Messages.is_natural(entry.get("seat")) \
					or not entry.get("group") in ["solids", "stripes"]:
				return {}
			groups.append({"seat": int(entry["seat"]), "group": entry["group"]})
	var ball_on: Variant = value.get("ballOn")
	return {
		"mode": mode, "balls": balls, "breaking": value.get("breaking") == true,
		"ball_in_hand": "" if hand == null else hand, "groups": groups,
		"scores": _counts(value.get("scores"), "score"), "fouls": _counts(value.get("fouls"), "count"),
		"ended": value["ended"] if value.get("ended") is String else "",
		"ball_on": int(ball_on) if _is_ball(ball_on) else -1,
	}


static func _is_ball(value: Variant) -> bool:
	return Messages.is_natural(value) and value <= HIGHEST_BALL


static func _counts(value: Variant, key: String) -> Array:
	var counts: Array = []
	if value is Array:
		for entry: Variant in value:
			if entry is Dictionary and Messages.is_natural(entry.get("seat")) and Messages.is_int(entry.get(key)):
				counts.append({"seat": int(entry["seat"]), "value": int(entry[key])})
	return counts


## {legal: {} or {shot, place, targets, punished, must_call}} from a SeatSecret, or {} when malformed.
static func secret(value: Dictionary) -> Dictionary:
	var offered: Variant = value.get("legal")
	if offered == null:
		return {"legal": {}}
	if not offered is Dictionary or not offered.get("shot") is bool or not offered.get("place") is bool \
			or not offered.get("targets") is Array or not offered.get("mustCallPocket") is bool \
			or not offered.get("punished", []) is Array:
		return {}
	var lists := {"targets": [], "punished": []} # punished is optional: only Regra brasileira sends it
	for key: String in lists:
		for n: Variant in offered.get(key, []):
			if not _is_ball(n):
				return {}
			lists[key].append(int(n))
	return {"legal": {
		"shot": offered["shot"], "place": offered["place"], "targets": lists["targets"], "punished": lists["punished"],
		"must_call": offered["mustCallPocket"],
	}}


## The foul in these events as {seat, code}, or {}.
static func foul(events: Array) -> Dictionary:
	for event: Dictionary in events:
		if event["type"] == "foul" and Messages.is_natural(event.get("seat")) and event.get("code") is String:
			return {"seat": int(event["seat"]), "code": event["code"]}
	return {}


## The ball a foul took off the table (Bola 8): {seat (whose it was), n, at}, or {}.
static func removed(events: Array) -> Dictionary:
	for event: Dictionary in events:
		if event["type"] == "removed" and Messages.is_natural(event.get("seat")) and _is_ball(event.get("n")) \
				and Messages.is_number(event.get("x")) and Messages.is_number(event.get("y")):
			return {"seat": int(event["seat"]), "n": int(event["n"]), "at": Vector2(event["x"], event["y"])}
	return {}


## Who was drawn to play the decider of a tie, or -1.
static func tiebreak(events: Array) -> int:
	for event: Dictionary in events:
		if event["type"] == "tiebreak" and Messages.is_natural(event.get("seat")):
			return int(event["seat"])
	return -1


## A called pocket, 0 to 5, or -1.
static func pocket(value: Variant) -> int:
	return int(value) if Messages.is_natural(value) and value <= 5 else -1


## The shot in these events as {duration_ms, called (only when a pocket was), tracks: [{n, keys: [ms, x, y] as Vector3, pocket: -1..5}]}, or {}.
static func shot(events: Array) -> Dictionary:
	for event: Dictionary in events:
		if event["type"] != "shot" or not event.get("tracks") is Array:
			continue
		# A film is never thrown away for one bad part (T-245): what is sound plays.
		var tracks: Array = []
		var last := 0.0
		for track: Variant in event["tracks"]:
			var parsed := _track(track)
			if parsed.is_empty():
				continue
			tracks.append(parsed)
			last = maxf(last, parsed["keys"][parsed["keys"].size() - 1].x)
		var length: Variant = event.get("durationMs")
		# Never shorter than the keys, and a number too big must not hold the table.
		var film := clampf(float(length), last, last + SPARE_MS) if Messages.is_number(length) else last
		var found := {"duration_ms": film, "tracks": tracks}
		if pocket(event.get("calledPocket")) >= 0:
			found["called"] = pocket(event.get("calledPocket"))
		return found
	return {}


## {} when nothing of the track is sound. A key that is not three numbers, or goes back in time, is left out.
static func _track(value: Variant) -> Dictionary:
	if not value is Dictionary or not _is_ball(value.get("n")) or not value.get("keys") is Array:
		return {}
	var keys := PackedVector3Array()
	var last := 0.0
	for key: Variant in value["keys"]:
		if not key is Array or key.size() != 3 or not key.all(Messages.is_number) or key[0] < last \
				or key[0] > LONGEST_MS:
			continue
		last = key[0]
		keys.append(Vector3(key[0], key[1], key[2]))
	if keys.is_empty():
		return {}
	return {"n": int(value["n"]), "keys": keys, "pocket": pocket(value.get("pocket"))}
