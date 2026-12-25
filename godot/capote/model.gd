extends RefCounted
## Parsing of the capote view, seat view, legal intents and events (rules/capote types). Pure.
## It checks shapes only: what is legal is whatever the server says.

const Messages := preload("res://bridge/messages.gd")
const Cards := preload("res://shared/cards.gd")

const PHASES := ["bid", "play", "over"]
const BIDDING := ["together", "spoken"]
const SEATS := 6
const HAND := 3


static func _is_card(value: Variant) -> bool:
	return value is String and Cards.parse(value)["kind"] == "french"


static func _is_seat(value: Variant) -> bool:
	return Messages.is_natural(value) and value < SEATS


## A number of tricks, or -1 for null; null when it is neither.
static func _bid(value: Variant) -> Variant:
	if value == null:
		return -1
	return int(value) if Messages.is_natural(value) and value <= HAND else null


## {hand, vira, manilha, bidding, phase, turn, limit, trick, players} or {}. turn and bid are -1 when null.
static func view(value: Dictionary) -> Dictionary:
	if not Messages.is_natural(value.get("hand")) or not _is_card(value.get("vira")) \
			or not value.get("manilha") is String or not value.get("bidding") in BIDDING \
			or not value.get("phase") in PHASES or not Messages.is_natural(value.get("limit")) or value["limit"] < 1 \
			or not value.get("trick") is Array or not value.get("players") is Array:
		return {}
	var turn: Variant = value.get("turn")
	if turn != null and not _is_seat(turn):
		return {}
	var players: Array[Dictionary] = []
	for entry: Variant in value["players"]:
		if not entry is Dictionary or not _is_seat(entry.get("seat")) or not Messages.is_natural(entry.get("cards")) \
				or not entry.get("bidIn") is bool or _bid(entry.get("bid")) == null \
				or not Messages.is_natural(entry.get("taken")) or not Messages.is_natural(entry.get("errors")) \
				or not entry.get("out") is bool:
			return {}
		players.append({"seat": int(entry["seat"]), "cards": mini(int(entry["cards"]), HAND), "bidIn": entry["bidIn"],
				"bid": _bid(entry.get("bid")), "taken": int(entry["taken"]), "errors": int(entry["errors"]),
				"out": entry["out"]})
	if players.size() < 2 or players.size() > SEATS:
		return {}
	var trick: Array[Dictionary] = []
	for entry: Variant in value["trick"]:
		if not entry is Dictionary or not _is_seat(entry.get("seat")) or not _is_card(entry.get("card")):
			return {}
		trick.append({"seat": int(entry["seat"]), "card": entry["card"]})
	var opener: Variant = value.get("opener")
	var leader: Variant = value.get("leader")
	return {"opener": int(opener) if _is_seat(opener) else -1, "leader": int(leader) if _is_seat(leader) else -1,
			"hand": int(value["hand"]), "vira": value["vira"], "manilha": value["manilha"].left(2),
			"bidding": value["bidding"], "phase": value["phase"], "turn": -1 if turn == null else int(turn),
			"limit": mini(int(value["limit"]), 9), "trick": trick, "players": players}


## {hand: [card], bid: -1 when not said, legal: {bids, play}} from a SeatSecret, or {} when malformed. A null
## legal offers nothing.
static func secret(value: Dictionary) -> Dictionary:
	var seat_view: Variant = value.get("view")
	if not seat_view is Dictionary or not seat_view.get("hand") is Array or seat_view["hand"].size() > HAND \
			or _bid(seat_view.get("bid")) == null:
		return {}
	for entry: Variant in seat_view["hand"]:
		if not _is_card(entry):
			return {}
	var bids: Array[int] = []
	var play: Array[String] = []
	var legal: Variant = value.get("legal")
	if legal != null:
		if not legal is Dictionary or not legal.get("bids") is Array or not legal.get("play") is Array:
			return {}
		for entry: Variant in legal["bids"]:
			if _bid(entry) == null or entry == null:
				return {}
			bids.append(int(entry))
		for entry: Variant in legal["play"]:
			if not _is_card(entry):
				return {}
			play.append(entry)
	return {"hand": Array(seat_view["hand"]), "bid": _bid(seat_view.get("bid")), "legal": {"bids": bids, "play": play}}


## The events the table animates, in order; anything else is skipped.
static func events(value: Array) -> Array[Dictionary]:
	var parsed: Array[Dictionary] = []
	for entry: Dictionary in value:
		var seat: int = int(entry["seat"]) if _is_seat(entry.get("seat")) else -1
		match entry["type"]:
			"deal", "bids":
				parsed.append({"type": entry["type"]})
			"play":
				if seat >= 0 and _is_card(entry.get("card")):
					parsed.append({"type": "play", "seat": seat, "card": entry["card"]})
			"trick":
				if entry.get("winner") == null or _is_seat(entry.get("winner")):
					parsed.append({"type": "trick",
							"winner": -1 if entry.get("winner") == null else int(entry["winner"])})
			"hand_end":
				var errors := {} # seat -> the total after this hand
				for player: Variant in entry.get("players") if entry.get("players") is Array else []:
					if player is Dictionary and _is_seat(player.get("seat")) \
							and Messages.is_natural(player.get("errors")):
						errors[int(player["seat"])] = int(player["errors"])
				parsed.append({"type": "hand_end", "errors": errors})
			"out":
				if seat >= 0:
					parsed.append({"type": "out", "seat": seat})
	return parsed
