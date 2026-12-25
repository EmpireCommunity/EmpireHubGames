extends RefCounted
## Pool: a whole turn by keyboard, the called pocket both ways, and what the table says.

const Messages := preload("res://bridge/messages.gd")
const Modes := preload("res://pool/modes.gd")
const Model := preload("res://pool/model.gd")
const LiveAim := preload("res://pool/live_aim.gd")
const Aim := preload("res://pool/aim.gd")
const AIM_ROLL := PI / 90.0


static func _key(table: Node2D, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	table._unhandled_input(event)


## The match's last shot has its own end: no "+N" with it, with motion or without.
static func _last_points(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	var view := {"mode": "regra-brasileira", "balls": [{"n": 0, "x": 450, "y": 500}, {"n": 7, "x": 900, "y": 500}],
			"ballInHand": null, "scores": [{"seat": 0, "score": 1}], "fouls": [], "ballOn": 7}
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false, "secret": null}
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": []})
	table.apply_update(Messages.parse(JSON.stringify(update)))
	table.apply_table({"yourSeat": 0, "turnSeats": [], "seats": []})
	update.merge({"seq": 2, "animate": true, "view": view.merged({"scores": [{"seat": 0, "score": 8}]}, true),
			"events": [{"type": "shot", "durationMs": 100, "tracks": [
					{"n": 0, "keys": [[0, 450, 500], [100, 700, 500]], "pocket": null},
					{"n": 3, "keys": [[0, 900, 500], [100, 2000, 0]], "pocket": 2}]}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	table._finish_play()
	check.call(table._effects._shown.is_empty(), "no light on the wood, and no points at the end")
	table.queue_free()


## A finger on the cloth: a tap points, a drag turns the line round the cue ball, and lifting moves nothing.
static func _finger_aim(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": []})
	var view := {"mode": "bola-9", "balls": [{"n": 0, "x": 900, "y": 500}], "ballInHand": null, "scores": [],
			"fouls": [], "ballOn": null}
	table.apply_update(Messages.parse(JSON.stringify({"v": 1, "type": "update", "seq": 1, "view": view, "events": [],
			"animate": false, "secret": {"seq": 1, "view": null,
					"legal": {"shot": true, "place": false, "targets": [], "mustCallPocket": false}}})))
	var spot := func(x: float, y: float) -> Vector2: return table._to_design * Vector2(x, y)
	table._press_at(spot.call(1400, 500))
	table._release_at(spot.call(1400, 500), false)
	check.call(absf(table._angle) < 0.001, "a tap points the cue at the spot: %f" % table._angle)
	# A quarter turn of the finger below the ball turns the line a quarter, wherever the finger is.
	table._press_at(spot.call(900, 900))
	table._drag_to(spot.call(500, 500))
	check.call(absf(table._angle - PI / 2.0) < 0.001, "a drag turns the line by its own turn: %f" % table._angle)
	table._release_at(spot.call(500, 500), false)

	# A finger that rests and lifts is no tap: the aim stays.
	var before: float = table._angle
	table._press_at(spot.call(1400, 900))
	table._trail[0][0] -= 500
	table._release_at(spot.call(1400, 900), false)
	check.call(table._angle == before, "a resting finger keeps the aim: %f" % table._angle)

	# A wide screen under a finger (a phone turned sideways) reads no keyboard hint.
	table._wide = true
	table._legal = [{"shot": true, "place": true, "targets": [], "must_call": false}]
	check.call(table._asks() == "Bola na mão: arraste a branca", "no key is named to a finger: " + table._asks())

	check.call(Aim.settled([[0, 0.0], [90, 0.06]], 100, 0.08) == 0.06, "a soft quick pull is not lost")
	check.call(Aim.settled([[0, 1.0], [500, 1.02]], 530, AIM_ROLL) == 1.0, "a roll on the way up is undone")
	check.call(Aim.settled([[0, 1.0], [500, 1.4]], 530, AIM_ROLL) == 1.4, "a move still on its way stands")
	check.call(Aim.settled([[0, 0.05], [500, 0.0]], 530, 0.08) == 0.0, "a cancelled pull stays cancelled")
	table.queue_free()


## T-245: one bad key, track or number never throws the film away; what is sound plays.
static func _unsound_shot(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": []})
	var view := {"mode": "bola-9", "balls": [{"n": 0, "x": 700, "y": 500}, {"n": 2, "x": 900, "y": 500}],
			"ballInHand": null, "scores": [], "fouls": [], "ballOn": null}
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false, "secret": null}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	update.merge({"seq": 2, "animate": true, "events": [{"type": "shot", "durationMs": null, "tracks": [
			{"n": 0, "keys": [[0, 450, 500], [100, 600, 500], [99, 640, 500], [150, null, 500], [200, 700, 500]],
					"pocket": null},
			{"n": 2, "keys": [[0, 900, 500]], "pocket": 9},
			{"n": 77, "keys": [[0, 1, 1]], "pocket": null},
			{"n": 3, "keys": [], "pocket": null}]}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	check.call(not table._play.is_empty(), "a shot with one bad key still plays")
	var shot: Dictionary = Model.shot(update["events"])
	var tracks: Array = shot.get("tracks", [])
	check.call(tracks.size() == 2 and tracks[0]["keys"].size() == 3 and tracks[1]["pocket"] == -1,
			"only what is unsound is left out: %s" % str(tracks))
	check.call(shot.get("duration_ms") == 200.0, "no length sent: the last key's time")
	update["events"][0]["durationMs"] = 1.0e12
	check.call(Model.shot(update["events"]).get("duration_ms") == 300.0, "a huge length does not hold the table")
	table.queue_free()


## T-245: with reduced motion the shot still rolls from the strike to rest: in a game the motion is the information.
static func _reduced_rolls(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	table.apply_settings({"reducedMotion": true, "sfxVolume": 0.0})
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": []})
	var view := {"mode": "bola-9", "balls": [{"n": 0, "x": 450, "y": 500}, {"n": 2, "x": 900, "y": 500}],
			"ballInHand": null, "scores": [], "fouls": [], "ballOn": null}
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false, "secret": null}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	update.merge({"seq": 2, "animate": true, "events": [{"type": "shot", "durationMs": 3000, "tracks": [
			{"n": 0, "keys": [[0, 450, 500], [3000, 700, 500]], "pocket": null}]}]}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	check.call(not table._play.is_empty() and table._still_shows() > 2.0, "reduced motion: the shot still rolls")
	table.queue_free()


## T-245: the hub may hand over four steps back to back; none of them may throw the rolling film away.
static func _four_waiting(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": []})
	var view := {"mode": "bola-9", "balls": [{"n": 0, "x": 450, "y": 500}, {"n": 2, "x": 900, "y": 500}],
			"ballInHand": null, "scores": [], "fouls": [], "ballOn": null}
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false, "secret": null}
	table.take(Messages.parse(JSON.stringify(update)))
	update.merge({"animate": true, "events": [{"type": "shot", "durationMs": 3000, "tracks": [
			{"n": 0, "keys": [[0, 450, 500], [3000, 700, 500]], "pocket": null}]}]}, true)
	for seq in range(2, 7): # one rolls, four wait
		update["seq"] = seq
		table.take(Messages.parse(JSON.stringify(update)))
	check.call(table._seq == 2 and not table._play.is_empty(), "four steps waiting: the film rolls on, seq %d" % table._seq)
	table.queue_free()


## T-246: the ball a Bola 8 foul takes off stays on the table until all is still, then leaves, and the line says which.
static func _ball_taken_off(root: Node, check: Callable) -> void:
	for reduced: bool in [false, true]:
		var table: Node2D = load("res://pool/pool.tscn").instantiate()
		root.add_child(table)
		table.apply_settings({"reducedMotion": reduced, "sfxVolume": 0.0})
		table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": [{"seat": 1, "name": "Leo", "connected": true}]})
		var view := {"mode": "bola-8", "ballInHand": null, "scores": [], "fouls": [],
				"groups": [{"seat": 0, "group": "solids"}, {"seat": 1, "group": "stripes"}],
				"balls": [{"n": 0, "x": 450, "y": 500}, {"n": 8, "x": 900, "y": 500}, {"n": 11, "x": 1200, "y": 300},
						{"n": 12, "x": 1500, "y": 700}]}
		var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false, "secret": null}
		table.apply_update(Messages.parse(JSON.stringify(update)))
		# Seat 0 (you) fouls: ball 11, Leo's lowest, leaves.
		var after := view.merged({"balls": [view["balls"][0], view["balls"][1], view["balls"][3]]}, true)
		update.merge({"seq": 2, "animate": true, "view": after, "events": [
				{"type": "shot", "seat": 0, "durationMs": 100, "tracks": [{"n": 0, "keys": [[0, 450, 500], [100, 500, 500]]}]},
				{"type": "foul", "seat": 0, "code": "wrong_ball_potted"},
				{"type": "removed", "seat": 1, "n": 11, "x": 1200, "y": 300}]}, true)
		table.apply_update(Messages.parse(JSON.stringify(update)))
		var label := "reduced motion" if reduced else "with motion"
		check.call(table._balls.has(11) and table._news() == "", label + ": still there while the shot rolls")
		table._finish_play()
		check.call(not table._balls.has(11) and is_instance_valid(table._leaving) and table._still_shows() > 0.5,
				label + ": then it leaves, and the step waits for it")
		check.call(table._news() == "Sua falta: caiu bola do adversário. A 11 de Leo saiu", "the line: " + table._news())
		# T-250: nobody is on turn before the ball has left, though theirs may aim before this screen is done.
		table.apply_preview({"seq": 2, "seat": 1, "preview": LiveAim.preview(0.0, 0.5, Vector2.ZERO, Vector2.INF)})
		check.call(table._asks() == "" and table._turn_border(1) == Color.TRANSPARENT and table._theirs().is_empty(),
				label + ": no turn, no row, no cue yet: " + table._asks())
		table._taken()
		check.call(table._asks() == "Vez de Leo" and table._turn_border(1) != Color.TRANSPARENT
				and not table._theirs().is_empty(), label + ": and then all three: " + table._asks())
		table.queue_free()

	# Whoever plays next gets the controls only once the ball has left.
	var next: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(next)
	next.apply_table({"yourSeat": 1, "turnSeats": [1], "seats": [{"seat": 0, "name": "Ana", "connected": true}]})
	var still := {"mode": "bola-8", "ballInHand": null, "scores": [], "fouls": [], "groups": [],
			"balls": [{"n": 0, "x": 450, "y": 500}, {"n": 8, "x": 900, "y": 500}, {"n": 3, "x": 1200, "y": 300}]}
	var step := {"v": 1, "type": "update", "seq": 1, "view": still, "events": [], "animate": false, "secret": null}
	next.apply_update(Messages.parse(JSON.stringify(step)))
	step.merge({"seq": 2, "animate": true, "view": still.merged({"balls": still["balls"].slice(0, 2)}, true),
			"events": [{"type": "foul", "seat": 0, "code": "no_contact"},
					{"type": "removed", "seat": 1, "n": 3, "x": 1200, "y": 300}],
			"secret": {"seq": 2, "view": null,
					"legal": {"shot": true, "place": false, "targets": [8], "mustCallPocket": false}}}, true)
	next.apply_update(Messages.parse(JSON.stringify(step)))
	check.call(not next._my_turn() and next._asks() == "", "the controls wait for the ball to leave")
	next._taken()
	check.call(next._my_turn() and next._asks() != "", "and then they come: " + next._asks())
	next.queue_free()

	# A time out, with no shot, takes one too; who arrives late only reads it.
	for animate: bool in [true, false]:
		var table: Node2D = load("res://pool/pool.tscn").instantiate()
		root.add_child(table)
		table.apply_table({"yourSeat": 1, "turnSeats": [1], "seats": [{"seat": 0, "name": "Ana", "connected": true}]})
		var view := {"mode": "bola-8", "ballInHand": null, "scores": [], "fouls": [], "groups": [],
				"balls": [{"n": 0, "x": 450, "y": 500}, {"n": 8, "x": 900, "y": 500}, {"n": 3, "x": 1200, "y": 300}]}
		var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false, "secret": null}
		table.apply_update(Messages.parse(JSON.stringify(update)))
		update.merge({"seq": 2, "animate": animate, "view": view.merged({"balls": view["balls"].slice(0, 2)}, true),
				"events": [{"type": "foul", "seat": 0, "code": "timeout"},
						{"type": "removed", "seat": 1, "n": 3, "x": 1200, "y": 300}]}, true)
		table.apply_update(Messages.parse(JSON.stringify(update)))
		check.call(is_instance_valid(table._leaving) == animate and not table._balls.has(3),
				"a time out takes the ball off, a snapshot shows it gone: %s" % animate)
		check.call(table._news() == "Falta de Ana: o tempo acabou. A sua 3 saiu", "the line: " + table._news())
		table.queue_free()


## T-245: a tap during the roll never ends the film, not even for who plays next; only one on the controls is answered.
static func _tap_keeps_film(root: Node, check: Callable) -> void:
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	var heard: Array = []
	table._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": []})
	var view := {"mode": "bola-9", "balls": [{"n": 0, "x": 450, "y": 500}, {"n": 2, "x": 900, "y": 500}],
			"ballInHand": null, "scores": [], "fouls": [], "ballOn": null}
	var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false, "secret": null}
	table.apply_update(Messages.parse(JSON.stringify(update)))
	# The shooter potted and keeps the table: it is their turn while their own shot rolls.
	update.merge({"seq": 2, "animate": true, "events": [{"type": "shot", "durationMs": 3000, "tracks": [
			{"n": 0, "keys": [[0, 450, 500], [3000, 700, 500]], "pocket": null}]}],
			"secret": {"seq": 2, "view": null,
					"legal": {"shot": true, "place": false, "targets": [2], "mustCallPocket": false}}}, true)
	table.apply_update(Messages.parse(JSON.stringify(update)))
	var cloth: Vector2 = table._cloth.transform * Vector2(400, 200)
	table._press_at(cloth)
	table._drag_to(cloth + Vector2(80, 40))
	table._release_at(cloth + Vector2(80, 40), false)
	check.call(not table._play.is_empty() and table._drag == "", "a tap on the cloth leaves the film rolling")
	check.call(not heard.has("refused"), "and says nothing: %s" % str(heard))
	var bar: Vector2 = table._metrics["bar"].get_center()
	table._press_at(bar)
	table._release_at(bar, false)
	check.call(not table._play.is_empty() and heard.has("refused"), "on the controls it is answered, and no more")
	table.queue_free()


## A key past the longest shot the server makes is left out, and a stall that jumps over a drop still sounds it, once.
static func _late_key_and_stall(root: Node, check: Callable) -> void:
	var shot := {"type": "shot", "durationMs": 1000, "tracks": [
			{"n": 0, "keys": [[0, 450, 500], [20000, 500, 500], [20001, 600, 500]], "pocket": null}]}
	var keys: PackedVector3Array = Model.shot([shot])["tracks"][0]["keys"]
	check.call(keys.size() == 2 and keys[1].x == 20000.0, "a key later than any shot is left out: %s" % str(keys))

	for seen: bool in [false, true]:
		var table: Node2D = load("res://pool/pool.tscn").instantiate()
		root.add_child(table)
		var heard: Array = []
		table._sounds.played.connect(func(sound: String) -> void: heard.append(sound))
		var view := {"mode": "bola-9", "balls": [{"n": 0, "x": 450, "y": 500}, {"n": 2, "x": 900, "y": 500}],
				"ballInHand": null, "scores": [], "fouls": [], "ballOn": null}
		var update := {"v": 1, "type": "update", "seq": 1, "view": view, "events": [], "animate": false,
				"secret": null}
		table.apply_update(Messages.parse(JSON.stringify(update)))
		update.merge({"seq": 2, "animate": true, "view": view.merged({"balls": [view["balls"][0]]}, true),
				"events": [{"type": "shot", "durationMs": 100, "tracks": [
						{"n": 2, "keys": [[0, 900, 500], [100, 2000, 0]], "pocket": 2}]}]}, true)
		table.apply_update(Messages.parse(JSON.stringify(update)))
		if seen: # the ball was seen to drop before the frame that ends the film
			table._move_balls(150.0)
		table._play["start"] = Time.get_ticks_msec() - 60000 # one long frame, past the end
		table._process(0.0)
		check.call(table._play.is_empty() and heard.count("pocket") == 1,
				"the drop is heard once, seen %s: %s" % [seen, heard])
		table.queue_free()


static func run(root: Node, check: Callable) -> void:
	_finger_aim(root, check)
	_reduced_rolls(root, check)
	_four_waiting(root, check)
	_ball_taken_off(root, check)
	_tap_keeps_film(root, check)
	_late_key_and_stall(root, check)
	_unsound_shot(root, check)
	var table: Node2D = load("res://pool/pool.tscn").instantiate()
	root.add_child(table)
	var sent: Array[Dictionary] = []
	table.intent.connect(func(_seq: int, intent: Dictionary) -> void: sent.append(intent))
	table.apply_table({"yourSeat": 0, "turnSeats": [0], "seats": [{"seat": 1, "name": "Nina", "connected": true}]})
	var view := {"mode": "bola-8", "balls": [{"n": 0, "x": 450, "y": 500}, {"n": 8, "x": 900, "y": 500}],
			"ballInHand": "anywhere", "scores": [], "groups": []}
	var legal := {"shot": true, "place": true, "targets": [8], "mustCallPocket": true}
	table.apply_update(Messages.parse(JSON.stringify({"v": 1, "type": "update", "seq": 1, "view": view, "events": [],
			"animate": false, "secret": {"seq": 1, "view": null, "legal": legal}})))
	table._wide = true
	_key(table, KEY_UP)
	_key(table, KEY_ENTER)
	check.call(sent.is_empty() and table._nag and table._power > 0.0, "no pocket called: it says so and keeps the power")
	_key(table, KEY_3)
	check.call(table._pocket == 2 and table._preview_now()["calledPocket"] == 2, "a number calls it, and it is seen")
	var cue: Vector2 = table._cue_at_rest()
	_key(table, KEY_B)
	_key(table, KEY_LEFT)
	check.call(table._held.x < cue.x and table._placing, "the arrows move the ball in hand")
	_key(table, KEY_ESCAPE)
	check.call(table._held == cue and sent.is_empty(), "Escape leaves it where it was")
	_key(table, KEY_ENTER)
	check.call(sent.size() == 1 and sent[0]["type"] == "shot" and sent[0].get("calledPocket") == 2,
			"and Enter shoots: %s" % str(sent))
	check.call(table._asks() == "Enviando…", "waiting is said")
	table.apply_table({"yourSeat": 0, "turnSeats": [1], "seats": [{"seat": 1, "name": "Nina", "connected": true}]})
	table.apply_update(Messages.parse(JSON.stringify({"v": 1, "type": "update", "seq": 2, "view": view,
			"events": [{"type": "tiebreak", "seat": 1}], "animate": false, "secret": null})))
	check.call(table._asks() == "Vez de Nina", "whose turn it is")
	check.call(table._news() == "Empate: a bola 7 decide. Sorteio: Nina sai", "the decider: " + table._news())
	table.apply_preview({"seq": 2, "seat": 1, "preview": LiveAim.preview(0.0, 0.0, Vector2.ZERO, Vector2.INF, 4)})
	check.call(table._live.shown.get("pocket") == 4, "their called pocket is taken")
	table.apply_update(Messages.parse(JSON.stringify({"v": 1, "type": "update", "seq": 3,
			"view": view.merged({"ended": "eight_wrong_pocket"}, true), "events": [], "animate": false, "secret": null})))
	table.apply_result({"result": {"reason": "score", "seats": [{"seat": 0, "outcome": "win"}]}})
	check.call(table._news() == "A 8 caiu na caçapa errada", "why the match ended")
	table.scale = Vector2.ONE * 2.0 # a dense screen: three canvas pixels to one of the page's
	table._density = 3.0
	check.call(table._finger(Rect2(0, 0, 44, 44)).size.x * table.scale.x >= 44.0 * 3.0, "a finger's size is in page pixels")
	table.queue_free()
	_last_points(root, check)

	check.call(Modes.ending({"mode": "regra-brasileira", "ended": "points",
			"scores": [{"seat": 0, "value": 8}, {"seat": 1, "value": 40}]}) == "40 a 8 pontos", "points decide")
	check.call(Modes.potted([3]) == "Caiu a 3" and Modes.potted([3, 5, 9]) == "Caíram a 3, a 5 e a 9", "what dropped")
	check.call(Model.shot([{"type": "shot", "durationMs": 1, "calledPocket": 5, "tracks": []}]).get("called") == 5,
			"the shot says what was called")
