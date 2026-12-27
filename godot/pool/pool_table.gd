extends "res://shared/game_table.gd"
## Pool scene: shows the server's table, turns touches and keys into shot and place intents and plays the server's
## tracks. It simulates nothing and decides no rule: the guide is a drawing.

const Table := preload("res://pool/geometry.gd")
const Modes := preload("res://pool/modes.gd")
const Model := preload("res://pool/model.gd")
const Tracks := preload("res://pool/tracks.gd")
const Aim := preload("res://pool/aim.gd")
const Ball := preload("res://pool/ball.gd")
const LiveAim := preload("res://pool/live_aim.gd")
const ShotSounds := preload("res://pool/shot_sounds.gd")
const Numbers := preload("res://pool/numbers.gd")
const Hud := preload("res://pool/hud.gd")
const Wood := preload("res://shared/wood/wood.gd")
const Ending := preload("res://shared/wood/ending.gd")
const Baked := preload("res://baked.gd")

const MAPLE := Color("e6c78e")
const BUTT := Color("6a4536")
const WELL := Color("3a2618") # the groove the force bar runs in
const INVALID := Color("ff8080")
const SPIN_DOT := Color("b3202e")

const STRIKE_MS := 250.0 # the cue's blow before the balls move
const DROP_MS := 200.0 # a ball sinking into its pocket
const POCKET_RING := 40.0 # table units: the ring round a pocket to be called
const PLACE_SECONDS := 0.22
const TOP_SPEED := 5000.0 # cue ball speed at power 1, only to draw how far the cue was pulled
const SPIN_BIG := 80.0
const LENS_BELOW := 24.0 # ball size on screen, in CSS pixels, under which the magnifier opens
const LENS_SIZE := 96.0
const LENS_ZOOM := 2.5
const KEY_POWER := 0.02
const FACE_UP_SECONDS := 0.35
const RESPOT_SECONDS := 0.35 # a ball put back fades in where it goes
# The rules give the next player this much more time (REMOVAL_MS in rules.ts): change both together.
const MARK_SECONDS := 0.6 # the ring says which ball a foul takes off
const CARRY_SECONDS := 0.7 # then it is lifted to its strip, or fades with reduced motion
const ROLL_AFTER := 0.15 # seconds from a pot to the roll
const KEY_STEP := 10.0 # sim units a press of an arrow moves the cue ball in hand
const KEY_SPIN := 0.1
const PULSE_MS := 2000
const TAP_SLOP := 10.0 # CSS pixels a finger may wander and still be a tap
const TAP_MS := 300
const AIM_ROLL := PI / 90.0 # 2 degrees: the most a lifting finger is taken to have moved the line
const POWER_ROLL := 0.08
const REPEAT_AFTER := 350 # ms an arrow is held before it turns by itself, then one step each REPEAT_EACH
const REPEAT_EACH := 50
const CENTRE := 53.0 # half the column of the controls: the narrow table moves there when they are gone
const CENTRE_SECONDS := 0.35

var _view := {}
var _balls := {} # number -> Ball node
var _angle := 0.0
var _power := 0.0
var _spin := Vector2.ZERO
var _pocket := -1 # called pocket
var _drag := "" # what the finger is moving: aim, power, place, spin, spin_button
var _grab := Vector2.ZERO # where the press was, or the offset to the cue ball being placed
var _held := Vector2.ZERO # where the cue ball is being put, in sim units
var _spin_open := false
var _sent := "" # type of the intent waiting for the server
var _play := {} # the shot being shown: {tracks, start, end, angle, power, mine}
var _foul := {} # {seat, code} of the last shot, until the next one
var _finished := false # the hub has shown the result: nothing is next
var _nudge := 0.0 # the rolling cue ball shivers when tapped too early
var _trail: Array = [] # [ms, value] of the aim or power being dragged, for the lift
var _bearing := NAN # where the finger of an aim drag stands around the cue ball
var _dragged := false # the aim finger went further than a tap
var _held_ms := 0 # when an arrow was pressed
var _steps := 0 # turned by holding it
var _area := Rect2()
var _to_design := Transform2D.IDENTITY # from sim units
var _metrics := Table.WIDE
var _live := LiveAim.new()
var _numbers := Numbers.new()
var _hud := Hud.new()
var _painter: Node2D # pool/cloth.gd, drawn once into _cloth
var _ending := Ending.new() # how the match ends on the wood
var _before := {} # the view before the shot being shown: the strip fills as the balls drop
var _hud_down := -1 # how many balls of that shot the strip already counts
var _tie := -1 # the seat drawn to play the decider, until the next shot
var _potted: Array = [] # what the last shot dropped
var _removed := {} # the ball the last step's foul took off: {seat, n, at}
var _leaving: Node2D # that ball, while it is taken off
var _taking := false # it has not left yet: nothing is offered and no turn is told
var _again := false # this person dropped a ball and keeps the table
var _keys := false # this person plays by keyboard: the pockets are numbered
var _placing := false # the arrows move the cue ball in hand
var _nag := false # a shot was tried with no pocket called
var _refused := false # the server refused the last shot
var _gain := {} # {pocket, text}: Regra brasileira points of the shot being shown
var _table_at := Transform2D.IDENTITY # the table where the composition puts it, before any centring
var _shift := 0.0: # how far the narrow table stands to the right of that
	set(value):
		_shift = value
		_apply_shift()
var _shift_to := 0.0
var _centring: Tween
var _hand_since := 0 # ticks at which the ball in hand was offered: its ring pulses for a while

var _cloth: Node2D # the baked table, placed as the table lies on screen
@onready var _under: Node2D = $Under
@onready var _ball_layer: Node2D = $Balls
@onready var _over: Node2D = $Over
@onready var _popup: Node2D = $Popup
@onready var _lens: Node2D = $Lens


func _ready() -> void:
	_painter = $Cloth
	var at := _painter.get_index()
	_cloth = Baked.new(_painter) # nothing of it redraws while the balls roll
	_cloth.name = "Cloth"
	_cloth._view.transparent_bg = true # the wood shows round the table's corners and shadow
	add_child(_cloth)
	move_child(_cloth, at)
	add_child(_ending)
	_under.draw.connect(_draw_under)
	_over.draw.connect(_draw_over)
	_popup.draw.connect(_draw_popup)
	_numbers.setup(Wood.HEAVY)
	add_child(_numbers)
	_hud.setup(_text)
	add_child(_hud)
	move_child(_hud, _popup.get_index())
	super()
	_bold.base_font = Wood.FACE # the wood's one type, over the base table's
	_bold.variation_embolden = 0.0


func _draw() -> void:
	Wood.table(self, _area)


func _process(delta: float) -> void:
	if _live.step(delta, _reduced):
		_place_remote_cue()
		_under.queue_redraw() # their called pocket
		_over.queue_redraw()
	if _drag == "left" or _drag == "right":
		var due := maxi(0, Time.get_ticks_msec() - _held_ms - REPEAT_AFTER) / REPEAT_EACH
		if due > _steps:
			_angle = Aim.fine(_angle, (due - _steps) * (-1 if _drag == "left" else 1))
			_steps = due
			_redraw()
	if _play.is_empty() and _my_turn() and _can_act():
		var changed := _live.to_send(_preview_now(), Time.get_ticks_msec())
		if not changed.is_empty():
			preview.emit(_seq, changed)
	if not _play.is_empty():
		var at := Time.get_ticks_msec() - float(_play["start"])
		if at >= _play["end"]:
			_finish_play()
			return
		_move_balls(at)
		# The cue is on screen until the blow lands, and for one frame more to clear it.
		if at < 0.0 or _play["cue"]:
			_play["cue"] = at < 0.0
			_over.queue_redraw()
	elif _can_place() and not _reduced and Time.get_ticks_msec() - _hand_since < PULSE_MS + 100:
		_over.queue_redraw() # the ring round the cue ball pulses


# --- the shared table ---------------------------------------------------------

func _design_size() -> Vector2:
	_metrics = Table.fitted(get_viewport_rect().size / _density) # its thresholds are in the page's pixels
	return _metrics["size"]


func _set_visible_area(area: Rect2) -> void:
	_area = area
	queue_redraw()


func _accepts_input() -> bool:
	return not _view.is_empty()


