extends RefCounted
## Parsing of the hub -> game messages (contracts.md section 8). Pure: no engine state.
## A malformed message parses to an empty Dictionary and is ignored.

const VERSION := 1


static func parse(payload: Variant) -> Dictionary:
	if not payload is String:
		return {}
	var json := JSON.new()
	if json.parse(payload) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if not is_int(data.get("v")) or int(data["v"]) != VERSION:
		return {}
	match data.get("type"):
		"load":
			return _load(data)
		"table":
			return _table(data)
		"update":
			return _update(data)
		"rejected":
			return _rejected(data)
		"result":
			return _result(data)
		"settings":
			return _settings(data)
		"preview":
			return _preview(data)
	return {}


static func envelope(type: String, fields: Dictionary = {}) -> String:
	var message := {"v": VERSION, "type": type}
	message.merge(fields)
	return JSON.stringify(message)


## JSON numbers arrive as floats; only whole, safe values count as integers.
static func is_int(value: Variant) -> bool:
	if value is int:
		return true
	return value is float and is_finite(value) and value == floorf(value) and absf(value) <= 9007199254740991.0


static func is_natural(value: Variant) -> bool:
	return is_int(value) and value >= 0


static func is_number(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value))


static func _load(data: Dictionary) -> Dictionary:
	if not data.get("gameId") is String or not data.get("mode") is String:
		return {}
	return {"type": "load", "gameId": data["gameId"], "mode": data["mode"]}


static func _table(data: Dictionary) -> Dictionary:
	if not data.has("yourSeat") or not data.get("seats") is Array or not data.get("turnSeats") is Array:
		return {}
	var your_seat: Variant = data["yourSeat"]
	if your_seat != null:
		if not is_natural(your_seat):
			return {}
		your_seat = int(your_seat)
	var seats: Array[Dictionary] = []
	for entry: Variant in data["seats"]:
		if not entry is Dictionary or not is_natural(entry.get("seat")) or not entry.get("name") is String \
				or not entry.get("connected") is bool:
			return {}
		seats.append({"seat": int(entry["seat"]), "name": entry["name"], "connected": entry["connected"],
				"bankMs": _ms(entry.get("bankMs"))})
	var turn_seats: Array[int] = []
	for seat: Variant in data["turnSeats"]:
		if not is_natural(seat):
			return {}
		turn_seats.append(int(seat))
	return {"type": "table", "yourSeat": your_seat, "seats": seats, "turnSeats": turn_seats,
			"turnMsLeft": _ms(data.get("turnMsLeft"))}


## A time in milliseconds; 0 when the hub sent none that makes sense.
static func _ms(value: Variant) -> int:
	return int(value) if is_number(value) and value > 0 else 0


static func _update(data: Dictionary) -> Dictionary:
	if not is_natural(data.get("seq")) or not data.get("view") is Dictionary or not data.get("events") is Array \
			or not data.get("animate") is bool or not data.has("secret"):
		return {}
	var secret: Variant = data["secret"]
	if secret != null and (not secret is Dictionary or not secret.has("view") or not secret.has("legal")):
		return {}
	for event: Variant in data["events"]:
		if not event is Dictionary or not event.get("type") is String:
			return {}
	return {
		"type": "update", "seq": int(data["seq"]), "view": data["view"], "events": data["events"],
		"secret": secret, "animate": data["animate"],
	}


static func _rejected(data: Dictionary) -> Dictionary:
	if not is_natural(data.get("seq")) or not data.get("code") is String:
		return {}
	return {"type": "rejected", "seq": int(data["seq"]), "code": data["code"]}


## Another seat's move being prepared; what is inside belongs to the game.
static func _preview(data: Dictionary) -> Dictionary:
	if not is_natural(data.get("seq")) or not is_natural(data.get("seat")) or not data.get("preview") is Dictionary:
		return {}
	return {"type": "preview", "seq": int(data["seq"]), "seat": int(data["seat"]), "preview": data["preview"]}


static func _result(data: Dictionary) -> Dictionary:
	var result: Variant = data.get("result")
	if not result is Dictionary or not result.get("reason") is String or not result.get("seats") is Array:
		return {}
	for entry: Variant in result["seats"]:
		if not entry is Dictionary or not is_natural(entry.get("seat")) or not entry.get("outcome") is String:
			return {}
	return {"type": "result", "result": result}


static func _settings(data: Dictionary) -> Dictionary:
	if not is_number(data.get("sfxVolume")) or not is_number(data.get("musicVolume")) \
			or not data.get("reducedMotion") is bool:
		return {}
	# How the pieces look on this screen, by game. What is not a name is left out, and the table keeps today's.
	var pieces := {}
	var chosen: Variant = data.get("pieces")
	if chosen is Dictionary:
		for game: String in chosen:
			if chosen[game] is String:
				pieces[game] = chosen[game]
	return {
		"type": "settings", "sfxVolume": float(data["sfxVolume"]), "musicVolume": float(data["musicVolume"]),
		"reducedMotion": data["reducedMotion"], "light": data.get("quality") == "light", # absent means high
		"pieces": pieces,
	}
