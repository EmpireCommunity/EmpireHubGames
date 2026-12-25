extends "res://shared/game_table.gd"
## What the boards of chess and checkers share on the wood: the other player's slips and your sheet, the pieces taken
## lying beside the board, and the end. A game fills _metrics (cell, origin, row, top, bottom, their steps, icon,
## name, clock, sheet) and keeps only its own rules.

const Wood := preload("res://shared/wood/wood.gd")
const Ending := preload("res://shared/wood/ending.gd")
const Squares := preload("res://shared/board_geometry.gd")

const TALL_HIGH := [540.0, 760.0] # the least and the most height upright
# Direction A (DESIGN.md): violet for what you may choose, orange for the last move, brick for what warns.
const LAST := Color("c5480f")
const RING := 0.43 # radius of a ring, in squares
const RING_WIDTH := 0.065
const DOT := 0.16

var _metrics: Dictionary = {}
var _view := {}
var _flipped := false
var _nodes := {} # square -> the piece standing on it
var _ending := Ending.new()
var _thrown := false # the paper of the end was thrown


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	super()
	_bold.base_font = Wood.FACE
	_bold.variation_embolden = 0.0
	add_child(_ending)


func before_update(message: Dictionary) -> void:
	super(message)
	_ending.stop()
	_thrown = false


## A new size or a turned phone changes the room and where the paper lies: it is thrown again, at rest and silent.
func _resize() -> void:
	_ending.stop()
	super()
	if _thrown:
		_throw_end(_settle_round, false, false)


## No yellow line: your sheet says whose turn it is.
func _turn_spot() -> Vector2:
	return Vector2.INF


## Sets _metrics to the composition that fits and returns its size. Upright, the height follows the canvas: the board
## in the middle, the pieces taken hugging it, the sheet at the foot.
func _board_design(wide: Dictionary, tall: Dictionary) -> Vector2:
	if _wide:
		_metrics = wide
		return _metrics["size"]
	var canvas := get_viewport_rect().size
	var high := clampf(380.0 * canvas.y / maxf(canvas.x, 1.0), TALL_HIGH[0], TALL_HIGH[1])
	_metrics = tall.duplicate()
	_metrics["size"] = Vector2(380, high)
	var board: float = _metrics["cell"] * 8.0
	var top := maxf(80.0, roundf((high - board) / 2.0) - 4.0)
	_metrics["origin"] = Vector2(4, top)
	var off: Vector2 = tall.get("off", Vector2(-16, 20)) # the pieces taken, from the board's edges
	_metrics["top"] = Vector2(22, top + off.x)
	_metrics["bottom"] = Vector2(22, top + board + off.y)
	var sheet := 64.0 if high >= 600.0 else 48.0
	_metrics["sheet"] = Rect2(6, high - sheet - 6.0, 368, sheet)
	return _metrics["size"]


## A ring round a square's middle, under its piece.
func _ring(canvas: CanvasItem, center: Vector2, colour: Color, heavy := 1.0) -> void:
	var cell: float = _metrics["cell"]
	canvas.draw_circle(center, cell * RING, colour, false, cell * RING_WIDTH * heavy, true)


## Where a move sent and not yet answered goes.
func _dashed_ring(canvas: CanvasItem, center: Vector2) -> void:
	var cell: float = _metrics["cell"]
	for i in 8:
		canvas.draw_arc(center, cell * RING, TAU * i / 8.0, TAU * (i + 0.55) / 8.0, 8, Wood.CHOICE, cell * RING_WIDTH, true)


## A cross where a move nobody saw took a piece.
func _cross_out(canvas: CanvasItem, center: Vector2) -> void:
	var reach: Vector2 = Vector2.ONE * float(_metrics["cell"]) * 0.3
	for flip: Vector2 in [Vector2.ONE, Vector2(-1, 1)]:
		canvas.draw_line(center - reach * flip, center + reach * flip, Wood.BRICK, float(_metrics["cell"]) * 0.08, true)


## The colour at the bottom of the screen.
func _bottom_side() -> String:
	return "b" if _flipped else "w"


## Where the index-th piece a colour lost rests: with the player who took it, side by side in rows.
func _pile_spot(side: String, index: int) -> Vector2:
	var at_top := side == _bottom_side()
	var first: Vector2 = _metrics["top"] if at_top else _metrics["bottom"]
	var step: Vector2 = _metrics["top_step"] if at_top else _metrics["bottom_step"]
	var row: int = _metrics["row"]
	return first + step * Vector2(index % row, index / row)


## The indexes of a pile, the farther row first, so that each piece keeps its head in sight.
func _far_first(side: String, count: int) -> Array:
	var order := range(count)
	var sorted: Array = Array(order)
	sorted.sort_custom(func(a: int, b: int) -> bool: return _pile_spot(side, a).y < _pile_spot(side, b).y)
	return sorted


