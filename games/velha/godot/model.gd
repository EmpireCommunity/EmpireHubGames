extends RefCounted
## Leitura pura do estado de Jogo da Velha vindo da ponte.

const Messages := preload("res://bridge/messages.gd")


static func parse_view(view: Dictionary) -> Dictionary:
	var raw_board: Variant = view.get("board")
	if not raw_board is Array or raw_board.size() != 9:
		return {}
	var board: Array = []
	for cell: Variant in raw_board:
		if cell == null:
			board.append(-1)
		elif Messages.is_natural(cell):
			board.append(int(cell))
		else:
			return {}

	var marks := {}
	var raw_marks: Variant = view.get("marks")
	if raw_marks is Array:
		for entry: Variant in raw_marks:
			if entry is Dictionary and Messages.is_natural(entry.get("seat")) and entry.get("mark") is String:
				marks[int(entry["seat"])] = entry["mark"]

	var win_line: Array[int] = []
	var raw_line: Variant = view.get("winLine")
	if raw_line is Array:
		for idx: Variant in raw_line:
			if Messages.is_natural(idx) and int(idx) < 9:
				win_line.append(int(idx))

	var turn := int(view["turn"]) if Messages.is_natural(view.get("turn")) else -1
	var last_move := int(view["lastMove"]) if Messages.is_natural(view.get("lastMove")) else -1
	return {
		"board": board,
		"marks": marks,
		"turn": turn,
		"lastMove": last_move,
		"winLine": win_line,
	}


static func parse_legal(secret: Variant) -> Array[int]:
	var legal: Array[int] = []
	if not secret is Dictionary:
		return legal
	var raw_legal: Variant = secret.get("legal")
	if not raw_legal is Array:
		return legal
	for cell: Variant in raw_legal:
		if Messages.is_natural(cell) and int(cell) < 9:
			legal.append(int(cell))
	return legal
