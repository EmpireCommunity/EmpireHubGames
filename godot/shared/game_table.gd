extends Node2D
## What every table scene shares: the signals the loader connects, the table message, the two compositions,
## input in design units, the pending intent and the "animated" report. It knows no game.

signal intent(seq: int, intent: Dictionary)
signal preview(seq: int, preview: Dictionary)
signal animated(seq: int)
signal failed(message: String)

const Palette := preload("res://shared/palette.gd")
const Sounds := preload("res://shared/sounds.gd")
const Effects := preload("res://shared/effects.gd")
const Keyboard := preload("res://shared/keyboard.gd")
const Names := preload("res://shared/names.gd")

const CLOCK := Vector2(92, 34)
const LOW_MS := 20_000 # a clock below this warns
# What ended a match the board itself does not show ending, by the reason of the hub's result.
const ENDED := {"timeout": "Tempo esgotado", "forfeit": "Desistência"}
const LEAST_PIXELS := 13 # of any text, as the page counts them
const NOTICE := 2.0 # seconds a sentence stays on the table
const MOST_STEPS := 8 # steps that may wait behind the one on screen: twice what the hub hands over at once (T-245)
const END_SIZE := 34.0 # the words of the end effect (effects.gd)
const END_LEAST := 24.0 # the banner shrinks this far to keep a name whole

var _seq := 0
var _your_seat: Variant = null
var _match_seat: Variant = null # this person's seat in the match on screen
var _seats := {} # seat -> {name, connected}
var _names := {} # seat -> who played there in the match on screen, kept when they leave; as drawn (names.gd)
var _sent_names := {} # seat -> the same as the hub sent it, to know when a chair changes hands
var _result := {} # how the match on screen ended, as the hub said it; {} while it goes
var _result_seq := -1
var _turn_seats: Array = []
var _reduced := false
var _density := 1.0 # canvas pixels to one of the page's, 3 on most phones
var _wide := true
var _legal: Array = [] # what the server offers this seat, in the shape of each game
var _pending := false # an intent waits for the server
var _settle_round := 0
var _bold := FontVariation.new()
var _feedback: Array[Tween] = [] # shakes, returns and the like, outside the main motion of a move
var _sounds := Sounds.new()
var _effects := Effects.new(self)
var _keyboard := Keyboard.new(self)
var _rest_at := 0 # ticks at which the last update is at rest on screen
var _replayed := false # the match on screen ended before this table saw it
var _match_ended := false # the last update ended the match
var _announced := false # this person was told that the turn is theirs
var _notice := "" # a sentence on the table, see _notify
var _notice_round := 0
var _pulse := 1.0 # the size of the clock's digits, which beat in the last seconds
var _turn_left := 0 # ms on the running clock when the hub last said
var _turn_at := -1 # ticks of that moment, -1 when nothing runs
var _queued: Array[Dictionary] = [] # {message, at}: what waits for the move still on screen, in order (take)
var _cap_round := 0
var _taken_seq := 0 # the seq of the latest update handed to take()


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_on_viewport_resized)


func _on_viewport_resized() -> void:
	_effects._on_resized()
	_resize()


func _ready() -> void:
	_bold.base_font = ThemeDB.fallback_font
	# Digits of one width, so that a clock does not shift as it counts.
	_bold.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	add_child(_sounds)
	add_child(_effects)
	add_child(_keyboard)
	_resize()


# --- what each game provides --------------------------------------------------

## The safe area of the composition (ux.md).
func _design_size() -> Vector2:
	return Vector2.ZERO


## Places everything again.
func _refresh(_animate: bool) -> void:
	pass


## The part of the plane the canvas shows, in design units.
func _set_visible_area(_area: Rect2) -> void:
	pass


## Seats, names or turn changed, but not where this person sits.
func _on_table_changed() -> void:
	pass


## Drops a press or a selection in progress.
func _cancel_input() -> void:
	pass


func _accepts_input() -> bool:
	return false


func _press_at(_at: Vector2) -> void:
	pass


func _drag_to(_at: Vector2) -> void:
	pass


func _release_at(_at: Vector2, _canceled: bool) -> void:
	pass