func _cancel_input() -> void:
	if _drag == "place":
		_held = _cue_at_rest()
		_place_cue_node()
	if _placing:
		_stop_placing(false)
	if not _pending:
		_power = 0.0
	_drag = ""
	_spin_open = false
	if is_node_ready():
		_lens.close()
		_redraw()


func _refresh(_animate: bool) -> void:
	if not is_node_ready():
		return
	_to_design = Table.sim_to_design(_wide)
	_table_at = Table.table_to_design(_wide)
	_cloth.transform = _table_at
	_painter.turn = _table_at.get_rotation()
	_cloth.fit(Rect2(Vector2(-24, -24), Table.TABLE + Vector2(48, 52)), scale.x * _table_at.get_scale().x)
	_apply_shift()
	_painter.mode = _view.get("mode", "")
	_painter.queue_redraw()
	for n: int in _balls:
		_style(n)
	if _view.is_empty():
		return
	if _play.is_empty():
		_rest_balls()
	else:
		_move_balls(Time.get_ticks_msec() - float(_play["start"]))
	_fill_hud()
	_redraw()
	if _ending._moment != "": # a turned phone: the paper follows the table, cut for the new width
		_ending._words = _end_words(_outcome())
		_ending._options["room"] = _metrics["size"].x - 40.0
		_ending.place(_end_at())


func _on_table_changed() -> void:
	_live.resend() # a new watcher has not seen this aim
	# Who was aiming dropped: their cue does not stay frozen over the table.
	if not _live.shown.is_empty() and _turn_seats.any(func(seat: int) -> bool:
			return not _seats.get(seat, {}).get("connected", false)):
		_live.reset()
		if _play.is_empty() and not _view.is_empty():
			_place_cue_node()
	_fill_hud() # names and whose turn
	if not _view.is_empty() and _play.is_empty():
		_redraw()


func _on_rejected() -> void:
	_power = 0.0
	if _sent == "place":
		_held = _cue_at_rest()
		_place_cue_node()
	_sent = ""
	_refused = true
	_sounds.play("refused")
	if _balls.has(0) and not _reduced:
		_shake(_balls[0], _balls[0].position, 0.0)
	_redraw()


# --- messages -----------------------------------------------------------------

func apply_update(message: Dictionary) -> void:
	var view := Model.view(message["view"])
	var secret := {}
	if message["secret"] != null:
		secret = Model.secret(message["secret"])
	if view.is_empty() or (message["secret"] != null and secret.is_empty()):
		failed.emit("malformed pool update")
		return
	var shot := Model.shot(message["events"])
	var was_mine := not _legal.is_empty()
	var mine := _sent == "shot"
	var cue_was: Vector2 = _cue_at_rest() if not _view.is_empty() else Vector2.INF
	var cue_on_screen: Vector2 = _balls[0].position if _balls.has(0) else Vector2.INF
	_before = _view
	_live.reset() # the other seat's aim goes with the next update
	# A rematch does not reload the scene. The same step can come again, with a late secret: that is not one.
	if _finished and message["seq"] != _seq:
		_finished = false
		_foul = {}
		_tie = -1
		_potted = []
		_removed = {}
	if not message["events"].is_empty():
		_removed = Model.removed(message["events"])
		_foul = Model.foul(message["events"])
		_tie = Model.tiebreak(message["events"])
		_potted = []
		for track: Dictionary in shot.get("tracks", []):
			if track["pocket"] >= 0 and track["n"] != 0:
				_potted.append(track["n"])
		_potted.sort()

	_seq = message["seq"]
	_forget_result(_seq) # a rematch does not reload the scene
	_ending.stop()
	_view = view
	_pending = false
	_sent = ""
	_drag = ""
	_placing = false
	_nag = false
	_refused = false
	_spin_open = false
	_power = 0.0
	_play = {}
	_settle_round += 1
	_sounds.hush() # a shot cut short stops being heard
	if is_instance_valid(_leaving):
		_leaving.queue_free()
	_taking = false
	_lens.close()
	var legal: Dictionary = secret.get("legal", {})
	_legal = [legal] if not legal.is_empty() and (legal["shot"] or legal["place"]) else []
	# A new turn starts clean; placing the cue ball keeps the spin and the called pocket.
	if not message["events"].is_empty() or not was_mine:
		_spin = Vector2.ZERO
		_pocket = -1
	if not _legal.is_empty() and (not was_mine or _cue_at_rest() != cue_was or not shot.is_empty()):
		_angle = Aim.first_aim(_view["balls"], legal["targets"])
	_held = _cue_at_rest()
	if not _legal.is_empty() and _legal[0]["place"]:
		_hand_since = Time.get_ticks_msec()
	if not message["events"].is_empty():
		_again = mine and not _legal.is_empty() and _legal[0]["shot"] and _foul.is_empty() and not _potted.is_empty()
	_gain = _points_gained(shot)
	_painter.mode = _view["mode"]
	_painter.queue_redraw()

	# With reduced motion too: in a game the motion is the information, so only what decorates goes (T-245).
	if not shot.is_empty() and message["animate"]:
		_start_play(shot, mine)
		return
	# A time out takes a ball off too, with no shot.
	var gone := _detach_removed() if message["animate"] and not message["events"].is_empty() else null
	_rest_balls()
	for n: int in _balls:
		_balls[n].face_up(0.0) # an update may cut a shot short
	_fill_hud()
	_redraw()
	var hold := 0.0
	# Somebody else's ball in hand: the cue ball travels to where it was put.
	if message["animate"] and not mine and cue_on_screen.is_finite() \
			and cue_on_screen.distance_to(_balls[0].position) > 1.0 and _legal.is_empty():
		var to: Vector2 = _balls[0].position
		_balls[0].position = cue_on_screen
		_feedback_tween(_balls[0]).tween_property(_balls[0], "position", to, PLACE_SECONDS)
		hold = PLACE_SECONDS
	if gone:
		hold = _carry_off(gone)
	_settle_after(hold, _seq)


## Regra brasileira: the points this shot added, to rise from the first pocket it used.
func _points_gained(shot: Dictionary) -> Dictionary:
	if shot.is_empty() or _view["mode"] != Modes.BRASILEIRA or _before.is_empty():
		return {}
	var had := {}
	for entry: Dictionary in _before["scores"]:
		had[entry["seat"]] = entry["value"]
	for entry: Dictionary in _view["scores"]:
		var more: int = entry["value"] - had.get(entry["seat"], entry["value"])
		if more <= 0:
			continue
		for track: Dictionary in shot["tracks"]:
			if track["pocket"] >= 0 and track["n"] != 0:
				return {"pocket": track["pocket"], "text": "+%d" % more}
	return {}


func _show_gain() -> void:
	if not _gain.is_empty() and not _turn_seats.is_empty(): # the last shot ends the match, which has its own
		_sounds.play("points") # the strip shows the new score
		_gain = {}


# --- balls and playback -------------------------------------------------------

## A shot rolls for as long as it takes, past any settle: the next step waits for it (game_table.gd, take).
func _still_shows() -> float:
	if _play.is_empty():
		return super()
	return maxf(0.001, (float(_play["start"]) + float(_play["end"]) - Time.get_ticks_msec()) / 1000.0)


## A tap while a step waits behind the shot: heard, and the cue ball shivers, never silence.
func _too_early() -> void:
	if _match_seat == null: # who only watches is not answered
		return
	_sounds.play("refused")
	if _reduced:
		return
	var shiver := create_tween()
	for offset: float in [-6.0, 6.0, -3.0, 0.0]:
		shiver.tween_property(self, "_nudge", offset, 0.04)


func apply_preview(message: Dictionary) -> void:
	# Late ones, and this person's own, are normal and dropped.
	if _view.is_empty() or not _play.is_empty() or message["seq"] != _seq or message["seat"] == _your_seat \
			or not _turn_seats.has(message["seat"]):
		return
	if _live.receive(message["preview"]):
		_live.step(0.0, _reduced)
		_place_remote_cue()
		_under.queue_redraw()
		_over.queue_redraw()


func apply_result(message: Dictionary) -> void:
	_placing = false
	_live.reset()
	super(message)
	_finished = true
	_fill_hud()
	_redraw()


## The end waits for the balls to rest (the winner is not told before the ball drops), then the shared paper lands.
func _play_end() -> void:
	if not _play.is_empty():
		return
	var delay := 0.0 if _replayed else maxf(0.0, (_rest_at - Time.get_ticks_msec()) / 1000.0)
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(_throw_end.bind(_settle_round))
	else:
		_throw_end(_settle_round)