## A tap while a step still waits behind the move on screen: heard, and the piece under it shakes, never silence.
func _too_early(at: Vector2) -> void:
	if _match_seat == null: # who only watches taps at nothing
		return
	_sounds.play("refused")
	var square := Squares.square_at(at, _flipped, _metrics["origin"], _metrics["cell"])
	if _reduced or not _nodes.has(square):
		return
	var node: Node2D = _nodes[square]
	var rest := Squares.center(square, _flipped, _metrics["origin"], _metrics["cell"])
	if node.position.is_equal_approx(rest): # one still on its way is left to arrive
		_shake(node, rest, 0.0)


# --- the end ------------------------------------------------------------------

## The end on the wooden table (shared/wood/ending.gd), once the last move is at rest; no shared effect.
func _play_end() -> void:
	if _replayed:
		_throw_end(_settle_round, false)
		return
	var delay := (_rest_at - Time.get_ticks_msec()) / 1000.0
	if delay <= 0.0:
		_throw_end(_settle_round, not _reduced)
	else:
		get_tree().create_timer(delay).timeout.connect(_throw_end.bind(_settle_round, not _reduced))


func _throw_end(round_id: int, motion: bool, heard := true) -> void:
	if round_id != _settle_round or _result.is_empty():
		return
	var outcome := "" # "" while only watching
	for entry: Dictionary in _result.get("seats", []):
		if _match_seat != null and int(entry["seat"]) == _match_seat:
			outcome = entry["outcome"]
	var moment := "win" if _winner_seat() >= 0 else "tie"
	if outcome != "":
		moment = {"win": "win", "loss": "loss"}.get(outcome, "tie")
	var piece := _end_piece()
	if piece != null:
		piece.z_index = _end_depth()
	# No "others": a neighbour pushed off its square would change the position that decided the match.
	var options := {"piece": piece, "small": _end_reason(), "motion": motion, "room": _design_size().x - 40.0,
			"reach": Vector2(0.45, 0.7) * float(_metrics["cell"])}
	if heard and not _replayed:
		options["sound"] = _sounds.play
	_thrown = true
	_ending.play(moment, _end_words(outcome), _end_at(), options)


## On the half of the board away from where it was decided, so that the position is still read.
func _end_at() -> Vector2:
	var cell: float = _metrics["cell"]
	var centre: Vector2 = _metrics["origin"] + Vector2.ONE * cell * 4.0
	var decided := _decided_at()
	if not decided.is_finite():
		return centre
	return centre + Vector2(0, cell * (1.8 if decided.y < centre.y else -1.8))


## The depth at which the deciding piece is slapped down: over its neighbours.
func _end_depth() -> int:
	return 9


## Where the deciding move landed; INF when the board does not show one.
func _decided_at() -> Vector2:
	return Vector2.INF


## How it ended, under the words of who won.
func _end_reason() -> String:
	return ENDED.get(_result.get("reason", ""), "")


# --- paper --------------------------------------------------------------------

func _fit(text: String, size: float, width: float) -> float:
	while size > 13.0 and _text_width(text, size) > width:
		size -= 1.0
	return size


## A clock as written, and whether it warns.
func _clock_said(seat: int) -> Array:
	var ms := _time_left(seat, Time.get_ticks_msec())
	if ms < 0:
		return ["–", false]
	var seconds := ceili(ms / 1000.0)
	var low := ms < LOW_MS
	return [("! " if low else "") + "%d:%02d" % [seconds / 60, seconds % 60], low]


## The other player's slips and your sheet. `note` says what counts for a seat beside its name ([text, warns], or []
## for nothing), `icon` draws the far colour on the name slip, `small` is the sheet's second line. Who only watches reads
## the near player's name on the sheet, framed while it moves. Once the match ended the paper of the end says it all.
func _draw_seats(canvas: CanvasItem, note: Callable, icon: Callable, small: String) -> void:
	var bottom := _bottom_side()
	var near: int = _view["white" if bottom == "w" else "black"]
	var far: int = _view["black" if bottom == "w" else "white"]
	_draw_far(canvas, far, note.call(far), icon)
	if not _result.is_empty() or _view.get("end", "") != "":
		return
	var beat := _pulse if _your_seat != null and near == _your_seat else 1.0
	_draw_sheet(canvas, _sheet_lines(near, far, small), note.call(near), _turn_seats.has(near) and near != _match_seat,
			beat)


## What the sheet says while the match goes: the line in large, the one in small ("" for none).
func _sheet_lines(near: int, far: int, small: String) -> Array:
	if _match_seat == null or not [_view["white"], _view["black"]].has(_match_seat):
		return [_seat_label(near, 22.0, 150.0), small]
	if _turn_seats.is_empty():
		return ["", small]
	if _turn_seats.has(_match_seat):
		return ["Sua vez", small]
	return ["Vez de " + _seat_label(far if near == _match_seat else near, 22.0, 100.0), small]