func _on_rejected() -> void:
	pass


func _on_settled() -> void:
	pass


## Seconds of the last move still on screen: 0 at rest, -1 when something is shown and its length is not known. A table
## whose moves do not go through _settle_after says it here.
func _still_shows() -> float:
	return maxf(0.0, (_rest_at - Time.get_ticks_msec()) / 1000.0)


## What may be chosen by keyboard now, as [{id, rect}] in table units: only what the server offers.
func _key_targets() -> Array:
	return []


## Enter on the target `id`.
func _key_choose(_id: Variant) -> void:
	pass


## Esc: what was chosen is let go.
func _key_give_up() -> void:
	pass


## What the keys do now, when not the usual; "" for the usual.
func _key_words() -> String:
	return ""


## Why the keys are offered less than the board shows, said once a step; "" when there is nothing to say.
func _key_reason() -> String:
	return ""


## What draws the sentences of this table (_draw_notice).
func _notice_canvas() -> CanvasItem:
	return null


# --- messages -----------------------------------------------------------------

## How the loader hands over "table", "update" and "result": no message cuts the move still on screen. What comes
## meanwhile waits for it, in order, and is let through when the move rests, or a second after the time the table said it
## still needed. A snapshot of another step (a reconnection, a rematch) lets everything through at once.
func take(message: Dictionary) -> void:
	var update: bool = message["type"] == "update"
	var jump: bool = update and not message["animate"] and message["seq"] != _taken_seq
	if update:
		_taken_seq = message["seq"]
	if _queued.is_empty() and not _must_wait(message):
		_deliver(message, 0)
		return
	_queued.append({"message": message, "at": Time.get_ticks_msec()})
	_keyboard.sync()
	# A table left far behind (two quick players) catches up at once.
	if jump or _queued.filter(_is_step).size() > MOST_STEPS:
		while not _queued.is_empty():
			_deliver_next()
	elif _queued.size() == 1:
		_arm_cap()


func _must_wait(message: Dictionary) -> bool:
	if _still_shows() == 0.0:
		return false
	match message["type"]:
		"table": # the turn and the clock it brings belong to the step that comes after it; a change of chair does not wait
			return typeof(message["yourSeat"]) == typeof(_your_seat) and message["yourSeat"] == _your_seat
		"update": # the same step again, with a late secret, would start it over
			return message["animate"] or message["seq"] == _seq
	return false # a result alone waits by itself for the move to rest


func _deliver(message: Dictionary, waited: int) -> void:
	match message["type"]:
		"table":
			if waited > 0: # the clock kept running while it waited
				message = message.merged({"turnMsLeft": maxi(0, message.get("turnMsLeft", 0) - waited)}, true)
			apply_table(message)
		"update":
			if message["seq"] == _seq: # the step on screen again, with a late secret: not played twice
				message = message.merged({"animate": false}, true)
			before_update(message)
			apply_update(message)
		"result":
			apply_result(message)


func _deliver_next() -> Dictionary:
	var next: Dictionary = _queued.pop_front()
	_deliver(next["message"], Time.get_ticks_msec() - next["at"])
	return next["message"]


## What waited, up to the next step that moves; `overdue` sends one step through although the table still shows the
## last, which by its own count it should not.
func _release(overdue := false) -> void:
	while not _queued.is_empty() and (overdue or _still_shows() == 0.0 or _queued[0]["message"]["type"] == "result"):
		if _deliver_next()["type"] == "update":
			overdue = false
	_cap_round += 1
	if not _queued.is_empty():
		_arm_cap()


func _arm_cap() -> void:
	var left := _still_shows()
	_cap_round += 1
	get_tree().create_timer(left + 1.0 if left >= 0.0 else 4.0).timeout.connect(_capped.bind(_cap_round))


func _capped(round_id: int) -> void:
	if round_id == _cap_round:
		_release(true)


## A step is waiting behind the one on screen: nothing is offered, and a tap is answered as too early.
func _holding() -> bool:
	return _queued.any(_is_step)


static func _is_step(held: Dictionary) -> bool:
	return held["message"]["type"] == "update"