func _throw_end(round_id: int) -> void:
	if round_id != _settle_round or _result.is_empty():
		return
	var outcome := _outcome()
	var moment := "win" if _winner_seat() >= 0 else "tie"
	if outcome != "":
		moment = {"win": "win", "loss": "loss"}.get(outcome, "tie")
	var options := {"small": Modes.ending(_view) if not _view.is_empty() else "", "room": _metrics["size"].x - 40.0,
			"motion": not _reduced and not _replayed}
	if _result.has("reason") and ENDED.has(_result["reason"]):
		options["small"] = ENDED[_result["reason"]]
	if not _replayed:
		options["sound"] = _sounds.play
	_ending.play(moment, _end_words(outcome), _end_at(), options)


## This person's side of the result; "" for who only watches.
func _outcome() -> String:
	for entry: Dictionary in _result.get("seats", []):
		if _match_seat != null and int(entry["seat"]) == _match_seat:
			return entry["outcome"]
	return ""


## Over the middle of the table.
func _end_at() -> Vector2:
	return _table_at * (Table.TABLE / 2.0) + Vector2(_shift_to, 0)


func _end_pause() -> float:
	return Ending.LIFE["win"] - 1.1


func before_update(message: Dictionary) -> void:
	super(message)
	_ending.stop()


## Ball in hand of the other seat: the cue ball follows where they hold it.
func _place_remote_cue() -> void:
	if _live.shown.is_empty() or _view["ball_in_hand"].is_empty() or not _balls.has(0):
		return
	var cue: Vector2 = _live.shown["cue"]
	_balls[0].position = _to_design * (cue if cue.is_finite() else _cue_at_rest())


func _preview_now() -> Dictionary:
	var cue := Vector2.INF
	if (_drag == "place" or _placing) and Aim.spot_is_free(_held, _view["balls"], _view["ball_in_hand"]):
		cue = _held
	return LiveAim.preview(_angle, _power, _spin, cue, _pocket if _must_call() else -1)


func _cue_at_rest() -> Vector2:
	return _view["balls"][0] if not _view.is_empty() else Vector2.ZERO


func _cue_position() -> Vector2:
	return _held if _drag == "place" or _placing or _sent == "place" else _cue_at_rest()


func _place_cue_node() -> void:
	if _balls.has(0) and _play.is_empty():
		_balls[0].position = _to_design * _cue_position()


func _style(n: int) -> void:
	_balls[n].setup(Modes.look(_view.get("mode", ""), n), Table.ball_radius(_wide), _numbers.get_texture())


## One node for each of these numbers, and no other.
func _keep_balls(numbers: Array) -> void:
	for n: int in _balls.keys():
		if not n in numbers:
			_balls[n].queue_free()
			_balls.erase(n)
	for n: int in numbers:
		if not _balls.has(n):
			var ball := Ball.new()
			_ball_layer.add_child(ball)
			_balls[n] = ball
		_style(n)
		_balls[n].scale = Vector2.ONE
		_balls[n].modulate = Color.WHITE
		_balls[n].visible = true


func _rest_balls() -> void:
	_stop_feedback()
	_keep_balls(_view["balls"].keys())
	for n: int in _balls:
		_balls[n].position = _to_design * (_cue_position() if n == 0 else _view["balls"][n])


func _start_play(shot: Dictionary, mine: bool) -> void:
	_stop_feedback()
	var tracks := {}
	for track: Dictionary in shot["tracks"]:
		tracks[track["n"]] = track
	var numbers: Array = _view["balls"].keys()
	for n: int in tracks:
		if not n in numbers:
			numbers.append(n) # potted in this shot
	# The ball the foul takes off leaves only after all is still: until then it is on the table.
	if not _removed.is_empty() and not _removed["n"] in numbers:
		numbers.append(_removed["n"])
	_keep_balls(numbers)
	for n: int in _balls:
		var at: Vector2 = Tracks.sample(tracks[n]["keys"], 0.0) if tracks.has(n) else \
				_view["balls"].get(n, _removed.get("at", Vector2.ZERO))
		_balls[n].position = _to_design * at
	var leaving := Tracks.departure(tracks[0]["keys"]) if tracks.has(0) else Vector2.ZERO
	_play = {
		"tracks": tracks, "start": Time.get_ticks_msec() + STRIKE_MS, "end": shot["duration_ms"] + DROP_MS,
		"angle": leaving.angle(), "power": clampf(leaving.length() / TOP_SPEED, 0.05, 1.0), "mine": mine,
		"cue": not leaving.is_zero_approx(), "called": shot.get("called", -1), "dropped": {},
	}
	_hud_down = -1
	_fill_hud()
	_redraw()
	var blow := STRIKE_MS / 1000.0
	if _play["cue"]:
		_sounds.play("strike", blow, maxf(_play["power"], 0.3))
	for entry in ShotSounds.of(tracks, _before.get("breaking", false)):
		if entry["sound"] == "pocket":
			continue # a dropped ball is a capture, heard with its ring
		_sounds.play(entry["sound"], blow + entry["at"] / 1000.0, entry["strength"])
	if tracks.has(0) and tracks[0]["pocket"] >= 0: # no ring rings for the cue ball
		var keys: PackedVector3Array = tracks[0]["keys"]
		_fall(blow + keys[keys.size() - 1].x / 1000.0)


func _move_balls(at: float) -> void:
	var down := 0
	for n: int in _play["tracks"]:
		var track: Dictionary = _play["tracks"][n]
		var keys: PackedVector3Array = track["keys"]
		var ball: Node2D = _balls[n]
		var sunk := 0.0
		if track["pocket"] >= 0:
			sunk = clampf((at - keys[keys.size() - 1].x) / DROP_MS, 0.0, 1.0)
		var spot := _to_design * Tracks.sample(keys, maxf(at, 0.0))
		if sunk > 0.0:
			spot = spot.lerp(_table_at * Table.POCKET_SPOTS[track["pocket"]], sunk)
		if sunk > 0.0 and n != 0 and not _play["dropped"].has(n):
			_play["dropped"][n] = true
			_ring(n, track["pocket"])
		if sunk >= 1.0:
			down += 1
		if ball.visible:
			ball.roll(spot - ball.position)
		ball.position = spot + Vector2(_nudge if n == 0 else 0.0, 0)
		ball.scale = Vector2.ONE * (1.0 - 0.5 * sunk)
		ball.modulate.a = 1.0 - sunk
		ball.visible = sunk < 1.0
	if down != _hud_down:
		_hud_down = down
		_fill_hud()


## Where a pocket shows now, for what is drawn outside the moved layers.
func _pocket_at(pocket: int) -> Vector2:
	return _table_at * Table.POCKET_SPOTS[pocket] + Vector2(_shift_to, 0)


## A dropped ball is heard falling into its pocket.
func _ring(_n: int, _pocket: int) -> void:
	_fall()


## The drop, then the ball rolling away under the table.
func _fall(delay := 0.0) -> void:
	_sounds.play("pocket", delay)
	_sounds.play("pocket_roll", delay + ROLL_AFTER)


## The node of the ball a foul took off, taken out of the table's own; null when there is none to show.
func _detach_removed() -> Node2D:
	if _removed.is_empty() or not _balls.has(_removed["n"]):
		return null
	var node: Node2D = _balls[_removed["n"]]
	_balls.erase(_removed["n"])
	node.position = _to_design * _removed["at"]
	_taking = true
	return node


## Takes the ball off: a brick ring says which, then it is lifted into its strip; with reduced motion it fades where it
## lies. Returns how long it takes.
func _carry_off(node: Node2D) -> float:
	_leaving = node
	var radius := Table.ball_radius(_wide)
	var ring := Node2D.new()
	ring.draw.connect(func() -> void: ring.draw_arc(Vector2.ZERO, radius * 1.5, 0.0, TAU, 40, Wood.BRICK, 3.0, true))
	node.add_child(ring)
	node.z_index = 1 # over the strip it flies into
	var tween := node.create_tween()
	tween.tween_interval(MARK_SECONDS)
	var to := _hud.spot(_removed["n"])
	if _reduced or not to.is_finite():
		tween.tween_property(node, "modulate:a", 0.0, CARRY_SECONDS)
	else:
		tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(node, "scale", Vector2.ONE * 1.6, CARRY_SECONDS * 0.3)
		tween.tween_property(node, "position", to - _ball_layer.position, CARRY_SECONDS * 0.7)
		tween.parallel().tween_property(node, "scale", Vector2.ONE * 0.6 * Hud.RADIUS / radius, CARRY_SECONDS * 0.7)
	tween.tween_callback(_taken)
	tween.tween_callback(node.queue_free)
	_sounds.play("capture", MARK_SECONDS)
	return MARK_SECONDS + CARRY_SECONDS


