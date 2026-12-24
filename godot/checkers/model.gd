extends RefCounted
## Parsing of the checkers view, legal paths and move event (rules/checkers types). Pure.
## It checks shapes only: what is legal is whatever the server says.

const Messages := preload("res://bridge/messages.gd")


## Returns the squares as integers, or an empty Array unless there are at least `minimum` valid ones.
static func squares(value: Variant, minimum: int) -> Array:
	if not value is Array or value.size() < minimum or value.size() > 64:
		return []
	var parsed: Array = []
	for square: Variant in value:
		if not Messages.is_natural(square) or square > 63:
			return []
		parsed.append(int(square))
	return parsed


## {board, white, black, last: path of the last move or [], mode} or {}.
static func view(value: Dictionary) -> Dictionary:
	var board: Variant = value.get("board")
	if not board is String or board.length() != 64 or not Messages.is_natural(value.get("white")) \
			or not Messages.is_natural(value.get("black")) or not value.has("lastMove"):
		return {}
	for piece: String in board:
		if not piece in [".", "w", "b", "W", "B"]:
			return {}
	var last: Array = []
	var move: Variant = value["lastMove"]
	if move != null:
		if not move is Dictionary:
			return {}
		last = squares(move.get("path"), 2)
		if last.is_empty():
			return {}
	var mode: Variant = value.get("mode")
	return {"board": board, "white": int(value["white"]), "black": int(value["black"]), "last": last,
			"mode": mode if mode is String else ""}


## {legal: [path]} from a SeatSecret, or {} when malformed. A null legal is an empty list.
static func secret(value: Dictionary) -> Dictionary:
	var offered: Variant = value.get("legal")
	var legal: Array = []
	if offered != null:
		if not offered is Array:
			return {}
		for entry: Variant in offered:
			var path := squares(entry, 2)
			if path.is_empty():
				return {}
			legal.append(path)
	return {"legal": legal}


## The move in these events as {path, captured}, or {}.
static func move(events: Array) -> Dictionary:
	for entry: Dictionary in events:
		if entry["type"] != "move" or not entry.get("captured") is Array:
			continue
		var path := squares(entry.get("path"), 2)
		var captured := squares(entry["captured"], 0)
		if not path.is_empty() and captured.size() == entry["captured"].size():
			return {"path": path, "captured": captured}
	return {}
