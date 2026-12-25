extends RefCounted
## No table cuts the move still on screen (shared/game_table.gd, take): one test for each kind of table, then what does
## not wait and what an early tap gets.

const Messages := preload("res://bridge/messages.gd")

const BOARDS := ["rnbqkbnr/pppppppp/......../......../......../......../PPPPPPPP/RNBQKBNR",
		"rnbqkbnr/pppppppp/......../......../....P.../......../PPPP.PPP/RNBQKBNR",
		"rnbqkbnr/pppp.ppp/......../....p.../....P.../......../PPPP.PPP/RNBQKBNR"]


static func run(root: Node, check: Callable) -> void:
	await _board(root, check)
	await _cards(root, check)
	await _domino(root, check)


static func _table(root: Node, game: String, sound := false) -> Node2D:
	var table: Node2D = load("res://%s/%s.tscn" % [game, game]).instantiate()
	root.add_child(table)
	table.apply_settings({"reducedMotion": false, "sfxVolume": 0.5 if sound else 0.0})
	return table


static func _seats(turn: int, left := 45000) -> Dictionary:
	return Messages.parse(JSON.stringify({"v": 1, "type": "table", "yourSeat": 1, "turnSeats": [turn], "turnMsLeft": left,
			"seats": [{"seat": 0, "name": "Ana", "connected": true}, {"seat": 1, "name": "Bia", "connected": true}]}))


static func _update(seq: int, view: Dictionary, events: Array, animate: bool, secret: Variant = null) -> Dictionary:
	return Messages.parse(JSON.stringify({"v": 1, "type": "update", "seq": seq, "view": view, "events": events,
			"secret": secret, "animate": animate}))


static func _chess(step: int) -> Dictionary:
	var last: Variant = [null, {"from": "e2", "to": "e4"}, {"from": "e7", "to": "e5"}][step]
	return {"mode": "xadrez", "board": BOARDS[step].replace("/", ""), "white": 0, "black": 1, "turn": step % 2,
			"check": null, "last": last, "captured": {"white": "", "black": ""}, "history": [], "moves": step, "end": null}


static func _moves(seat: int, from: String, to: String, piece: String) -> Array:
	return [{"type": "move", "seat": seat, "from": from, "to": to, "piece": piece, "san": to}]


static func _board(root: Node, check: Callable) -> void:
	var table := _table(root, "chess", true)
	var rested: Array = []
	var heard: Array = []
	var sent: Array = []
	table.animated.connect(func(seq: int) -> void: rested.append(seq))
	table._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
	table.intent.connect(func(_seq: int, move: Dictionary) -> void: sent.append(move))
	table.take(_seats(0))
	table.take(_update(1, _chess(0), [], false))
	table.take(_seats(1))
	table.take(_update(2, _chess(1), _moves(0, "e2", "e4", "P"), true))
	# The other answers at once, as a quick bot does: the turn comes back to Bia's opponent.
	table.take(_seats(0))
	table.take(_update(3, _chess(2), _moves(1, "e7", "e5", "p"), true))
	check.call(table._seq == 2 and table._turn_seats == [1], "the answer waits, and the turn with it: %d %s" %
			[table._seq, table._turn_seats])
	table._press_at(table._center(52))
	check.call(sent.is_empty() and heard.has("refused"), "an early tap is answered and sends nothing: %s" % str(heard))
	await root.get_tree().create_timer(1.3).timeout
	check.call(table._seq == 3 and table._turn_seats == [0], "it follows when the move rests: %d" % table._seq)
	check.call(rested.has(2) and rested.has(3), "and each step is reported: %s" % str(rested))
	var left: int = table._time_left_of_turn(Time.get_ticks_msec())
	check.call(left < 44000, "the clock does not gain the wait: %d" % left)

	# A snapshot of another step, a reconnection or a rematch, waits for nothing.
	table.take(_seats(1))
	table.take(_update(4, _chess(1), _moves(0, "e2", "e4", "P"), true))
	table.take(_seats(0))
	table.take(_update(9, _chess(0), [], false))
	check.call(table._seq == 9 and table._queued.is_empty(), "a snapshot does not wait: %d" % table._seq)

	# A table that never comes to rest by its own count is not waited for for ever.
	table.take(_seats(1))
	table.take(_update(10, _chess(1), _moves(0, "e2", "e4", "P"), true))
	table._rest_at += 60000
	table.take(_seats(0))
	table.take(_update(11, _chess(2), _moves(1, "e7", "e5", "p"), true))
	table._capped(table._cap_round)
	check.call(table._seq == 11, "past its time, the next step goes through: %d" % table._seq)
	for seq: int in [12, 13, 14, 15]:
		table._rest_at = Time.get_ticks_msec() + 60000
		table.take(_update(seq, _chess(seq % 3), [], true))
	check.call(table._seq == 15 and table._queued.is_empty(), "four steps behind, it catches up: %d" % table._seq)
	table.queue_free()


static func _cards(root: Node, check: Callable) -> void:
	var table := _table(root, "truco")
	var view := {"mode": "paulista", "hand": 1, "vira": "Jd", "manilha": "K", "leader": 0, "turn": 0, "value": 1,
			"raise": null, "raisedBy": null, "phase": "play", "iron": false,
			"players": [{"seat": 0, "cards": 3}, {"seat": 1, "cards": 3}], "trick": [], "tricks": [],
			"sides": [{"side": 0, "seats": [0], "points": 0}, {"side": 1, "seats": [1], "points": 0}]}
	var secret := {"view": {"hand": ["Ah", "6h", "2d"]}, "legal": null}
	table.take(_seats(0))
	table.take(_update(1, view, [], false, secret))
	view.merge({"trick": [{"seat": 0, "card": "4h"}], "turn": 1}, true)
	table.take(_update(2, view, [{"type": "play", "seat": 0, "card": "4h"}], true, secret))
	view.merge({"trick": [{"seat": 0, "card": "4h"}, {"seat": 1, "card": "5s"}], "turn": 0}, true)
	table.take(_update(3, view, [{"type": "play", "seat": 1, "card": "5s"}], true, secret))
	check.call(table._seq == 2, "a card still on its way holds the next one: %d" % table._seq)
	await root.get_tree().create_timer(1.3).timeout
	check.call(table._seq == 3, "which follows it: %d" % table._seq)
	table.queue_free()


static func _domino(root: Node, check: Callable) -> void:
	var table := _table(root, "domino", true)
	var heard: Array = []
	table._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
	var view := {"mode": "draw", "chain": [[6, 6]], "boneyard": 14, "scores": [],
			"players": [{"seat": 0, "tiles": 6, "out": false}, {"seat": 1, "tiles": 6, "out": false}]}
	table.take(_seats(0))
	table.take(_update(1, view, [], false))
	view["chain"] = [[6, 6], [6, 1]]
	table.take(_update(2, view, [{"type": "play", "seat": 0, "tile": [6, 1], "end": "right"}], true))
	view["chain"] = [[6, 6], [6, 1], [1, 2]]
	table.take(_update(3, view, [{"type": "play", "seat": 1, "tile": [1, 2], "end": "right"}], true))
	check.call(table._seq == 2, "a tile still on its way holds the next one: %d" % table._seq)
	table._press_at(Vector2.ZERO)
	check.call(heard.has("refused"), "an early tap on domino is answered: %s" % str(heard))
	await root.get_tree().create_timer(1.3).timeout
	check.call(table._seq == 3, "which follows it: %d" % table._seq)
	table.queue_free()
