extends RefCounted
## Parsing of the ludo view, legal pawns and events (games.md section 4). Pure.
## It checks shapes only: what is legal is whatever the server says.

const Messages := preload("res://bridge/messages.gd")

const EVENTS := ["roll", "move", "capture", "pass", "eliminated"]


static func _within(value: Variant, low: int, high: int) -> bool:
	return Messages.is_int(value) and value >= low and value <= high


static func _player(entry: Variant) -> Dictionary:
	if not entry is Dictionary or not Messages.is_natural(entry.get("seat")) or not _within(entry.get("colour"), 0, 3) \
			or not entry.get("pawns") is Array or entry["pawns"].size() < 1 or entry["pawns"].size() > 4 \
			or not entry.get("out") is bool:
		return {}
	var pawns: Array = []
	for pos: Variant in entry["pawns"]:
		if not _within(pos, -1, 56):
			return {}
		pawns.append(int(pos))
	return {"seat": int(entry["seat"]), "colour": int(entry["colour"]), "pawns": pawns, "out": entry["out"]}


## {mode, turn, phase, die: 0 when none, players} or {}.
static func view(value: Dictionary) -> Dictionary:
	if not Messages.is_natural(value.get("turn")) or not value.get("phase") in ["roll", "move", "over"] \
			or not value.has("die") or not value.get("players") is Array or value["players"].size() > 4:
		return {}
	var die: Variant = value["die"]
	if die != null and not _within(die, 1, 6):
		return {}
	var players: Array = []
	var colours: Array = []
	for entry: Variant in value["players"]:
		var player := _player(entry)
		if player.is_empty() or colours.has(player["colour"]):
			return {}
		colours.append(player["colour"])
		players.append(player)
	var mode: Variant = value.get("mode")
	return {"mode": mode if mode is String else "", "turn": int(value["turn"]), "phase": value["phase"],
			"die": 0 if die == null else int(die), "players": players}


## {roll, pawns} from a SeatSecret, or {} when malformed. A null legal offers nothing.
static func secret(value: Dictionary) -> Dictionary:
	var offered: Variant = value.get("legal")
	if offered == null:
		return {"roll": false, "pawns": []}
	if not offered is Dictionary or not offered.get("roll") is bool or not offered.get("pawns") is Array:
		return {}
	var pawns: Array = []
	for pawn: Variant in offered["pawns"]:
		if not _within(pawn, 0, 3):
			return {}
		pawns.append(int(pawn))
	return {"roll": offered["roll"], "pawns": pawns}


## The events that can be read, in order, with whole numbers.
static func events(list: Array) -> Array:
	var found: Array = []
	for entry: Dictionary in list:
		if not entry["type"] in EVENTS or not Messages.is_natural(entry.get("seat")):
			continue
		var read := {"type": entry["type"], "seat": int(entry["seat"])}
		match entry["type"]:
			"roll":
				if not _within(entry.get("value"), 1, 6):
					continue
				read["value"] = int(entry["value"])
			"move":
				if not _within(entry.get("pawn"), 0, 3) or not _within(entry.get("from"), -1, 56) \
						or not _within(entry.get("to"), 0, 56):
					continue
				read.merge({"pawn": int(entry["pawn"]), "from": int(entry["from"]), "to": int(entry["to"]),
						"auto": entry.get("auto") == true})
			"capture":
				if not _within(entry.get("pawn"), 0, 3) or not Messages.is_natural(entry.get("victim")):
					continue
				read.merge({"pawn": int(entry["pawn"]), "victim": int(entry["victim"])})
			"pass":
				read["reason"] = "three_sixes" if entry.get("reason") == "three_sixes" else "no_move"
		found.append(read)
	return found


## The player in a seat, or {}.
static func player(players: Array, seat: Variant) -> Dictionary:
	for entry: Dictionary in players:
		if entry["seat"] == seat:
			return entry
	return {}


## Where a pawn goes with the die: -2 when it cannot.
static func destination(pos: int, die: int) -> int:
	if die < 1:
		return -2
	if pos < 0:
		return 0 if die == 6 else -2
	return pos + die if pos + die <= 56 else -2