## The ball has left: the controls and the turn come.
func _taken() -> void:
	_taking = false
	_fill_hud()
	_redraw()


func _finish_play() -> void:
	# A long frame may jump past a drop: the ball is still heard falling, once.
	for n: int in _play["tracks"]:
		var pocket: int = _play["tracks"][n]["pocket"]
		if pocket >= 0 and n != 0 and not _play["dropped"].has(n):
			_ring(n, pocket)
	var gone := _detach_removed()
	var ends := {}
	for n: int in _balls:
		if _balls[n].visible:
			ends[n] = _balls[n].position
	_play = {}
	_rest_balls()
	for n: int in _balls:
		_balls[n].face_up(FACE_UP_SECONDS)
	_fade_respotted(ends)
	_show_gain()
	_fill_hud()
	var hold := _carry_off(gone) if gone else 0.0 # after _fill_hud: it flies to the strip as it is now
	_redraw()
	_settle_after(hold, _seq) # the shared table holds "animated" for the end effect of a match
	if not _result.is_empty():
		_play_end()



## A ball that is not where the shot left it (the 8, the 9, a colour or the cue ball put back) fades in there.
func _fade_respotted(ends: Dictionary) -> void:
	var placed := false
	for n: int in _balls:
		var ball: Node2D = _balls[n]
		if ends.has(n) and ends[n].distance_to(ball.position) <= 2.0:
			continue
		placed = true
		ball.modulate.a = 0.0
		_feedback_tween(ball).tween_property(ball, "modulate:a", 1.0, RESPOT_SECONDS)
	if placed:
		_sounds.play("piece")


# --- pocketed balls -----------------------------------------------------------

## While a shot plays, the strip shows the table before it, less the balls that have dropped so far.
func _fill_hud() -> void:
	if _view.is_empty():
		return
	var view := _view
	var on_table: Array = _view["balls"].keys()
	if not _play.is_empty() and not _before.is_empty():
		view = _before
		var at := Time.get_ticks_msec() - float(_play["start"])
		on_table = _before["balls"].keys().filter(func(n: int) -> bool:
			var track: Variant = _play["tracks"].get(n)
			return track == null or track["pocket"] < 0 or at < track["keys"][track["keys"].size() - 1].x + DROP_MS)
	if view["mode"] != "bola-8":
		var rows := _versus_rows(view, on_table)
		var last: Dictionary = rows.back() # the balls in order, after their title
		var width := maxf(130.0, _label_width([last["label"]]))
		if last["keyed"]:
			width = maxf(width, _label_width([last["note"]]) + 16.0) # the mark stands before the words
		_hud.show_rows(rows, view["mode"], _numbers.get_texture(), width, _metrics.get("font", 0.0))
		return
	var trays := Modes.trays(view, on_table, _match_seat)
	var places: Array = _metrics["trays"] if trays.size() > 1 else [_metrics["tray"]]
	# Room for the longest words the strip says, so that a ball still in play never lies over them.
	var label_width := maxf(150.0, _label_width(["Listradas: faltam 7", "Lisas: falta a 8"])) if trays.size() > 1 \
			else maxf(118.0, _label_width(["Lisas ou listradas"]))
	if _metrics.has("foul_y"): # a strip to a row: the names take what the balls leave
		var names := trays.map(func(tray: Dictionary) -> String:
			return _player_name(tray["seat"], INF) if tray["seat"] >= 0 else "")
		var balls_width := 7.0 * (Hud.RADIUS * 2.0 + 3.0) + 8.0
		label_width = minf(maxf(label_width, _label_width(names)), places[0].size.x - balls_width)
	var rows: Array = []
	for i in mini(trays.size(), places.size()):
		var tray: Dictionary = trays[i]
		var label := "Mesa aberta"
		var note := "Lisas ou listradas"
		if tray["seat"] >= 0:
			var group: String = Modes.GROUPS[tray["group"]]["name"]
			label = _player_name(tray["seat"], label_width - 16.0)
			note = "%s: falta a 8" % group if tray["left"] == 0 else "%s: faltam %d" % [group, tray["left"]]
			if _finished and tray["left"] == 0: # nothing is left to ask of them
				note = ""
		rows.append({"rect": places[i], "border": _turn_border(tray["seat"]), "label": label, "note": note,
				"balls": tray["balls"]})
	_hud.show_rows(rows, view["mode"], _numbers.get_texture(), label_width, _metrics.get("font", 0.0))


## The width a strip's title needs at the panel's text size; 0 while the composition's own widths hold.
func _label_width(lines: Array) -> float:
	var font: float = _metrics.get("font", 0.0)
	if font <= 0.0:
		return 0.0
	return lines.reduce(func(widest: float, line: String) -> float: return maxf(widest, _text_width(line, font)), 0.0) + 16.0


## The panel's text: the composition's own size, or the larger one of a small canvas.
func _panel_size(own: float) -> float:
	return maxf(own, _metrics.get("font", 0.0))


func _versus_rows(view: Dictionary, on_table: Array) -> Array:
	var strip := Modes.versus(view, on_table, _match_seat)
	var risky := _risky()
	var rows: Array = []
	for i in mini(strip["players"].size(), _metrics["versus"].size()):
		var player: Dictionary = strip["players"][i]
		var rect: Rect2 = _metrics["versus"][i]
		rows.append({"rect": rect, "border": _turn_border(player["seat"]),
				"label": _player_name(player["seat"], rect.size.x - 16.0), "note": player["note"], "balls": []})
	var next := "Bolas"
	if not _finished and view["ball_on"] >= 0:
		next = "Bola da vez: %d" % view["ball_on"]
	var balls: Array = strip["balls"]
	balls = balls.map(func(ball: Dictionary) -> Dictionary:
		return ball.merged({"on": ball["on"] and not _finished, "risk": ball["n"] in risky}, true))
	rows.append({"rect": _metrics["sequence"], "border": Color.TRANSPARENT, "label": next,
			"note": "" if risky.is_empty() else "errar é falta", "keyed": not risky.is_empty(), "balls": balls})
	return rows


## Regra brasileira: the balls that are a foul when this person touches one first and does not pot it.
func _risky() -> Array:
	if _finished or not _play.is_empty() or not _my_turn():
		return []
	return _legal[0].get("punished", [])


## Whose turn it is is told when the balls rest, not while they roll.
func _turn_border(seat: int) -> Color:
	return Wood.CHOICE if not _finished and _play.is_empty() and not _taking and _turn_seats.has(seat) else Color.TRANSPARENT


## Names are user input: plain text, on one line, shortened to the width.
## The name cut to `width` as drawn at `size`; by default the size of a strip's title.
func _player_name(seat: int, width: float, size := _panel_size(14.0)) -> String:
	if _is_you(seat):
		return "Você"
	var shown: String = _names.get(seat, "Cadeira %d" % (seat + 1))
	shown = shown.replace("\n", " ").left(32)
	if _text_width(shown, size) <= width:
		return shown
	while shown.length() > 1 and _text_width(shown + "…", size) > width:
		shown = shown.left(shown.length() - 1)
	return shown + "…"


# --- turn ---------------------------------------------------------------------

## This person has a shot to play and the table is still.
func _my_turn() -> bool:
	return not _legal.is_empty() and _legal[0]["shot"] and _play.is_empty() and not _taking


func _can_place() -> bool:
	return _my_turn() and _can_act() and _legal[0]["place"]


func _must_call() -> bool:
	return _my_turn() and _legal[0]["must_call"]


func _shoot() -> void:
	if _must_call() and _pocket < 0:
		_nag = true # the pockets flash and the table says to call one
		_sounds.play("refused")
		return
	_sent = "shot"
	_emit_intent(Aim.shot(_angle, _power, _spin, _pocket if _must_call() else -1))


# --- input --------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if _accepts_input() and event.pressed and _my_turn() and _can_act():
			_press_key(event)
		return
	super(event)


