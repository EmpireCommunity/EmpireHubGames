extends RefCounted
## Parsing of the truco view, seat view, legal intents and events (rules/truco types). Pure.
## It checks shapes only: what is legal is whatever the server says.

const Messages := preload("res://bridge/messages.gd")
const Cards := preload("res://shared/cards.gd")

const VALUES := [1, 3, 6, 9, 12]
const PHASES := ["play", "raise", "eleven", "over"]


static func _is_card(value: Variant) -> bool:
	return value is String and Cards.parse(value)["kind"] == "french"


## A card, or "" for one face down; null when it is neither.
static func _face(value: Variant) -> Variant:
	if value == null:
		return ""
	return value if _is_card(value) else null


## A side (0 or 1), -1 for a tie, or null when it is neither.
static func _side(value: Variant) -> Variant:
	if value == null:
		return -1
	return int(value) if Messages.is_natural(value) and value <= 1 else null


static func _value(value: Variant) -> int:
	return int(value) if Messages.is_natural(value) and VALUES.has(int(value)) else 0


## {mode, hand, vira, manilha, value, raise, raisedBy, phase, iron, turn, players, trick, tricks, points,
## teams} or {}. raise is {} when none waits; turn is -1 when nobody has to play.
static func view(value: Dictionary) -> Dictionary:
	if not value.get("mode") is String or not Messages.is_natural(value.get("hand")) or not _is_card(value.get("vira")) \
			or not value.get("manilha") is String or _value(value.get("value")) == 0 or not value.get("phase") in PHASES \
			or not value.get("iron") is bool or not value.get("players") is Array or not value.get("trick") is Array \
			or not value.get("tricks") is Array or not value.get("sides") is Array:
		return {}
	var players: Array[Dictionary] = []
	for entry: Variant in value["players"]:
		if not entry is Dictionary or not Messages.is_natural(entry.get("seat")) \
				or not Messages.is_natural(entry.get("cards")):
			return {}
		players.append({"seat": int(entry["seat"]), "cards": mini(int(entry["cards"]), 3)})
	var trick: Array[Dictionary] = []
	for entry: Variant in value["trick"]:
		if not entry is Dictionary or not Messages.is_natural(entry.get("seat")) or not entry.has("card") \
				or _face(entry["card"]) == null:
			return {}
		trick.append({"seat": int(entry["seat"]), "card": _face(entry["card"])})
	var tricks: Array[int] = []
	for entry: Variant in value["tricks"]:
		if _side(entry) == null:
			return {}
		tricks.append(_side(entry))
	var points := [0, 0]
	var teams := [[], []]
	for entry: Variant in value["sides"]:
		if not entry is Dictionary or _side(entry.get("side")) == null or entry.get("side") == null \
				or not Messages.is_natural(entry.get("points")) or not entry.get("seats") is Array:
			return {}
		var side := int(entry["side"])
		points[side] = int(entry["points"])
		for seat: Variant in entry["seats"]:
			if not Messages.is_natural(seat):
				return {}
			teams[side].append(int(seat))
	var raise := {}
	if value.get("raise") != null:
		var asked: Variant = value["raise"]
		if not asked is Dictionary or not Messages.is_natural(asked.get("by")) or _value(asked.get("to")) == 0:
			return {}
		raise = {"by": int(asked["by"]), "to": _value(asked["to"])}
	var turn: Variant = value.get("turn")
	if turn != null and not Messages.is_natural(turn):
		return {}
	return {
		"mode": value["mode"], "hand": int(value["hand"]), "vira": value["vira"], "manilha": value["manilha"].left(2),
		"value": _value(value["value"]), "raise": raise, "raisedBy": _side(value.get("raisedBy")),
		"phase": value["phase"], "iron": value["iron"], "turn": -1 if turn == null else int(turn),
		"players": players, "trick": trick, "tricks": tricks, "points": points, "teams": teams,
	}


## {hand: [card or ""], partner: [card], legal} from a SeatSecret, or {} when malformed. A null legal offers
## nothing.
static func secret(value: Dictionary) -> Dictionary:
	var seat_view: Variant = value.get("view")
	if not seat_view is Dictionary or not seat_view.get("hand") is Array or seat_view["hand"].size() > 3:
		return {}
	var hand: Array[String] = []
	for entry: Variant in seat_view["hand"]:
		if _face(entry) == null:
			return {}
		hand.append(_face(entry))
	var partner: Array[String] = []
	var shown: Variant = seat_view.get("partner", [])
	if not shown is Array or shown.size() > 3:
		return {}
	for entry: Variant in shown:
		if not _is_card(entry):
			return {}
		partner.append(entry)
	var legal := _legal(value.get("legal"))
	if legal.is_empty():
		return {}
	return {"hand": hand, "partner": partner, "legal": legal}


## {play: [index], cover, raise: 0 when none, answer, decide}, or {} when malformed.
static func _legal(value: Variant) -> Dictionary:
	if value == null:
		return {"play": [], "cover": false, "raise": 0, "answer": false, "decide": false}
	if not value is Dictionary or not value.get("play") is Array or not value.get("cover") is bool \
			or not value.get("answer") is bool or not value.get("decide") is bool or not value.has("raise"):
		return {}
	var play: Array[int] = []
	for index: Variant in value["play"]:
		if not Messages.is_natural(index) or index > 2:
			return {}
		play.append(int(index))
	var raise := 0
	if value["raise"] != null:
		raise = _value(value["raise"])
		if raise == 0:
			return {}
	return {"play": play, "cover": value["cover"], "raise": raise, "answer": value["answer"], "decide": value["decide"]}


## The events the table animates, in order; anything else is skipped.
static func events(value: Array) -> Array[Dictionary]:
	var parsed: Array[Dictionary] = []
	for entry: Dictionary in value:
		var seat: int = int(entry["seat"]) if Messages.is_natural(entry.get("seat")) else -1
		match entry["type"]:
			"deal":
				if _is_card(entry.get("vira")) and Messages.is_natural(entry.get("first")):
					parsed.append({"type": "deal", "vira": entry["vira"], "first": int(entry["first"])})
			"play":
				if seat >= 0 and entry.has("card") and _face(entry["card"]) != null:
					parsed.append({"type": "play", "seat": seat, "card": _face(entry["card"])})
			"trick":
				if _side(entry.get("winner")) != null:
					parsed.append({"type": "trick", "winner": _side(entry.get("winner")), "seat": seat})
			"raise":
				if seat >= 0 and _value(entry.get("to")) > 0:
					parsed.append({"type": "raise", "seat": seat, "to": _value(entry["to"])})
			"accept":
				if seat >= 0 and _value(entry.get("value")) > 0:
					parsed.append({"type": "accept", "seat": seat, "value": _value(entry["value"])})
			"run":
				if seat >= 0:
					parsed.append({"type": "run", "seat": seat})
			"eleven":
				if _side(entry.get("side")) != null and entry.get("play") is bool:
					parsed.append({"type": "eleven", "side": _side(entry.get("side")), "play": entry["play"]})
			"hand_end":
				if _side(entry.get("winner")) != null and Messages.is_natural(entry.get("points")):
					parsed.append({"type": "hand_end", "winner": _side(entry.get("winner")),
							"points": int(entry["points"])})
	return parsed
