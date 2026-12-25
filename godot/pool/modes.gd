extends RefCounted
## What changes from one mode to another, as data: how each ball looks, what the strip says and why a foul was one.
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


const BOLA_8 := "bola-8"
const FOULS := {
	"scratch": "a branca caiu", "no_contact": "a branca não tocou em nada", "wrong_ball_first": "tocou na bola errada",
	"no_rail": "nenhuma bola foi à tabela", "illegal_break": "saída inválida", "timeout": "o tempo acabou",
	"wrong_ball_potted": "caiu a bola errada", "colour_missed": "a colorida não caiu",
}


## Bola 8, the strip under the controls. With groups, one row per player: {seat, group, left, balls: [{n, down}]},
## this person's first. While the table is open, a single row with seat -1 and the balls already down.
static func trays(view: Dictionary, on_table: Array, your_seat: Variant) -> Array:
	if not view["groups"].is_empty():
		return _mine_first(view["groups"], your_seat).map(func(entry: Dictionary) -> Dictionary:
			var span: Array = GROUPS[entry["group"]]["balls"]
			var balls: Array = range(span[0], span[1] + 1).map(func(n: int) -> Dictionary:
				return {"n": n, "down": not n in on_table})
			return {
				"seat": entry["seat"], "group": entry["group"], "balls": balls,
				"left": balls.filter(func(ball: Dictionary) -> bool: return not ball["down"]).size(),
			})
	var down: Array = range(1, 16).filter(func(n: int) -> bool: return not n in on_table).map(
			func(n: int) -> Dictionary: return {"n": n, "down": true})
	return [{"seat": -1, "group": "open", "balls": down, "left": -1}]


## Bola 9 and Regra brasileira, the strip: {players: [{seat, note}], balls: [{n, down, on}]}. Each player with
## their points or consecutive fouls, this person first, and every ball of the mode in order, the next one marked.
static func versus(view: Dictionary, on_table: Array, your_seat: Variant) -> Dictionary:
	var brasileira: bool = view["mode"] == BRASILEIRA
	var counts: Array = view["scores"] if brasileira else view["fouls"]
	var players: Array = _mine_first(counts, your_seat).map(func(entry: Dictionary) -> Dictionary:
		var value: int = entry["value"]
		var note := "%d %s" % [value, "ponto" if value == 1 else "pontos"]
		if not brasileira:
			note = ["sem faltas", "1 falta", "2 faltas: a 3ª perde"][value] if value < 3 else "%d faltas" % value
		return {"seat": entry["seat"], "note": note})
	var balls: Array = range(1, 8 if brasileira else 10).map(func(n: int) -> Dictionary:
		return {"n": n, "down": not n in on_table, "on": n == view["ball_on"]})
	return {"players": players, "balls": balls}


const ENDINGS := {
	"eight_early": "A 8 caiu antes da hora", "eight_wrong_pocket": "A 8 caiu na caçapa errada",
	"eight_with_foul": "A 8 caiu em tacada com falta", "third_foul": "Terceira falta seguida",
}


## The reason under the winner, from the view's "ended"; "" when the table has nothing to add.
static func ending(view: Dictionary) -> String:
	var how: String = view.get("ended", "")
	if ENDINGS.has(how):
		return ENDINGS[how]
	if how != "points" and how != "cleared":
		return ""
	if view["mode"] == BRASILEIRA and view["scores"].size() > 1:
		var points: Array = view["scores"].map(func(entry: Dictionary) -> int: return entry["value"])
		points.sort()
		return "%d a %d pontos" % [points[-1], points[0]]
	return "A 9 caiu" if view["mode"] == "bola-9" else "A 8 caiu na caçapa cantada"


## "Caiu a 3", "Caíram a 3 e a 5": what dropped, for who saw no ball move.
static func potted(numbers: Array) -> String:
	if numbers.is_empty():
		return ""
	var named: Array = numbers.map(func(n: int) -> String: return "a %d" % n)
	var last: String = named.pop_back()
	return "Caiu %s" % last if named.is_empty() else "Caíram %s e %s" % [", ".join(named), last]


## Why the turn passed. `who` is empty for this person's own foul.
static func foul_line(code: String, who: String, mode := "") -> String:
	if code == "rebreak":
		return "Saída repetida"
	var whose := "Sua falta" if who.is_empty() else "Falta de " + who
	if mode == BOLA_8 and code == "wrong_ball_potted":
		return whose + ": caiu bola do adversário"
	return "%s: %s" % [whose, FOULS[code]] if FOULS.has(code) else whose


## Which ball a foul took off the table. `who` is empty for this person's own ball.
static func removed_line(n: int, who: String) -> String:
	return "A sua %d saiu" % n if who.is_empty() else "A %d de %s saiu" % [n, who]


static func _mine_first(entries: Array, your_seat: Variant) -> Array:
	var mine := entries.filter(func(entry: Dictionary) -> bool: return your_seat != null and entry["seat"] == your_seat)
	return mine + entries.filter(func(entry: Dictionary) -> bool: return not entry in mine)
