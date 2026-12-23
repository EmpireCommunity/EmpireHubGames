extends RefCounted
## What changes from one mode to another, as data: how each ball looks, the status line and the ball-in-hand lines.
## Nothing here decides a rule. Pure.

const YELLOW := Color("ffcc00")
const BLUE := Color("1ea7e1")
const RED := Color("ee2747")
const PURPLE := Color("a076dc")
const ORANGE := Color("f0801f")
const GREEN := Color("16bb77")
const MAROON := Color("8c2f2f")
const BLACK := Color("17131f")
const BROWN := Color("8a6242")
const PINK := Color("ff8fb3")
const WHITE := Color("fbf8f2")

## Numbers 1 to 8; 9 to 15 are the same colours as stripes.
const POOL_COLOURS: Array[Color] = [YELLOW, BLUE, RED, PURPLE, ORANGE, GREEN, MAROON, BLACK]
const BRASILEIRA_COLOURS: Array[Color] = [RED, YELLOW, GREEN, BROWN, BLUE, PINK, BLACK]
const BRASILEIRA := "regra-brasileira"

const GROUPS := {"solids": {"name": "Lisas", "balls": [1, 7]}, "stripes": {"name": "Listradas", "balls": [9, 15]}}


## {colour, striped, number}; number 0 is the cue ball, which shows none.
static func look(mode: String, n: int) -> Dictionary:
	if n == 0:
		return {"colour": WHITE, "striped": false, "number": 0}
	if mode == BRASILEIRA:
		return {"colour": BRASILEIRA_COLOURS[(n - 1) % BRASILEIRA_COLOURS.size()], "striped": false, "number": n}
	var striped := n > 8
	return {"colour": POOL_COLOURS[(n - 9 if striped else n - 1) % POOL_COLOURS.size()], "striped": striped, "number": n}


## What is off the table, always on show (the strip under the controls). In Bola 8 with groups, one row per player:
## {seat, group, left, balls: [{n, down}]}, this person's first. Otherwise a single row with seat -1: the pocketed
## balls only, group "open" while the table of Bola 8 is open.
static func trays(view: Dictionary, on_table: Array, your_seat: Variant) -> Array:
	if view["mode"] == "bola-8" and not view["groups"].is_empty():
		return _mine_first(view["groups"], your_seat).map(func(entry: Dictionary) -> Dictionary:
			var span: Array = GROUPS[entry["group"]]["balls"]
			var balls: Array = range(span[0], span[1] + 1).map(func(n: int) -> Dictionary:
				return {"n": n, "down": not n in on_table})
			return {
				"seat": entry["seat"], "group": entry["group"], "balls": balls,
				"left": balls.filter(func(ball: Dictionary) -> bool: return not ball["down"]).size(),
			})
	var numbers: Array = range(1, 16)
	if view["mode"] == BRASILEIRA:
		numbers = range(1, 8)
	elif view["mode"] == "bola-9":
		numbers = range(1, 10)
	var down: Array = numbers.filter(func(n: int) -> bool: return not n in on_table).map(
			func(n: int) -> Dictionary: return {"n": n, "down": true})
	var group := "open" if view["mode"] == "bola-8" else ""
	return [{"seat": -1, "group": group, "balls": down, "left": -1}]


## The line that says what is left, or what comes next. This person's numbers come first.
static func status(view: Dictionary, your_seat: Variant) -> String:
	var parts: Array[String] = []
	if view["mode"] == "bola-8":
		if view["groups"].is_empty():
			return "Mesa aberta"
		for entry: Dictionary in _mine_first(view["groups"], your_seat):
			var group: Dictionary = GROUPS[entry["group"]]
			var span: Array = group["balls"]
			var left: int = view["balls"].keys().filter(func(n: int) -> bool: return n >= span[0] and n <= span[1]).size()
			parts.append("%s: %d" % [group["name"], left])
	else:
		if view["ball_on"] >= 0:
			parts.append("Bola da vez: %d" % view["ball_on"])
		var counts: Array = view["fouls"] if not view["fouls"].is_empty() else view["scores"]
		if not counts.is_empty():
			var title := "Faltas" if not view["fouls"].is_empty() else "Pontos"
			var values := _mine_first(counts, your_seat).map(func(entry: Dictionary) -> String: return str(entry["value"]))
			parts.append("%s: %s" % [title, " x ".join(values)])
	return " · ".join(parts)


static func _mine_first(entries: Array, your_seat: Variant) -> Array:
	var mine := entries.filter(func(entry: Dictionary) -> bool: return your_seat != null and entry["seat"] == your_seat)
	return mine + entries.filter(func(entry: Dictionary) -> bool: return not entry in mine)
