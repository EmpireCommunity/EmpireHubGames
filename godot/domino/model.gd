extends RefCounted
## Parsing of the dominoes view, seat view, legal intents and events (rules/domino types). Pure.
## It checks shapes only: what is legal is whatever the server says.

const Messages := preload("res://bridge/messages.gd")


## Identity of a tile, the same in either orientation.
static func key(tile: Array) -> int:
	return mini(tile[0], tile[1]) * 7 + maxi(tile[0], tile[1])


## Returns [a, b] as integers, or an empty Array.
static func tile(value: Variant) -> Array:
	if not value is Array or value.size() != 2:
		return []
	for pip: Variant in value:
		if not Messages.is_natural(pip) or pip > 6:
			return []
	return [int(value[0]), int(value[1])]


static func tiles(value: Variant) -> Variant:
	if not value is Array:
		return null
	var parsed: Array = []
	for entry: Variant in value:
		var one := tile(entry)
		if one.is_empty():
			return null
		parsed.append(one)
	return parsed


## {mode, round, chain, boneyard, players: [{seat, tiles, out}], teams: [{seats, score}], passed: [seat]} or {}.
## Only Duplas has teams and only Bloqueio says who passed.
static func view(value: Dictionary) -> Dictionary:
	var chain: Variant = tiles(value.get("chain"))
	if chain == null or not value.get("mode") is String or not Messages.is_natural(value.get("boneyard")) \
			or not value.get("players") is Array:
		return {}
	var players: Array[Dictionary] = []
	for entry: Variant in value["players"]:
		if not entry is Dictionary or not Messages.is_natural(entry.get("seat")) \
				or not Messages.is_natural(entry.get("tiles")) or not entry.get("out") is bool:
			return {}
		players.append({"seat": int(entry["seat"]), "tiles": mini(int(entry["tiles"]), 28), "out": entry["out"]})
	var teams: Variant = _teams(value.get("teams", []))
	var passed: Variant = _seats(value.get("passed", []))
	if teams == null or passed == null:
		return {}
	var round_number := int(value["round"]) if Messages.is_natural(value.get("round")) else 0
	return {
		"mode": value["mode"], "round": round_number, "chain": chain, "boneyard": int(value["boneyard"]),
		"players": players, "teams": teams, "passed": passed,
	}


## The seats of an Array, or null when it is not one.
static func _seats(value: Variant) -> Variant:
	if not value is Array:
		return null
	var seats: Array[int] = []
	for seat: Variant in value:
		if not Messages.is_natural(seat):
			return null
		seats.append(int(seat))
	return seats


static func _teams(value: Variant) -> Variant:
	if not value is Array:
		return null
	var teams: Array[Dictionary] = []
	for entry: Variant in value:
		if not entry is Dictionary or not entry.get("seats") is Array or not Messages.is_natural(entry.get("score")):
			return null
		var seats: Variant = _seats(entry["seats"])
		if seats == null:
			return null
		teams.append({"seats": seats, "score": int(entry["score"])})
	return teams


## {hand, legal} from a SeatSecret, or {} when malformed. A null legal is an empty list.
static func secret(value: Dictionary) -> Dictionary:
	var seat_view: Variant = value.get("view")
	if not seat_view is Dictionary:
		return {}
	var hand: Variant = tiles(seat_view.get("hand"))
	if hand == null:
		return {}
	var legal: Array[Dictionary] = []
	var offered: Variant = value.get("legal")
	if offered != null:
		if not offered is Array:
			return {}
		for entry: Variant in offered:
			var intent := _intent(entry)
			if intent.is_empty():
				return {}
			legal.append(intent)
	return {"hand": hand, "legal": legal}


## The events this scene draws; anything else is skipped.
static func events(value: Array) -> Array[Dictionary]:
	var parsed: Array[Dictionary] = []
	for entry: Dictionary in value:
		match entry["type"]:
			"play":
				var played := tile(entry.get("tile"))
				if not played.is_empty() and Messages.is_natural(entry.get("seat")) and entry.get("end") in ["left", "right"]:
					parsed.append({"type": "play", "seat": int(entry["seat"]), "tile": played, "end": entry["end"]})
			"draw", "pass", "eliminated":
				if Messages.is_natural(entry.get("seat")):
					parsed.append({"type": entry["type"], "seat": int(entry["seat"])})
			"round_end":
				var ended := _round_end(entry)
				if not ended.is_empty():
					parsed.append(ended)
	return parsed


static func _intent(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}
	match value.get("type"):
		"draw", "pass":
			return {"type": value["type"]}
		"play":
			var played := tile(value.get("tile"))
			if played.is_empty() or not value.get("end") in ["left", "right"]:
				return {}
			return {"type": "play", "tile": played, "end": value["end"]}
	return {}


static func _round_end(entry: Dictionary) -> Dictionary:
	if not entry.get("hands") is Array or not entry.get("winners") is Array or not entry.get("reason") is String:
		return {}
	var hands: Array[Dictionary] = []
	for hand: Variant in entry["hands"]:
		if not hand is Dictionary or not Messages.is_natural(hand.get("seat")) or not Messages.is_natural(hand.get("pips")):
			return {}
		var held: Variant = tiles(hand.get("tiles"))
		if held == null:
			return {}
		hands.append({"seat": int(hand["seat"]), "tiles": held, "pips": int(hand["pips"])})
	var winners: Array[int] = []
	for seat: Variant in entry["winners"]:
		if Messages.is_natural(seat):
			winners.append(int(seat))
	var points := int(entry["points"]) if Messages.is_natural(entry.get("points")) else 0
	var knock: String = entry["knock"] if entry.get("knock") is String else ""
	return {
		"type": "round_end", "reason": entry["reason"], "hands": hands, "winners": winners,
		"points": points, "knock": knock,
	}