## The loader calls this ahead of each update: the effects of the last one stop, and a snapshot of a match already
## over is remembered, as its result shows none (DESIGN.md, "How a match ends").
func before_update(message: Dictionary) -> void:
	_effects.stop()
	_notice = ""
	_match_ended = false
	_replayed = not message["animate"] and _turn_seats.is_empty()


func apply_settings(message: Dictionary) -> void:
	_reduced = message["reducedMotion"]
	_sounds.volume = message["sfxVolume"]


func apply_table(message: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	var running := _time_left_of_turn(now)
	var acting := _turn_seats
	var held := _seats
	_turn_left = message.get("turnMsLeft", 0)
	_turn_at = now
	# A table message right after an update must not cut its animation short.
	var moved_seat: bool = typeof(message["yourSeat"]) != typeof(_your_seat) or message["yourSeat"] != _your_seat
	_your_seat = message["yourSeat"]
	_turn_seats = message["turnSeats"]
	_seats = {}
	# Nobody to act on a board already shown: the match is over, or between its games. The server gives freed chairs
	# to the queue in that very step, so the names and "Você" stay with those who played.
	var played := _seq > 0 and _turn_seats.is_empty()
	if not played:
		_match_seat = _your_seat
	var shown := Names.of_seats(message["seats"])
	for entry: Dictionary in message["seats"]:
		var seat: int = entry["seat"]
		_seats[seat] = entry
		if not played:
			_sent_names[seat] = entry["name"]
			_names[seat] = shown[seat]
		elif held.has(seat) and entry["name"] != _sent_names.get(seat):
			# The chair went to the next in line: the clock under the name that played keeps that player's time.
			_seats[seat] = held[seat].duplicate()
			if acting.has(seat):
				_seats[seat]["bankMs"] = running
	if moved_seat:
		_refresh(false)
	elif is_node_ready():
		_on_table_changed()
	_keyboard.sync()


func apply_rejected(message: Dictionary) -> void:
	if not _pending or message["seq"] != _seq:
		return
	_pending = false
	_on_rejected()
	_keyboard.sync()


## Each game shows its step here; the loader calls take().
func apply_update(_message: Dictionary) -> void:
	pass


## Only games that show a move being prepared use it.
func apply_preview(_message: Dictionary) -> void:
	pass


func apply_result(message: Dictionary) -> void:
	_result = message["result"]
	_result_seq = _seq
	# The hub shows the result; the table only stops offering moves, and the running clock stops where it was.
	_turn_left = _time_left_of_turn(Time.get_ticks_msec())
	_turn_at = -1
	_cancel_input()
	if not _legal.is_empty():
		_legal.clear()
		_refresh(false)
	_keyboard.forget()
	_keyboard.sync()
	_play_end()


## The end of a match: one effect and its sound, once the last move is at rest. It goes by this person's own outcome
## (a pair has two winners); who only watches gets the winner's, or the tie when nobody won.
func _play_end() -> void:
	if _replayed:
		return
	var winner := _winner_seat()
	var outcome := "" # "" while only watching
	for entry: Dictionary in _result.get("seats", []):
		if _match_seat != null and int(entry["seat"]) == _match_seat:
			outcome = entry["outcome"]
	var moment := "win" if winner >= 0 else "tie"
	if outcome != "":
		moment = {"win": "win", "loss": "loss"}.get(outcome, "tie")
	var delay := maxf(0.0, (_rest_at - Time.get_ticks_msec()) / 1000.0)
	if _match_ended:
		delay += _end_pause() # the landing is heard before the end is, with motion or without
	var options := {"text": _end_words(outcome), "delay": delay}
	if moment == "win" and _end_piece() != null:
		options["piece"] = _end_piece()
	_effects.play(moment, _winner_spot(winner), options)


## What the end effect says to who had `outcome` ("" for a watcher); the games of pairs say it their way.
func _end_words(outcome: String) -> String:
	if outcome == "win":
		return "Você venceu!"
	var winner := _winner_seat()
	if winner >= 0:
		return "%s venceu" % _end_name(winner, " venceu")
	if outcome != "loss":
		return "Empate"
	var drew: Array = _result["seats"].filter(func(entry: Dictionary) -> bool: return entry["outcome"] == "draw")
	var names := drew.map(func(entry: Dictionary) -> String:
		return _end_name(int(entry["seat"]), " e  empataram", drew.size()))
	return "%s empataram" % " e ".join(names) if not names.is_empty() else "Você perdeu"


## A name cut so that the words after it stay whole on the banner; `among` names share the room.
func _end_name(seat: int, rest: String, among := 1) -> String:
	var room := (get_viewport_rect().size.x - 48.0) / scale.x - _text_width(rest, END_LEAST) - END_LEAST
	var shown := _seat_label(seat, END_LEAST, room / among)
	return shown if shown != "" else "Cadeira %d" % (seat + 1)


## The breath between the last move at rest and the end effect.
func _end_pause() -> float:
	return 0.0


## The piece that decided the match, when the game has one: it hops with the win.
func _end_piece() -> Node2D:
	return null


## Where the end effect opens; each game may say where its winner sits.
func _winner_spot(_seat: int) -> Vector2:
	return _design_size() / 2.0


# --- names and the end ----------------------------------------------------------

## A later update is another board, so another match: the end of the last one goes.
func _forget_result(seq: int) -> void:
	if seq != _result_seq:
		_result = {}


## The seat that won the match shown, -1 when none did or it goes on.
func _winner_seat() -> int:
	for entry: Dictionary in _result.get("seats", []):
		if entry["outcome"] == "win":
			return int(entry["seat"])
	return -1


## Whether this person played `seat` in the match on screen.
func _is_you(seat: int) -> bool:
	return _match_seat != null and seat == _match_seat


## "Você" or the name of who played there, cut to `width` as drawn at `size`; "" before the table is known.
func _seat_label(seat: int, size: float, width: float) -> String:
	if _is_you(seat):
		return "Você"
	var shown: String = _names.get(seat, "")
	while shown.length() > 2 and _text_width(shown, size) > width:
		shown = shown.trim_suffix("…").left(-1) + "…"
	return shown


## Who won, in a few words; "" while the match goes. A name is typed by a person: it is only ever drawn as plain text.
func _winner(size: float, width: float) -> String:
	if _result.is_empty():
		return ""
	var seat := _winner_seat()
	if seat < 0:
		return "Empate"
	var who := _seat_label(seat, size, width)
	return "%s venceu" % (who if who != "" else "Cadeira %d" % (seat + 1))


## The winner for a narrow column, the name and the verb apart, so that the name keeps its room.
func _winner_lines(size: float, width: float) -> Array:
	var seat := _winner_seat()
	if seat < 0:
		return ["Empate", ""]
	var who := _seat_label(seat, size, width)
	return [who if who != "" else "Cadeira %d" % (seat + 1), "venceu"]


# --- clocks -------------------------------------------------------------------

func _time_left_of_turn(now: int) -> int:
	return _turn_left if _turn_at < 0 else maxi(0, _turn_left - (now - _turn_at))


## A seat's clock: the one running for whoever plays, the bank the hub sent for the other; -1 when nobody holds the seat,
## as when its player resigned and the hub took them off the table.
func _time_left(seat: int, now: int) -> int:
	if not _seats.has(seat):
		return -1
	if _turn_seats.has(seat):
		return _time_left_of_turn(now)
	return _seats[seat].get("bankMs", 0)


## One seat's clock in a panel of CLOCK size around `centre`; what says whose it is goes in its left part.
func _draw_clock(canvas: CanvasItem, centre: Vector2, seat: int) -> void:
	var rect := Rect2(centre - CLOCK / 2.0, CLOCK)
	var ms := _time_left(seat, Time.get_ticks_msec())
	var seconds := ceili(ms / 1000.0)
	var held := ms >= 0
	var low := held and ms < LOW_MS
	_panel(canvas, rect, Color("0d0a14", 0.85), Palette.TURN if held and _turn_seats.has(seat) else Color.TRANSPARENT, 2)
	var shown := ("! " if low else "") + "%d:%02d" % [seconds / 60, seconds % 60] if held else "–"
	var beat := _pulse if _your_seat != null and seat == _your_seat else 1.0
	_text(canvas, Vector2(rect.position.x + 28.0, centre.y), shown, 19.0 * beat, Palette.WARNING if low else Palette.TEXT, -1)


# --- helpers ------------------------------------------------------------------

func _can_act() -> bool:
	return not _pending and not _legal.is_empty() and not _holding()


func _emit_intent(move: Dictionary) -> void:
	_pending = true
	intent.emit(_seq, move.duplicate(true))
	_keyboard.sync()


## Reports "animated" once the update has been on screen for this long.
func _settle_after(hold: float, seq: int) -> void:
	_rest_at = Time.get_ticks_msec() + int(maxf(hold, 0.0) * 1000.0)
	# The update that ends a match is reported only once its effect has had its time too; the table itself is at rest
	# before that, and says how it ended while the effect runs.
	_keyboard.sync() # the offer may have changed with this update
	_match_ended = _turn_seats.is_empty() and not _replayed
	var effect: float = Effects.LIFE["win"] + _end_pause() if _match_ended else 0.0
	if hold > 0.0:
		get_tree().create_timer(hold).timeout.connect(_settle.bind(_settle_round, seq, effect))
	else:
		_settle.call_deferred(_settle_round, seq, effect)


## The last update is at rest on screen; `effect` is how long the end still takes before it is reported.
func _settle(round_id: int, seq: int, effect := 0.0) -> void:
	if round_id != _settle_round:
		return
	_rest_at = mini(_rest_at, Time.get_ticks_msec()) # the timer may run a few ms ahead of the ticks
	_on_settled()
	_keyboard.sync()
	_announce_turn()
	if effect > 0.0:
		get_tree().create_timer(effect).timeout.connect(_report.bind(round_id, seq))
	else:
		animated.emit(seq)
	if not _queued.is_empty():
		_release.call_deferred() # after "animated" of this step has gone


func _report(round_id: int, seq: int) -> void:
	if round_id == _settle_round:
		animated.emit(seq)


## The yellow line on this person's side, once per turn and after the last move is at rest.
func _announce_turn() -> void:
	var mine: bool = _your_seat != null and _turn_seats.has(_your_seat)
	if mine and not _announced and _turn_spot().is_finite():
		_effects.play("turn", _turn_spot())
	_announced = mine


## Where that line opens; a table that does not use it leaves it out.
func _turn_spot() -> Vector2:
	return Vector2.INF


## The last five seconds of this person's own turn are heard and beat, once a second.
func _tick_clock(second: int, canvas: CanvasItem) -> void:
	if second < 1 or second > 5 or _your_seat == null or not _turn_seats.has(_your_seat):
		return
	_sounds.play("tick")
	if not _reduced:
		create_tween().tween_method(func(size: float) -> void:
			_pulse = size
			canvas.queue_redraw(), 1.12, 1.0, 0.3)


## A refused piece or tile goes back to where it was and shakes once.
func _shake(node: Node2D, rest: Vector2, wait: float) -> void:
	# One already shaking is left to it: a second shake would start from the displaced spot and leave it there.
	var shaking: Tween = node.get_meta("shake") if node.has_meta("shake") else null
	if shaking and shaking.is_running():
		return
	var tween := _feedback_tween(node)
	node.set_meta("shake", tween)
	tween.tween_interval(wait)
	for offset: float in [-6.0, 6.0, -3.0, 0.0]:
		tween.tween_property(node, "position", rest + Vector2(offset, 0), 0.04)


## A tween of one node that stops when the table is placed again: it holds positions of the old layout.
func _feedback_tween(node: Node2D) -> Tween:
	_feedback = _feedback.filter(func(tween: Tween) -> bool: return tween.is_valid())
	var tween := node.create_tween()
	_feedback.append(tween)
	return tween


func _stop_feedback() -> void:
	for tween in _feedback:
		tween.kill()
	_feedback.clear()


func _resize() -> void:
	var canvas := get_viewport_rect().size
	if canvas.x <= 0.0 or canvas.y <= 0.0:
		return
	_density = DisplayServer.screen_get_scale()
	# Tall composition when the canvas is narrower than high (ux.md).
	_wide = canvas.x >= canvas.y
	var design := _design_size()
	var unit := minf(canvas.x / design.x, canvas.y / design.y)
	scale = Vector2.ONE * unit
	position = (canvas - design * unit) / 2.0
	_set_visible_area(Rect2(-position / unit, canvas / unit))
	_cancel_input()
	_stop_feedback()
	_refresh(false)
	_keyboard.sync()


## Touch arrives as emulated mouse events.
func _unhandled_input(event: InputEvent) -> void:
	if not _accepts_input():
		return
	if event is InputEventKey:
		if _keyboard.press(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_keyboard.dismiss()
		var at: Vector2 = (event.position - position) / scale.x
		if event.pressed:
			_press_at(at)
		else:
			_release_at(at, event.canceled)
	elif event is InputEventMouseMotion:
		_drag_to((event.position - position) / scale.x)


## Text is rasterized at its on-screen size, so that it stays sharp at any scale.
## align: -1 starts at the point, 0 is centred on it, 1 ends at it.
func _text(canvas: CanvasItem, at: Vector2, text: String, size: float, color: Color, align := 0) -> void:
	var pixels := _pixels(size)
	var width := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	canvas.draw_set_transform(at, 0.0, Vector2.ONE / scale.x)
	var start := Vector2(-width / 2.0 * (1 + align), (_bold.get_ascent(pixels) - _bold.get_descent(pixels)) / 2.0)
	canvas.draw_string(_bold, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)
	canvas.draw_set_transform(Vector2.ZERO)


## A text's size on screen: never under 13 px, however small the table is drawn.
func _pixels(size: float) -> int:
	return maxi(ceili(LEAST_PIXELS * _density), roundi(size * scale.x))


## The width of a text in design units.
func _text_width(text: String, size: float) -> float:
	var pixels := _pixels(size)
	return _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x / scale.x


## A player's name at their end of the board, on the yellow plate while it is their turn (DESIGN.md, "seat-plate-turn").
func _name_plate(canvas: CanvasItem, at: Vector2, text: String, on_turn: bool, size: float,
		off := Palette.TEXT) -> void:
	if on_turn and not text.is_empty():
		var half := Vector2(_text_width(text, size) / 2.0 + 8.0, size * 0.72)
		_panel(canvas, Rect2(at - half, half * 2.0), Palette.TURN)
	_text(canvas, at, text, size, Palette.INK if on_turn else off)


## A sentence on the table for a moment; it moves nothing, so reduced motion keeps it. `canvas` is what draws it.
func _notify(canvas: CanvasItem, text: String, seconds := NOTICE) -> void:
	if canvas == null:
		return
	_notice = text
	_notice_round += 1
	canvas.queue_redraw()
	get_tree().create_timer(seconds).timeout.connect(_unnotify.bind(canvas, _notice_round))


func _unnotify(canvas: CanvasItem, round_id: int) -> void:
	if round_id == _notice_round:
		_notice = ""
		canvas.queue_redraw()


func _draw_notice(canvas: CanvasItem, at: Vector2) -> void:
	if _notice.is_empty():
		return
	var size := 19.0
	while size > 13.0 and _text_width(_notice, size) > _design_size().x - 48.0:
		size -= 1.0 # a long sentence keeps clear of the table's edges
	var half := Vector2(_text_width(_notice, size) / 2.0 + 14.0, 19.0)
	_panel(canvas, Rect2(at - half, half * 2.0), Color(Palette.INK, 0.92))
	_text(canvas, at, _notice, size, Palette.TEXT)


func _panel(canvas: CanvasItem, rect: Rect2, fill: Color, border := Color.TRANSPARENT, border_width := 0) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(6)
	canvas.draw_style_box(box, rect)


func _dashed(canvas: CanvasItem, rect: Rect2, fill_alpha := 0.18) -> void:
	canvas.draw_rect(rect, Color(Palette.TURN, fill_alpha))
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		canvas.draw_dashed_line(corners[i], corners[(i + 1) % 4], Palette.TURN, 3.0, 9.0, true, true)