## Arrows aim and set the power, Enter shoots; 1 to 6 call a pocket; W A S D put spin and X clears it; with the ball
## in hand B takes it, the arrows move it, Enter puts it down and Escape lets it be.
func _press_key(event: InputEventKey) -> void:
	var arrow: Vector2 = {
		KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN,
	}.get(event.keycode, Vector2.ZERO)
	var twist: Vector2 = {
		KEY_A: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_W: Vector2.DOWN, KEY_S: Vector2.UP,
	}.get(event.keycode, Vector2.ZERO) # in spin, up is positive
	var enter: bool = event.keycode in [KEY_ENTER, KEY_KP_ENTER]
	if _placing:
		if arrow != Vector2.ZERO:
			# The arrows move on screen; the narrow table is turned.
			var way := _to_design.affine_inverse().basis_xform(arrow).normalized()
			_held = (_held + way * KEY_STEP * (4.0 if event.shift_pressed else 1.0)).clamp(Vector2.ZERO, Table.SIZE)
			_place_cue_node()
		elif enter and not event.echo:
			_stop_placing(true)
		elif event.keycode in [KEY_ESCAPE, KEY_B]:
			_stop_placing(false)
		else:
			return
	elif arrow.x != 0.0:
		_angle = Aim.fine(_angle, int(arrow.x))
	elif arrow.y != 0.0:
		_power = clampf(_power - arrow.y * KEY_POWER, 0.0, 1.0)
	elif enter:
		if _power > 0.0 and not event.echo:
			_shoot()
	elif twist != Vector2.ZERO:
		_spin = (_spin + twist * KEY_SPIN).limit_length(1.0)
	elif event.keycode == KEY_X:
		_spin = Vector2.ZERO
	elif event.keycode == KEY_B and _can_place():
		_placing = true
		_held = _cue_at_rest()
	elif _must_call() and event.keycode >= KEY_1 and event.keycode <= KEY_6:
		_call_pocket(event.keycode - KEY_1)
	elif _must_call() and event.keycode >= KEY_KP_1 and event.keycode <= KEY_KP_6:
		_call_pocket(event.keycode - KEY_KP_1)
	else:
		return
	_keys = true
	_refused = false
	_redraw()


func _call_pocket(pocket: int) -> void:
	_pocket = pocket
	_nag = false
	_sounds.play("button")


## Puts the cue ball in hand down where the arrows took it, or back.
func _stop_placing(down: bool) -> void:
	_placing = false
	if down and not _held.is_equal_approx(_cue_at_rest()) \
			and Aim.spot_is_free(_held, _view["balls"], _view["ball_in_hand"]):
		_sent = "place"
		_held = _held.round()
		_emit_intent(Aim.place(_held))
	else:
		_held = _cue_at_rest()
	_place_cue_node()


## A control's touch area: what is drawn, grown to 44 px of the page.
func _finger(control: Rect2) -> Rect2:
	return control.grow(maxf(0.0, (44.0 * _density / scale.x - control.size.x) / 2.0))


func _press_at(at: Vector2) -> void:
	# A tap never ends the roll, for anyone (T-245): it is swallowed, and only one on the controls is answered.
	if not _play.is_empty() or _taking or (_holding() and _legal.is_empty()):
		if _on_controls(at):
			_too_early()
		return
	if not _my_turn() or not _can_act():
		return
	if _shift != _shift_to: # still moving back: the finger aims at where it is going
		_centring.kill()
		_shift = _shift_to
	if _placing:
		_stop_placing(false)
	_refused = false
	_grab = at
	if _spin_open:
		if at.distance_to(_spin_centre()) <= SPIN_BIG + 16.0:
			_drag = "spin"
			_spin = Aim.spin(at - _spin_centre(), SPIN_BIG)
		else:
			_spin_open = false
	elif at.distance_to(_metrics["spin"]) <= _metrics["spin_radius"] + 8.0:
		_spin_open = true
		_drag = "spin_button"
	elif _finger(_metrics["left"]).has_point(at):
		_hold_arrow("left", -1)
	elif _finger(_metrics["right"]).has_point(at):
		_hold_arrow("right", 1)
	elif _must_call() and _pocket_under(at) >= 0 and not _metrics["bar"].has_point(at):
		_call_pocket(_pocket_under(at))
	elif _metrics["bar"].grow(6.0).has_point(at):
		_drag = "power"
		_power = 0.0
		_trail = [[Time.get_ticks_msec(), 0.0]]
	elif _can_place() and at.distance_to(_to_design * _cue_at_rest()) <= maxf(
			Table.ball_radius(_wide) * 2.0, 22.0 * DisplayServer.screen_get_scale() / scale.x):
		_drag = "place"
		_held = _cue_at_rest()
		_grab = _held - _to_design.affine_inverse() * at
	elif (_cloth.transform * Rect2(Vector2.ZERO, Table.TABLE)).has_point(at):
		_drag = "aim"
		_dragged = false
		_bearing = _bearing_of(at)
		_trail = [[Time.get_ticks_msec(), _angle]]
		_look(at)
	_redraw()


## The bar, the two arrows and the spin button, where a finger means to do something.
func _on_controls(at: Vector2) -> bool:
	return _metrics["bar"].grow(6.0).has_point(at) or _finger(_metrics["left"]).has_point(at) \
			or _finger(_metrics["right"]).has_point(at) or at.distance_to(_metrics["spin"]) <= _metrics["spin_radius"] + 8.0


func _hold_arrow(way: String, step: int) -> void:
	_drag = way
	_held_ms = Time.get_ticks_msec()
	_steps = 0
	_angle = Aim.fine(_angle, step)


func _drag_to(at: Vector2) -> void:
	match _drag:
		"aim":
			_turn_aim(at)
		"power":
			_power = _power_at(at)
			_trail.append([Time.get_ticks_msec(), _power])
		"place":
			_held = (_to_design.affine_inverse() * at + _grab).clamp(Vector2.ZERO, Table.SIZE)
			_place_cue_node()
			_magnify(at, _held)
		"spin":
			_spin = Aim.spin(at - _spin_centre(), SPIN_BIG)
		_:
			return
	_redraw()


func _release_at(at: Vector2, canceled: bool) -> void:
	var drag := _drag
	_drag = ""
	_lens.close()
	match drag:
		"aim":
			# A tap is short: a finger resting, or a correction within the slop, must not throw the aim away.
			if not canceled and not _dragged and Time.get_ticks_msec() - _trail[0][0] < TAP_MS:
				_point_at(at) # a tap points at the spot
			elif not canceled:
				_angle = Aim.settled(_trail, Time.get_ticks_msec(), AIM_ROLL)
		"power":
			# A tap on the bar is not a shot: it has to be pulled.
			if not canceled and at.distance_to(_grab) >= 8.0 and _power_at(at) > 0.0:
				_trail.append([Time.get_ticks_msec(), _power_at(at)])
				_power = Aim.settled(_trail, Time.get_ticks_msec(), POWER_ROLL)
				_shoot()
			if _sent != "shot":
				_power = 0.0
		"place":
			var moved := not _held.is_equal_approx(_cue_at_rest())
			if not canceled and moved and Aim.spot_is_free(_held, _view["balls"], _view["ball_in_hand"]):
				_sent = "place"
				_held = _held.round()
				_emit_intent(Aim.place(_held))
			else:
				_held = _cue_at_rest()
			_place_cue_node()
		"spin":
			_spin_open = false
	_redraw()


## Dragging anywhere turns the line round the cue ball (ux.md): the finger never has to cover what it aims at, and
## the further it is, the finer it turns.
func _turn_aim(at: Vector2) -> void:
	if not _dragged and at.distance_to(_grab) <= TAP_SLOP * DisplayServer.screen_get_scale() / scale.x:
		return
	_dragged = true
	var bearing := _bearing_of(at)
	if not is_nan(bearing) and not is_nan(_bearing):
		_angle = wrapf(_angle + angle_difference(_bearing, bearing), -PI, PI)
	_bearing = bearing
	_trail.append([Time.get_ticks_msec(), _angle])
	_look(at)


## The finger's direction from the cue ball; NAN on top of it, where a hair's move would spin the line.
func _bearing_of(at: Vector2) -> float:
	var point := _to_design.affine_inverse() * at
	var cue := _cue_at_rest()
	return cue.angle_to_point(point) if point.distance_to(cue) > 3.0 * Table.BALL_RADIUS else NAN