## The other player's name on a slip, a picture of their colour beside it (`icon`, drawn on the slip), and on a second
## slip what counts for them (`far_note`: [text, warns], or [] for none).
func _draw_far(canvas: CanvasItem, seat: int, far_note: Array, icon: Callable) -> void:
	var box: Rect2 = _metrics["name"]
	var said := _seat_label(seat, 19.0, box.size.x - 44.0)
	var slip := Rect2(box.position, Vector2(clampf(_text_width(said, 19.0) + 48.0, 80.0, box.size.x), box.size.y))
	Wood.slip(canvas, slip, -0.015)
	if _turn_seats.has(seat):
		canvas.draw_rect(slip.grow(1.0), Wood.CHOICE, false, 3.0)
	icon.call(Vector2(slip.position.x + 17.0, slip.get_center().y))
	_text(canvas, Vector2(slip.position.x + 32.0, slip.get_center().y), said, 19.0, Wood.INK, -1)
	if far_note.is_empty():
		return
	var clock: Rect2 = _metrics["clock"]
	Wood.slip(canvas, clock, 0.015)
	_text(canvas, clock.get_center(), far_note[0], _fit(far_note[0], 19.0, clock.size.x - 8.0),
			Wood.BRICK if far_note[1] else Wood.INK)


## Your sheet: `lines` [in large, in small], `note` ([text, warns] or []) large at its end. `framed` marks a watched
## player who is to move; `beat` is the pulse of the last seconds.
func _draw_sheet(canvas: CanvasItem, lines: Array, note: Array, framed: bool, beat := 1.0) -> void:
	var sheet: Rect2 = _metrics["sheet"]
	var small: String = lines[1]
	var time: String = "" if note.is_empty() else note[0]
	var ink: Color = Wood.BRICK if not note.is_empty() and note[1] else Wood.INK
	var rows := [[lines[0], 20.0, Wood.INK], [time, 22.0 * beat, ink], [small, 14.0, Wood.INK]].filter(
			func(row: Array) -> bool: return row[0] != "")
	if _wide: # a narrow column, as high as its words, its foot where it is
		var broken: Array = []
		for row: Array in rows:
			broken.append_array(_wrapped(row, sheet.size.x - 10.0))
		rows = broken
		var high := 24.0 * rows.size() + 20.0
		sheet = Rect2(sheet.position.x, sheet.end.y - high, sheet.size.x, high)
	Wood.slip(canvas, sheet)
	if framed:
		canvas.draw_rect(sheet.grow(1.0), Wood.CHOICE, false, 3.0)
	if _wide: # a column: one thing under another, centred as a whole
		for i in rows.size():
			var at := sheet.get_center() + Vector2(0, (i - (rows.size() - 1) / 2.0) * 24.0)
			_text(canvas, at, rows[i][0], rows[i][1], rows[i][2])
		return
	var left := sheet.position.x + 12.0
	var room := sheet.size.x - 36.0 - (0.0 if time.is_empty() else _text_width(time, 22.0))
	var first := sheet.get_center().y if small.is_empty() else sheet.position.y + sheet.size.y * 0.33
	_text(canvas, Vector2(left, first), lines[0], _fit(lines[0], 22.0, room), Wood.INK, -1)
	if not small.is_empty():
		_text(canvas, Vector2(left, sheet.position.y + sheet.size.y * 0.74), small, _fit(small, 15.0, room), Wood.INK, -1)
	_text(canvas, Vector2(sheet.end.x - 14.0, sheet.get_center().y), time, 22.0 * beat, ink, 1)


## `row` ([text, size, ink]) as lines that fit `width`: shrunk if that is enough, else broken between words.
func _wrapped(row: Array, width: float) -> Array:
	var size := _fit(row[0], row[1], width)
	var lines: Array = []
	var line := ""
	for word: String in row[0].split(" "):
		var longer := word if line.is_empty() else line + " " + word
		if not line.is_empty() and _text_width(longer, size) > width:
			lines.append([line, size, row[2]])
			line = word
		else:
			line = longer
	lines.append([line, size, row[2]])
	return lines


## A small round-cornered paper for a number: a slip this small would draw its shadow as a black square.
func _chip(canvas: CanvasItem, rect: Rect2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Wood.PAPER
	box.set_corner_radius_all(roundi(rect.size.y * 0.4))
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 2
	box.shadow_offset = Vector2(1.5, 1.5)
	canvas.draw_style_box(box, rect)


## A sentence on a slip, for a moment.
func _draw_notice(canvas: CanvasItem, at: Vector2) -> void:
	if _notice.is_empty():
		return
	var half := Vector2(_text_width(_notice, 19.0) / 2.0 + 16.0, 20.0)
	Wood.slip(canvas, Rect2(at - half, half * 2.0), -0.02)
	_text(canvas, at, _notice, 19.0, Wood.INK)
