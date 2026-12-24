extends RefCounted
## What the dominoes table says: whose turn it is, why a tap did nothing and who won.

const DominoTable := preload("res://domino/domino_table.gd")


static func run(root: Node, check: Callable) -> void:
	check.call(DominoTable.tall(Vector2(390, 652))["size"].y > 630.0, "a tall canvas is used")
	check.call(DominoTable.tall(Vector2(380, 420))["size"] == Vector2(380, 500), "never below the drawing's height")

	var table: Node2D = load("res://domino/domino.tscn").instantiate()
	root.add_child(table)
	var seats := [0, 1, 2, 3].map(func(seat: int) -> Dictionary:
		return {"seat": seat, "name": ["Leo", "Bia", "Caio", "Duda"][seat], "connected": true})
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": seats})
	table.apply_update({
		"v": 1, "type": "update", "seq": 1, "events": [], "animate": false,
		"view": {
			"mode": "duplas", "round": 1, "chain": [[6, 6]], "boneyard": 0,
			"players": [0, 1, 2, 3].map(func(seat: int) -> Dictionary: return {"seat": seat, "tiles": 2, "out": false}),
			"teams": [{"seats": [0, 2], "score": 0}, {"seats": [1, 3], "score": 0}],
		},
		"secret": {"seq": 1, "view": {"hand": [[1, 2], [6, 3]]}, "legal": [{"type": "play", "tile": [6, 3], "end": "right"}]},
	})
	check.call(table._status() == ["Sua vez", true], "it says it is your turn: %s" % str(table._status()))
	var unfit: Vector2 = table._hits[9].get_center()
	table._press_at(unfit)
	table._release_at(unfit, false)
	check.call(table._status()[0] == "Essa pedra não encaixa", "an unfit tile is refused in words")
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": seats})
	check.call(table._status()[0] == "Vez de Bia", "and whose turn it is when not yours")

	var won := {"reason": "score", "seats": [1, 3].map(
			func(seat: int) -> Dictionary: return {"seat": seat, "outcome": "win"})}
	table.apply_result({"result": won})
	check.call(table._status()[0] == "A outra dupla venceu", "a lost match says who won")
	table._match_seat = 3
	check.call(table._status()[0] == "Sua dupla venceu!", "a partner's win is yours")
	table._match_seat = null
	check.call(table._status()[0] == "Bia e Duda venceram", "a watcher reads the names")
	table.queue_free()