func _point_at(at: Vector2) -> void:
	var point := _to_design.affine_inverse() * at
	var cue := _cue_at_rest()
	if point.distance_to(cue) > Table.BALL_RADIUS:
		_angle = cue.angle_to_point(point)


## The magnifier looks at the contact: half way between the two ball centres.
func _look(finger: Vector2) -> void:
	var guide := _guide()
	var contact: Vector2 = guide["point"]
	if guide["target"] >= 0:
		contact = contact.lerp(_view["balls"][guide["target"]], 0.5)
	_magnify(finger, contact)


func _power_at(at: Vector2) -> float:
	var bar: Rect2 = _metrics["bar"]
	var half := minf(bar.size.x, bar.size.y) / 2.0
	var axis := 0 if _wide else 1
	return Aim.power(at[axis], bar.position[axis] + half, bar.end[axis] - half)


## The whole of the ring drawn round a pocket calls it, and never less than a finger.
func _pocket_under(at: Vector2) -> int:
	var reach := maxf((POCKET_RING + 3.0) * _cloth.scale.x, 22.0 * DisplayServer.screen_get_scale() / scale.x)
	for i in Table.POCKET_SPOTS.size():
		if at.distance_to(_cloth.transform * Table.POCKET_SPOTS[i]) <= reach:
			return i
	return -1


func _guide() -> Dictionary:
	var balls: Dictionary = _view["balls"].duplicate()
	balls[0] = _cue_position()
	return Aim.ghost(balls, _angle)


## Opens the magnifier over `point` (sim units) when the balls are too small to aim by eye under a finger.
func _magnify(finger: Vector2, point: Vector2) -> void:
	var dpr := DisplayServer.screen_get_scale()
	if 2.0 * Table.ball_radius(_wide) * scale.x / dpr >= LENS_BELOW:
		return
	var radius := LENS_SIZE / 2.0 * dpr / scale.x
	var corner := _area.grow(-radius - 8.0)
	var centre := Vector2(
		corner.position.x if finger.x > _area.get_center().x else corner.end.x,
		corner.position.y if finger.y > _area.get_center().y else corner.end.y)
	_lens.open(centre, radius, scale.x, position + _to_design * point * scale.x, LENS_ZOOM)


# --- drawing ------------------------------------------------------------------

## With nothing for this person to do, the narrow table takes the middle; it moves only while the balls rest.
func _centre() -> void:
	if not _play.is_empty() or _taking: # the ball flies to where the strip is now
		return
	var to := CENTRE if not _wide and not _view.is_empty() and (_finished or _legal.is_empty()) else 0.0
	if to == _shift_to:
		return
	_shift_to = to
	if _centring:
		_centring.kill()
	if _reduced or _wide:
		_shift = to
		return
	_centring = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_centring.tween_property(self, "_shift", to, CENTRE_SECONDS)


## The table, its balls and what is drawn under them move together; the strip and the words stay.
func _apply_shift() -> void:
	if not is_node_ready():
		return
	var by := Vector2(_shift, 0)
	_cloth.position = _table_at.origin + by
	_under.position = by
	_ball_layer.position = by
	_over.queue_redraw()


func _redraw() -> void:
	_centre()
	_under.queue_redraw()
	_over.queue_redraw()
	_popup.queue_redraw()


## Called pocket and the guide, under the balls.
func _draw_under() -> void:
	if _view.is_empty():
		return
	_draw_ball_on()
	if not _my_turn():
		# What the other seat called is shown to everyone, aiming and while the shot rolls.
		var called: int = _play.get("called", -1) if not _play.is_empty() else _theirs().get("pocket", -1)
		if called >= 0:
			_draw_called(called)
		return
	if _can_place() and _view["ball_in_hand"] == "d":
		_draw_d()
	elif _can_place() and _view["ball_in_hand"] == "kitchen":
		_draw_kitchen()
	var table_unit: float = _cloth.scale.x
	if _must_call():
		for i in Table.POCKET_SPOTS.size():
			var spot: Vector2 = _cloth.transform * Table.POCKET_SPOTS[i]
			if i == _pocket:
				_draw_called(i)
			else:
				for dash in 10:
					var from := TAU * dash / 10.0
					_under.draw_arc(spot, (POCKET_RING - 2.0) * table_unit, from, from + TAU / 18.0, 6,
							INVALID if _nag else Wood.PAPER, 4.0 if _nag else 2.0, true)
	if _drag == "place" or _placing:
		return # no guide while the cue ball is in the fingers
	var guide := _guide()
	var radius := Table.ball_radius(_wide)
	var cue := _to_design * _cue_position()
	var ghost: Vector2 = _to_design * guide["point"]
	if cue.distance_to(ghost) > radius * 2.0:
		var towards := cue.direction_to(ghost)
		_under.draw_dashed_line(cue + towards * radius, ghost - towards * radius, Palette.TEXT, 1.5, 5.0, true, true)
	_under.draw_arc(ghost, radius, 0.0, TAU, 32, Palette.TEXT, 1.5, true)
	if guide["target"] >= 0:
		var from: Vector2 = _to_design * _view["balls"][guide["target"]]
		var to: Vector2 = _to_design * guide["path_end"]
		if from.distance_to(to) > radius:
			_under.draw_dashed_line(from + from.direction_to(to) * radius, to, MAPLE, 2.0, 5.0, true, true)


func _draw_called(pocket: int) -> void:
	var spot: Vector2 = _table_at * Table.POCKET_SPOTS[pocket]
	var radius: float = POCKET_RING * _cloth.scale.x
	var colour := Wood.CHOICE if _my_turn() else Palette.TEXT # yellow is for who plays now
	_under.draw_circle(spot, radius, Color(colour, 0.55), true, -1.0, true)
	_under.draw_arc(spot, radius, 0.0, TAU, 40, Wood.PAPER, 3.0, true)


## Ball in hand behind the head string: the area is shaded, as the D is.
func _draw_kitchen() -> void:
	var area := _to_design * Rect2(0, 0, Table.HEAD_STRING, Table.SIZE.y)
	_under.draw_rect(area, Color(Wood.CHOICE, 0.1))
	_under.draw_rect(area, Wood.CHOICE, false, 2.0)


## Bola 9 and Regra brasileira: a ring round the next ball, yellow only for whoever plays now (ux.md).
func _draw_ball_on() -> void:
	if _finished or not _play.is_empty() or not _view["balls"].has(_view["ball_on"]):
		return
	var at: Vector2 = _to_design * _view["balls"][_view["ball_on"]]
	var radius := Table.ball_radius(_wide) * 1.55
	var colour := Wood.CHOICE if _my_turn() else Color(Palette.TEXT, 0.85)
	_under.draw_circle(at, radius, Color(colour, 0.18), true, -1.0, true)
	_under.draw_arc(at, radius, 0.0, TAU, 32, Wood.PAPER, 2.5, true)


## Where the cue ball in hand may go in Regra brasileira.
func _draw_d() -> void:
	var edge := PackedVector2Array()
	for i in 25:
		var turn := PI / 2.0 + PI * i / 24.0
		edge.append(_to_design * (Table.D_CENTRE + Vector2.from_angle(turn) * Table.D_RADIUS))
	edge.append(edge[0])
	_under.draw_colored_polygon(edge.slice(0, -1), Color(Wood.CHOICE, 0.1))
	_under.draw_polyline(edge, Wood.CHOICE, 2.0, true)


