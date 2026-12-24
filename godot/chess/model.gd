extends RefCounted
## Parsing of the chess view, legal moves and move event (games.md section 3). Pure.
## Squares are 0 to 63, a1 = 0, row * 8 + column. It checks shapes only: what is legal is whatever the server says.

const Messages := preload("res://bridge/messages.gd")

const PIECES := "PNBRQKpnbrqk"
const PROMOTIONS := "qrbn" # the order the choice is offered in


## "e4" -> 28, or -1.
static func square(value: Variant) -> int:
	if not value is String or value.length() != 2:
		return -1
	var column: int = "abcdefgh".find(value[0])
	var row: int = "12345678".find(value[1])
	return -1 if column < 0 or row < 0 else row * 8 + column


static func _piece(value: Variant) -> String:
	return value if value is String and value.length() == 1 and PIECES.contains(value) else ""


## The lost pieces of one colour, in order, or null.
static func _lost(value: Variant, set_of_colour: String) -> Variant:
	if not value is String or value.length() > 16:
		return null
	for piece: String in value:
		if not set_of_colour.contains(piece):
			return null
	return value


## {board (by square), white, black, check: square or -1, last: [from, to] or [], captured: {w, b}, mode, end} or {}.
static func view(value: Dictionary) -> Dictionary:
	var rows: Variant = value.get("board")
	var captured: Variant = value.get("captured")
	if not rows is String or rows.length() != 64 or not Messages.is_natural(value.get("white")) \
			or not Messages.is_natural(value.get("black")) or not captured is Dictionary \
			or not value.has("check") or not value.has("last"):
		return {}
	for piece: String in rows:
		if piece != "." and not PIECES.contains(piece):
			return {}
	var board := PackedStringArray()
	board.resize(64)
	for i in 64: # a8 to h1 by rows
		board[(7 - i / 8) * 8 + i % 8] = rows[i]

	var check := -1
	if value["check"] != null:
		check = square(value["check"])
		if check < 0:
			return {}
	var last: Array = []
	if value["last"] != null:
		var move: Variant = value["last"]
		if not move is Dictionary or square(move.get("from")) < 0 or square(move.get("to")) < 0:
			return {}
		last = [square(move["from"]), square(move["to"])]
	var white_lost: Variant = _lost(captured.get("white"), "PNBRQ")
	var black_lost: Variant = _lost(captured.get("black"), "pnbrq")
	if white_lost == null or black_lost == null:
		return {}
	var mode: Variant = value.get("mode")
	var end: Variant = value.get("end")
	return {
		"board": board, "white": int(value["white"]), "black": int(value["black"]), "check": check, "last": last,
		"captured": {"w": white_lost, "b": black_lost}, "mode": mode if mode is String else "",
		"end": end if end is String else "",
	}


## {legal: [{uci, from, to, promotion}]} from a SeatSecret, or {} when malformed. A null legal is an empty list.
static func secret(value: Dictionary) -> Dictionary:
	var offered: Variant = value.get("legal")
	var legal: Array = []
	if offered != null:
		if not offered is Array:
			return {}
		for entry: Variant in offered:
			var move := uci(entry)
			if move.is_empty():
				return {}
			legal.append(move)
	return {"legal": legal}


## "e7e8q" -> {uci, from, to, promotion}, or {}.
static func uci(value: Variant) -> Dictionary:
	if not value is String or value.length() < 4 or value.length() > 5:
		return {}
	var from := square(value.substr(0, 2))
	var to := square(value.substr(2, 2))
	var promotion: String = value.substr(4)
	if from < 0 or to < 0 or (promotion != "" and not PROMOTIONS.contains(promotion)):
		return {}
	return {"uci": value, "from": from, "to": to, "promotion": promotion}


## The move in these events as {from, to, piece, captured: square or -1, rook: [from, to] or [], promotion, check},
## or {}.
static func move(events: Array) -> Dictionary:
	for entry: Dictionary in events:
		if entry["type"] != "move":
			continue
		var from := square(entry.get("from"))
		var to := square(entry.get("to"))
		var piece := _piece(entry.get("piece"))
		if from < 0 or to < 0 or piece == "":
			return {}
		var captured := -1
		if entry.has("capture"):
			var capture: Variant = entry["capture"]
			captured = square(capture.get("square")) if capture is Dictionary else -1
			if captured < 0:
				return {}
		var rook: Array = []
		if entry.has("castle"):
			var castle: Variant = entry["castle"]
			if not castle is Dictionary or square(castle.get("from")) < 0 or square(castle.get("to")) < 0:
				return {}
			rook = [square(castle["from"]), square(castle["to"])]
		var promotion: Variant = entry.get("promotion", "")
		return {"from": from, "to": to, "piece": piece, "captured": captured, "rook": rook,
				"promotion": _piece(promotion), "check": entry.get("check") == true}
	return {}


## The squares a piece may go to, each once.
static func targets(legal: Array, from: int) -> Array:
	var found: Array = []
	for move: Dictionary in legal:
		if move["from"] == from and not found.has(move["to"]):
			found.append(move["to"])
	return found


## The legal moves from one square to another: one, four for a promotion, or none.
static func between(legal: Array, from: int, to: int) -> Array:
	return legal.filter(func(move: Dictionary) -> bool: return move["from"] == from and move["to"] == to)


static func is_white(piece: String) -> bool:
	return piece == piece.to_upper()
