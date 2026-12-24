extends RefCounted
## Parsing of the discard game's view, seat view, legal intents and events (rules/discard types). Pure.
## It checks shapes only: what is legal is whatever the server says.

const Messages := preload("res://bridge/messages.gd")
const Cards := preload("res://shared/cards.gd")

const MOST := 108 # the whole deck


static func _is_card(value: Variant) -> bool:
	return value is String and Cards.parse(value)["kind"] in ["discard", "wild"]


static func _colour(value: Variant) -> int:
	return int(value) if Messages.is_natural(value) and value <= 3 else -1


## The cards of an Array, or null when it is not one.
static func _cards(value: Variant) -> Variant:
	if not value is Array or value.size() > MOST:
		return null
	var cards: Array[String] = []
	for card: Variant in value:
		if not _is_card(card):
			return null
		cards.append(card)
	return cards


## {direction, turn, top, colour, pile, drawn, players: [{seat, cards, out}]} or {}.
static func view(value: Dictionary) -> Dictionary:
	if not Messages.is_natural(value.get("turn")) or not _is_card(value.get("top")) or _colour(value.get("colour")) < 0 \
			or not Messages.is_natural(value.get("pile")) or not value.get("drawn") is bool \
			or not value.get("direction") in [1.0, -1.0, 1, -1] or not value.get("players") is Array:
		return {}
	var players: Array[Dictionary] = []
	for entry: Variant in value["players"]:
		if not entry is Dictionary or not Messages.is_natural(entry.get("seat")) \
				or not Messages.is_natural(entry.get("cards")) or not entry.get("out") is bool:
			return {}
		players.append({"seat": int(entry["seat"]), "cards": mini(int(entry["cards"]), MOST), "out": entry["out"]})
	return {
		"turn": int(value["turn"]), "top": value["top"], "colour": _colour(value["colour"]), "pile": int(value["pile"]),
		"drawn": value["drawn"], "direction": int(value["direction"]), "players": players,
	}


## {hand, drawn: card or "", legal: {play: [card], draw, pass}} from a SeatSecret, or {} when malformed.
static func secret(value: Dictionary) -> Dictionary:
	var seat_view: Variant = value.get("view")
	if not seat_view is Dictionary or not seat_view.has("drawn"):
		return {}
	var hand: Variant = _cards(seat_view.get("hand"))
	var drawn: Variant = seat_view["drawn"]
	if hand == null or (drawn != null and not _is_card(drawn)):
		return {}
	var legal := {"play": [], "draw": false, "pass": false}
	var offered: Variant = value.get("legal")
	if offered != null:
		if not offered is Dictionary or not offered.get("draw") is bool or not offered.get("pass") is bool:
			return {}
		var play: Variant = _cards(offered.get("play"))
		if play == null:
			return {}
		legal = {"play": play, "draw": offered["draw"], "pass": offered["pass"]}
	return {"hand": hand, "drawn": "" if drawn == null else drawn, "legal": legal}


## The events the table animates, in order; anything else is skipped.
static func events(value: Array) -> Array[Dictionary]:
	var parsed: Array[Dictionary] = []
	for entry: Dictionary in value:
		var seat: int = int(entry["seat"]) if Messages.is_natural(entry.get("seat")) else -1
		match entry["type"]:
			"deal":
				if _is_card(entry.get("top")) and Messages.is_natural(entry.get("first")):
					parsed.append({"type": "deal", "top": entry["top"], "first": int(entry["first"])})
			"play":
				if seat >= 0 and _is_card(entry.get("card")) and _colour(entry.get("colour")) >= 0:
					parsed.append({"type": "play", "seat": seat, "card": entry["card"], "colour": _colour(entry["colour"])})
			"draw":
				if seat >= 0 and Messages.is_natural(entry.get("count")):
					parsed.append({"type": "draw", "seat": seat, "count": mini(int(entry["count"]), 8),
							"forced": entry.get("forced") == true})
			"skip", "pass", "last_card", "eliminated":
				if seat >= 0:
					parsed.append({"type": entry["type"], "seat": seat})
			"reverse":
				if entry.get("direction") in [1.0, -1.0, 1, -1]:
					parsed.append({"type": "reverse", "direction": int(entry["direction"])})
			"shuffle":
				if Messages.is_natural(entry.get("pile")):
					parsed.append({"type": "shuffle", "pile": int(entry["pile"])})
			"end":
				var hands := _hands(entry.get("hands"))
				if Messages.is_natural(entry.get("winner")) and not hands.is_empty():
					parsed.append({"type": "end", "winner": int(entry["winner"]), "hands": hands})
	return parsed


static func _hands(value: Variant) -> Array:
	if not value is Array:
		return []
	var hands: Array = []
	for hand: Variant in value:
		if not hand is Dictionary or not Messages.is_natural(hand.get("seat")) or _cards(hand.get("cards")) == null:
			return []
		hands.append({"seat": int(hand["seat"]), "cards": _cards(hand["cards"])})
	return hands