func _draw_over() -> void:
	if _view.is_empty():
		return
	var radius := Table.ball_radius(_wide)
	var mine := _play.is_empty() and _my_turn()
	_over.draw_set_transform(Vector2(_shift, 0))
	if not _play.is_empty():
		_draw_strike()
	elif mine:
		var cue := _to_design * _cue_position()
		if _can_place() or _sent == "place":
			if (_drag == "place" or _placing) and not Aim.spot_is_free(_held, _view["balls"], _view["ball_in_hand"]):
				_over.draw_arc(cue, radius + 4.0, 0.0, TAU, 32, INVALID, 3.0, true)
				var arm := Vector2.ONE * radius * 0.6
				_over.draw_line(cue - arm, cue + arm, INVALID, 3.0, true)
				_over.draw_line(cue + arm * Vector2(1, -1), cue - arm * Vector2(1, -1), INVALID, 3.0, true)
			else:
				var still: bool = _reduced or Time.get_ticks_msec() - _hand_since >= PULSE_MS
				var beat := 0.0 if still else (sin(Time.get_ticks_msec() / 160.0) + 1.0) * 2.0
				_over.draw_arc(cue, radius + 4.0 + beat, 0.0, TAU, 32, Wood.CHOICE, 2.5, true)
		if _refused:
			_over.draw_arc(cue, radius + 9.0, 0.0, TAU, 32, INVALID, 3.0, true)
		if _drag != "place" and not _placing:
			_draw_cue(cue, _angle, 8.0 + _power * 90.0)
	elif not _theirs().is_empty():
		_draw_other_aim(_live.shown["angle"], _live.shown["power"])
	for n: int in _risky():
		if _view["balls"].has(n):
			Hud.risk_mark(_over, _to_design * _view["balls"][n] + Vector2(radius, -radius), 7.0)
	_over.draw_set_transform(Vector2.ZERO)
	if mine:
		_draw_controls()
		if _keys and _must_call():
			_draw_pocket_keys()
	elif not _theirs().is_empty() and _play.is_empty():
		_draw_other_spin(_live.shown["spin"])
	_draw_status()


## The other seat's aim as this screen shows it: theirs may arrive before the ball taken off has left here.
func _theirs() -> Dictionary:
	return {} if _taking else _live.shown


## Where the other seat is aiming: their cue, pulled as far as their power, and the line to the first contact.
func _draw_other_aim(angle: float, power: float) -> void:
	var radius := Table.ball_radius(_wide)
	var balls: Dictionary = _view["balls"].duplicate()
	balls[0] = _to_design.affine_inverse() * _balls[0].position
	var cue: Vector2 = _balls[0].position
	var ghost: Vector2 = _to_design * Aim.ghost(balls, angle)["point"]
	var soft := Color(Palette.TEXT, 0.6)
	if cue.distance_to(ghost) > radius * 2.0:
		var towards := cue.direction_to(ghost)
		_over.draw_dashed_line(cue + towards * radius, ghost - towards * radius, soft, 1.5, 5.0, true, true)
	_over.draw_arc(ghost, radius, 0.0, TAU, 32, soft, 1.5, true)
	_draw_cue(cue, angle, 8.0 + power * 90.0)


## Their effect on the cue ball, shown faded where this person's own control sits.
func _draw_other_spin(spin: Vector2) -> void:
	if spin.is_zero_approx():
		return
	var centre: Vector2 = _metrics["spin"] + Vector2(_shift * 0.5, 0)
	var radius: float = _metrics["spin_radius"] * (0.8 if _shift <= 0.0 else 0.7)
	_over.draw_circle(centre, radius, Color("fbf8f2", 0.5), true, -1.0, true)
	_over.draw_circle(centre + Vector2(spin.x, -spin.y) * (radius - 7.0), 4.5, SPIN_DOT, true, -1.0, true)
	var at := Vector2(centre.x, _metrics.get("note_y", centre.y + radius + 15.0))
	_paper(at, "Efeito", _panel_size(13), Wood.SOFT_INK)


## The blow of a shot from the server: the cue pulls back and strikes. Whoever shot already pulled.
func _draw_strike() -> void:
	var left := (float(_play["start"]) - Time.get_ticks_msec()) / STRIKE_MS # 1 at the start, 0 at the blow
	if left <= 0.0 or not _play["cue"] or not _play["tracks"].has(0):
		return
	var done := clampf(1.0 - left, 0.0, 1.0)
	var pull: float = 8.0 + float(_play["power"]) * 90.0
	var back := 1.0 if _play["mine"] else minf(1.0, done / 0.6)
	var thrust := clampf((done - 0.6) / 0.4, 0.0, 1.0)
	var at := _to_design * Tracks.sample(_play["tracks"][0]["keys"], 0.0)
	_draw_cue(at, _play["angle"], lerpf(lerpf(8.0, pull, back), 0.0, thrust * thrust))


## gap is the distance from the ball to the tip, in table units. The butt is held above the cloth: the shadow runs
## further from the cue the further along it is.
func _draw_cue(ball: Vector2, angle: float, gap: float) -> void:
	var unit: float = _cloth.scale.x
	var back := -(_to_design.basis_xform(Vector2.from_angle(angle))).normalized()
	var side := back.orthogonal()
	if side.dot(Vector2(-1, -1)) < 0.0:
		side = -side # towards the light
	var tip := ball + back * (Table.ball_radius(_wide) + gap * unit)
	# The cue widens from 5 table units at the tip to 13 at the butt, over 500 of length.
	var half := func(along: float) -> float: return (2.5 + 4.0 * along / 500.0) * unit
	var spot := func(along: float, across: float) -> Vector2:
		return tip + back * along * unit + side * across * half.call(along)
	var smooth := Wood.pixel(_over)
	var soft := Wood.Ramps.new() # the shadow's, drawn under the rod
	var sides := Wood.Ramps.new() # the rod's, over all its bands
	for layer: Array in [[1.9, 0.10], [1.0, 0.24]]:
		var near: float = half.call(0.0) * layer[0]
		var far: float = half.call(500.0) * layer[0]
		var from := tip + Vector2(3, 5) * unit
		var to := tip + back * 500.0 * unit + Vector2(20, 32) * unit
		_over.draw_colored_polygon(PackedVector2Array([from + side * near, to + side * far, to - side * far,
				from - side * near]), Color(0, 0, 0, layer[1]))
		for edge: float in [1.0, -1.0]:
			soft.add(PackedVector2Array([from + side * near * edge, to + side * far * edge]),
					from.lerp(to, 0.5), Color(0, 0, 0, layer[1]), smooth)
	soft.draw(_over)
	var part := func(from: float, to: float, colour: Color) -> void:
		# A round rod: dark under, the colour in the middle, a shine towards the light.
		for band: Array in [[-1.0, 1.0, colour.darkened(0.42)], [-0.45, 1.0, colour], [0.25, 0.62, colour.lightened(0.38)]]:
			_over.draw_colored_polygon(PackedVector2Array([spot.call(from, band[1]), spot.call(to, band[1]),
					spot.call(to, band[0]), spot.call(from, band[0])]), band[2])
			# Each band's two long sides, or the thin ones break into dashes.
			for edge: float in [band[0], band[1]]:
				sides.add(PackedVector2Array([spot.call(from, edge), spot.call(to, edge)]),
						spot.call((from + to) / 2.0, (band[0] + band[1]) / 2.0), band[2], smooth)
	part.call(0.0, 7.0, Color("5ec8e5"))
	part.call(7.0, 20.0, Color("f4effa"))
	part.call(20.0, 320.0, MAPLE)
	part.call(320.0, 332.0, Color("c9a35a"))
	part.call(332.0, 500.0, BUTT)
	sides.draw(_over)


func _draw_controls() -> void:
	var centre: Vector2 = _metrics["spin"]
	var spin_radius: float = _metrics["spin_radius"]
	_draw_spin_ball(_over, centre, spin_radius)
	var note_y: float = _metrics.get("note_y", centre.y + spin_radius + 17.0)
	_paper(Vector2(centre.x, note_y), "Efeito", _panel_size(15), Wood.INK)
	for key: String in ["left", "right"]:
		var rect: Rect2 = _metrics[key]
		Wood.block(_over, rect, "violet")
		var way := -1.0 if key == "left" else 1.0
		var middle := rect.get_center()
		_over.draw_polyline(PackedVector2Array([
			middle + Vector2(-5 * way, -10), middle + Vector2(5 * way, 0), middle + Vector2(-5 * way, 10)]),
				Wood.ON_BLOCK, 4.0, true)
	var bar: Rect2 = _metrics["bar"]
	var half := minf(bar.size.x, bar.size.y) / 2.0
	Wood.shadow(_over, bar, 0.0)
	_pill(bar, WELL)
	var axis := 0 if _wide else 1
	var knob := bar.position + Vector2(half, half)
	knob[axis] += _power * (bar.size[axis] - half * 2.0)
	var fill := bar.grow(-5.0)
	if _power > 0.0:
		fill.end[axis] = knob[axis] + half - 5.0
		_pill(fill, Wood.CHOICE)
	_over.draw_circle(knob, half - 5.0, Wood.PAPER, true, -1.0, true)
	var percent := roundi(_power * 100.0)
	if not _wide:
		Wood.slip(_over, Rect2(bar.get_center().x - 32, 454, 64, 42))
		_text(_over, Vector2(bar.get_center().x, 466), "Força", 15, Wood.INK)
		_text(_over, Vector2(bar.get_center().x, 485), "%d%%" % percent, 15, Wood.INK)
	if _sent == "shot": # sent: the controls rest until the server answers
		var controls: Rect2 = bar.merge(_metrics["left"]).merge(
				Rect2(centre, Vector2.ZERO).grow(spin_radius))
		_over.draw_rect(controls.grow(3.0), Color(Wood.PAPER, 0.5))


## The number that calls each pocket, for who plays by keyboard.
func _draw_pocket_keys() -> void:
	var middle: Vector2 = _cloth.transform * (Table.TABLE / 2.0)
	for i in Table.POCKET_SPOTS.size():
		var spot: Vector2 = _cloth.transform * Table.POCKET_SPOTS[i]
		var at: Vector2 = spot + spot.direction_to(middle) * (POCKET_RING + 16.0) * _cloth.scale.x
		Wood.slip(_over, Rect2(at - Vector2(10, 11), Vector2(20, 22)))
		_text(_over, at, str(i + 1), _panel_size(15), Wood.INK)


## Who won, once the last balls are at rest.
func _ended_line() -> String:
	return _winner(_panel_size(18), 220.0) if _finished and _play.is_empty() else ""


## What happened: how the match ended, the tie decider, the foul, or what dropped unseen.
func _news() -> String:
	if not _play.is_empty():
		return ""
	if _finished:
		var why: String = ENDED.get(_result.get("reason", ""), "")
		if why == "":
			why = Modes.ending(_view)
		# Regra brasileira is lost on points by a foul too: the foul is part of why.
		if _view["mode"] == Modes.BRASILEIRA and not _foul.is_empty():
			var foul := Modes.foul_line(_foul["code"],
					"" if _is_you(_foul["seat"]) else _player_name(_foul["seat"], 110.0, 14.0))
			return foul if why == "" else "%s. %s" % [foul, why]
		return why
	if _tie >= 0:
		var who := "você sai" if _is_you(_tie) else "%s sai" % _player_name(_tie, 110.0, 14.0)
		return "Empate: a bola 7 decide. Sorteio: %s" % who
	if not _foul.is_empty():
		var line := Modes.foul_line(_foul["code"],
				"" if _is_you(_foul["seat"]) else _player_name(_foul["seat"], 110.0, 14.0), _view.get("mode", ""))
		if _removed.is_empty():
			return line
		return "%s. %s" % [line, Modes.removed_line(_removed["n"],
				"" if _is_you(_removed["seat"]) else _player_name(_removed["seat"], 90.0, 14.0))]
	return Modes.potted(_potted) if _reduced and _play.is_empty() else ""


## What is asked now, or whose turn it is. short: the words for a line shared with the news.
func _asks(short := false) -> String:
	if _finished or not _play.is_empty() or _taking:
		return ""
	if not _my_turn():
		if _turn_seats.is_empty() or _turn_seats[0] == _your_seat:
			return ""
		return "Vez de %s" % _player_name(_turn_seats[0], 180.0, 18.0)
	if _sent != "":
		return "Enviando…"
	if _placing:
		return "Setas movem, Enter solta" if short else "Setas movem a branca, Enter solta, Esc cancela"
	if _must_call() and _pocket < 0:
		var ask := "Cante a caçapa" if short else ("Bola na mão: cante a caçapa" if _can_place() else "Cante a caçapa: toque nela")
		return ask + " (1 a 6)" if _keys and not short else ask
	if _power > 0.0:
		if short:
			return "Força %d%%" % roundi(_power * 100.0)
		return "Força %d%%: " % roundi(_power * 100.0) + ("solte ou tecle Enter" if _keys else "solte para tacar")
	if _can_place():
		return "Bola na mão" if short else "Bola na mão: arraste a branca (tecla B)" if _keys else "Bola na mão: arraste a branca"
	if _again:
		return "Jogue de novo" if short else "Você continua: jogue de novo"
	return "Sua vez" if short else "Sua vez: puxe a barra e solte"


## The two lines between the table and the strip.
func _draw_status() -> void:
	if _ending._moment != "": # the paper of the end says it, once
		return
	var news := _news()
	var colour := Wood.BRICK if not _foul.is_empty() and _tie < 0 and not _finished else Wood.INK
	var ended := _ended_line()
	var won := ended != "" and _winner_seat() >= 0 and _is_you(_winner_seat())
	var mine := _my_turn()
	if not _wide:
		var first := ended if ended != "" else news
		var second := news if ended != "" else _asks()
		var both := first != "" and second != ""
		if first != "":
			_line(Vector2(190, 495 if both else 514), first, 15.0 if ended != "" else 14.0,
					(Wood.CHOICE if won else Wood.INK) if ended != "" else colour)
		if second != "":
			_line(Vector2(190, 516 if both else 514), second, 14.0, Wood.INK)
	elif not mine: # the controls are gone: their row takes the words
		var first := ended if ended != "" else news
		var second := news if ended != "" else _asks()
		if first != "":
			_line(Vector2(400, 432), first, _panel_size(18), (Wood.CHOICE if won else Wood.INK) if ended != "" else colour)
		if second != "":
			_line(Vector2(400, 458 if first != "" else 440), second, _panel_size(16), Wood.INK)
	else:
		var y: float = _metrics.get("note_y", 490.0)
		var from: float = _metrics.get("force_x", _metrics["bar"].position.x)
		var shared := news != "" and not _metrics.has("foul_y")
		_paper(Vector2(from, y), _asks(shared), _panel_size(15), Wood.INK, -1)
		if news != "" and _metrics.has("foul_y"):
			_paper(Vector2(400, _metrics["foul_y"]), news, _panel_size(14), colour)
		elif news != "":
			_paper(Vector2(796, y), news, _panel_size(14), colour, 1)


## Words on their slip of paper; align as _text's.
func _paper(at: Vector2, words: String, size: float, colour: Color, align := 0) -> void:
	if words.is_empty():
		return
	var wide := _text_width(words, size) + 16.0
	var high := maxf(size * 1.45, _pixels(size) * 1.45 / scale.x)
	var left := at.x - (wide / 2.0 if align == 0 else (8.0 if align < 0 else wide - 8.0))
	Wood.slip(_over, Rect2(left, at.y - high / 2.0, wide, high))
	_text(_over, at, words, size, colour, align)


## A centred line that never leaves the table: smaller when the words are long.
func _line(at: Vector2, words: String, size: float, colour: Color) -> void:
	var room: float = _metrics["size"].x - 8.0
	while size > 12.0 and _text_width(words, size) > room:
		size -= 1.0
	_paper(at, words, size, colour)


func _draw_spin_ball(canvas: CanvasItem, centre: Vector2, radius: float) -> void:
	canvas.draw_circle(centre + Vector2(2, 3), radius, Color(0, 0, 0, 0.3), true, -1.0, true)
	canvas.draw_circle(centre, radius, MAPLE, true, -1.0, true)
	canvas.draw_circle(centre, radius - 3.0, Color("fbf8f2"), true, -1.0, true)
	for arm: Vector2 in [Vector2(radius - 8.0, 0), Vector2(0, radius - 8.0)]:
		canvas.draw_line(centre - arm, centre + arm, Color(Wood.SOFT_INK, 0.5), 1.5, true)
	var dot := centre + Vector2(_spin.x, -_spin.y) * (radius - 9.0)
	canvas.draw_circle(dot, maxf(5.0, radius * 0.13), SPIN_DOT, true, -1.0, true)


## The cue ball enlarged, over the middle of the table.
func _spin_centre() -> Vector2:
	return _cloth.transform * (Table.TABLE / 2.0)


func _draw_popup() -> void:
	if not _spin_open:
		return
	_popup.draw_rect(_cloth.transform * Rect2(Vector2.ZERO, Table.TABLE), Color(0, 0, 0, 0.5))
	_draw_spin_ball(_popup, _spin_centre(), SPIN_BIG)


func _pill(rect: Rect2, fill: Color, border := Color.TRANSPARENT) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2 if border.a > 0.0 else 0)
	box.set_corner_radius_all(int(minf(rect.size.x, rect.size.y) / 2.0))
	box.corner_detail = 12
	_over.draw_style_box(box, rect)
