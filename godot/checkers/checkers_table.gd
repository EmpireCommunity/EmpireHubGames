extends "res://shared/game_table.gd"
## The checkers table, the same for the three modes. It decides no rule: it draws view, events and legal paths,
## and sends one of those paths.

const Model := preload("res://checkers/model.gd")
const PathChoice := preload("res://checkers/path_choice.gd")
const Geometry := preload("res://shared/board_geometry.gd")
const Piece := preload("res://checkers/piece.gd")
const Baked := preload("res://baked.gd")

# Safe areas (ux.md, prototype mesa-damas). Piles: the first captured disc and the step to the next.
const WIDE := {
	"size": Vector2(800, 510), "origin": Vector2(164.8, 19.8), "cell": 58.8, "radius": 12.0,
	"top": Vector2(61, 58), "top_step": Vector2(0, 14), "bottom": Vector2(739, 470), "bottom_step": Vector2(0, -14),
	# The mode's name and rule, and what each end of the board is told: opposite corners, clear of the trays.
	"title": Vector2(718, 30), "top_note": Vector2(718, 132), "bottom_note": Vector2(82, 462),
	# Each player's name goes at their end, over the clock where the mode has one.
	"name_up": Vector2(0, -28), "name_down": Vector2(0, -28), "name_width": 130.0, "winner_width": 130.0,
}
const TALL := {
	"size": Vector2(380, 540), "origin": Vector2(4, 84), "cell": 46.5, "radius": 12.0, "rim": 0.085, # 46.5 is 44 px at 360 wide
	"top": Vector2(27, 29), "top_step": Vector2(18, 0), "bottom": Vector2(27, 514), "bottom_step": Vector2(18, 0),
	"title": Vector2(140, 485), "top_note": Vector2(325, 29), "bottom_note": Vector2(325, 514),
	"name_up": Vector2(0, 28), "name_down": Vector2(0, -28), "name_width": 92.0, "winner_width": 70.0,
}
const TITLE_ROOM := 262.0 # the tall title's line ends before the bottom name
const PIECES_PER_SIDE := 12
# What sets a mode apart, said on the table: the name, then the rule. Brasileira is the plain game.
const TITLES := {
	"relampago": ["Relâmpago", "quem zerar o tempo", "perde"],
	"perde-ganha": ["Perde-ganha", "quem ficar sem", "peças vence"],
}
# Why the rules called a draw, in two lines for the narrow column.
const DRAWS := {
	"repetition": ["posição", "repetida"], "king_moves": ["15 jogadas", "só de damas"],
	"material": ["sem captura", "nem nova dama"], "endgame": ["limite de", "jogadas no final"],
}
const DRAG_START := 8.0
const MOVE := 0.22 # one step of the path
const PATH_MAX := 0.9 # a long capture shortens its steps
const CAPTURE := 0.3

@onready var _board: Node2D = $Board
@onready var _underlay: Node2D = $Underlay
@onready var _piles: Node2D = $Piles
@onready var _pieces: Node2D = $Pieces
@onready var _overlay: Node2D = $Overlay

var _metrics: Dictionary = WIDE
var _view := {}
var _flipped := false
var _nodes := {} # square -> Piece
var _leaving: Array[Node2D] = [] # captured pieces on their way out
var _in_flight := {"w": 0, "b": 0}
var _motion: Tween
var _second := -1
var _prefix: Array = [] # empty: no piece chosen
var _press := {}
var _sent: Array = [] # path waiting for the server
var _dragged := false # the sent piece already stands at its destination
var _board_art: Node2D # the board, drawn once
var _busy := false # the last move is still being shown: offers and the ending wait for it
var _draw_reason := ""
var _taken_squares: Array = [] # what a move shown without motion took, marked until the next update


func _ready() -> void:
	_board_art = Baked.new(_board)
	add_child(_board_art)
	move_child(_board_art, 0)
	_underlay.draw.connect(_draw_underlay)
	_piles.material = Piece.disc_material()
	_piles.draw.connect(_draw_piles)
	_overlay.draw.connect(_draw_overlay)
	super()


## Only Relâmpago has something that moves on its own: redraw when the second shown changes, not every frame.
func _process(_delta: float) -> void:
	if _view.is_empty() or _view["mode"] != "relampago" or _turn_at < 0 or _turn_seats.is_empty():
		return
	var second := ceili(_time_left_of_turn(Time.get_ticks_msec()) / 1000.0)
	if second != _second:
		_second = second
		_tick_clock(second, _underlay)
		_underlay.queue_redraw()


## The colour, "w" or "b", of whoever sits at the top or bottom end of the board.
func _side_at(note: String) -> String:
	var bottom := _bottom_side()
	if note == "bottom_note":
		return bottom
	return "w" if bottom == "b" else "b"


## Name and rule of the mode or how the match ended, and at each end its player's name over the clock (Relâmpago) or
## the pieces still to lose (Perde-ganha).
func _draw_mode() -> void:
	var mode: String = _view["mode"]
	var lines: Array = TITLES.get(mode, [])
	if not _result.is_empty() and not _busy:
		lines = _ending_lines()
	if not lines.is_empty():
		var title: Vector2 = _metrics["title"]
		if _wide:
			for i in lines.size():
				_text(_underlay, title + Vector2(0, 0 if i == 0 else 6.0 + 17.0 * i), lines[i], 18 if i == 0 else 14, Palette.TEXT)
		else:
			var line := "%s: %s" % [lines[0], " ".join(PackedStringArray(lines.slice(1))).strip_edges()]
			var size := 15.0
			while size > 13.0 and _text_width(line, size) > TITLE_ROOM:
				size -= 0.5
			_text(_underlay, title, line, size, Palette.TEXT)
	for note: String in ["top_note", "bottom_note"]:
		var side := _side_at(note)
		var seat: int = _view["white" if side == "w" else "black"]
		var name_at: Vector2 = _metrics[note]
		if TITLES.has(mode):
			name_at += _metrics["name_down" if note == "bottom_note" else "name_up"]
		_name_plate(_underlay, name_at, _seat_label(seat, 15.0, _metrics["name_width"]), _turn_seats.has(seat), 15.0)
		if mode == "perde-ganha":
			var left: int = PIECES_PER_SIDE - _taken()[side]
			var at: Vector2 = _metrics[note] + Vector2(28.0 - CLOCK.x / 2.0, 0)
			_text(_underlay, at, "%s %d" % ["falta" if left == 1 else "faltam", left], 15, Palette.TEXT, -1)
		elif mode == "relampago":
			_draw_clock(_underlay, _metrics[note], seat)


## How the match ended: a head that says why, then who won, or why nobody did.
func _ending_lines() -> Array:
	var reason: String = _result["reason"]
	var winner := _winner_seat()
	if winner < 0:
		return ["Empate"] + DRAWS.get(_draw_reason, [])
	var head: String = ENDED.get(reason, "Fim da partida")
	if reason == "normal":
		head = "Fim das peças" if _taken().values().has(PIECES_PER_SIDE) else "Sem jogada"
	if not _wide:
		return [head, _winner(15.0, TITLE_ROOM - _text_width("%s:  venceu" % head, 15.0))]
	var width: float = _metrics["winner_width"]
	var whole := _winner(14.0, width)
	return [head, whole] if _text_width(whole, 14.0) <= width else [head] + _winner_lines(14.0, width)


func _design_size() -> Vector2:
	_metrics = WIDE if _wide else TALL
	return _metrics["size"]


func _set_visible_area(area: Rect2) -> void:
	_board.visible_area = area
	_board_art.fit(area, scale.x)


func _cancel_input() -> void:
	_press = {}
	_auto_select()


func _accepts_input() -> bool:
	return not _view.is_empty()


func apply_result(message: Dictionary) -> void:
	super(message)
	_underlay.queue_redraw()


func apply_update(message: Dictionary) -> void:
	var view := Model.view(message["view"])
	var secret := {}
	if message["secret"] != null:
		secret = Model.secret(message["secret"])
	if view.is_empty() or (message["secret"] != null and secret.is_empty()):
		failed.emit("malformed checkers update")
		return
	var move := Model.move(message["events"])
	var arrived: bool = _dragged and not move.is_empty() and move["path"] == _sent

	var crowned := _crowns(move, view["board"])
	var fresh: bool = view["last"].is_empty() and (_view.is_empty() or not _view["last"].is_empty())
	_draw_reason = ""
	for event: Dictionary in message["events"]:
		if event["type"] == "draw" and event.get("reason") is String:
			_draw_reason = event["reason"]
	_seq = message["seq"]
	_forget_result(_seq)
	_view = view
	_legal = secret.get("legal", [])
	_pending = false
	_sent = []
	_dragged = false
	_press = {}
	_settle_round += 1

	var moving: bool = message["animate"] and not _reduced
	_board.place(_metrics["origin"], _metrics["cell"], _trays(), _metrics.get("rim", _board.RIM))
	_flipped = _match_seat != null and _view["black"] == _match_seat
	var duration := _sync_pieces(move if moving else {}, arrived)
	_busy = duration > 0.0
	_taken_squares = [] if moving or move.is_empty() else move["captured"]
	_auto_select()
	_redraw()
	if message["animate"] and not move.is_empty():
		# The mover lands first; what it took reaches the tray CAPTURE later.
		var taken: bool = not move["captured"].is_empty()
		var landing := maxf(duration - CAPTURE, 0.0) if taken else duration
		if not taken or landing < duration:
			_sounds.play("piece", landing)
		if taken:
			var side := "w" if _view["board"][move["path"][-1]].to_lower() == "b" else "b"
			# A ring where each one stood, one after the other.
			for i in move["captured"].size():
				_effects.play("capture", _center(move["captured"][i]),
						{"colour": Piece.FACES[side], "radius": _metrics["cell"] * 0.45, "delay": landing + i * 0.08})
		# The move that ends the match leaves the end to speak alone.
		if crowned and not _turn_seats.is_empty():
			_sounds.play("call", duration + 0.1)
	# A board nobody has moved on yet: each player is told which pieces are theirs.
	if fresh and _match_seat != null and [_view["white"], _view["black"]].has(_match_seat):
		_notify(_overlay, "Você joga de %s" % ("roxas" if _view["black"] == _match_seat else "brancas"))
	_settle_after(duration, _seq)


func _on_settled() -> void:
	_busy = false
	_redraw()


func _end_pause() -> float:
	return 0.2


func _turn_spot() -> Vector2:
	var cell: float = _metrics["cell"]
	return _metrics["origin"] + Vector2(cell * 4.0, cell * 8.12)


## The winner's half of the board.
func _winner_spot(seat: int) -> Vector2:
	if _view.is_empty() or seat < 0:
		return super(seat)
	var side := "w" if _view["white"] == seat else "b"
	var cell: float = _metrics["cell"]
	return _metrics["origin"] + Vector2(cell * 4.0, cell * (6.0 if side == _bottom_side() else 2.0))


func _end_piece() -> Node2D:
	if _view.is_empty() or _view["last"].is_empty() or _result.get("reason") != "normal":
		return null
	return _nodes.get(_view["last"][-1])


## Whether this move turns a man into a king, seen on the board still shown.
func _crowns(move: Dictionary, board: String) -> bool:
	if move.is_empty() or _view.is_empty():
		return false
	var was: String = _view["board"][move["path"][0]]
	return was in ["w", "b"] and board[move["path"][-1]] == was.to_upper()


func _refresh(_animate: bool) -> void:
	if not is_node_ready():
		return
	_board.place(_metrics["origin"], _metrics["cell"], _trays(), _metrics.get("rim", _board.RIM))
	if _view.is_empty():
		return
	_flipped = _match_seat != null and _view["black"] == _match_seat
	_busy = false
	_sync_pieces({}, false)
	_auto_select()
	_redraw()


func _on_table_changed() -> void:
	_redraw()


func _on_rejected() -> void:
	var path := _sent
	_sent = []
	_dragged = false
	_sounds.play("refused")
	_auto_select()
	_redraw()
	if path.is_empty() or not _nodes.has(path[0]):
		return
	var node: Node2D = _nodes[path[0]]
	var rest := _center(path[0])
	if _reduced:
		node.position = rest
		return
	_glide(_feedback_tween(node), node, rest, MOVE, 0.0)
	_shake(node, rest, MOVE)


# --- pieces -------------------------------------------------------------------

func _center(square: int) -> Vector2:
	return Geometry.center(square, _flipped, _metrics["origin"], _metrics["cell"])


## Makes the pieces match the view. With a move, the moving piece walks its path and then the captured ones
## leave. Returns how long that takes.
func _sync_pieces(move: Dictionary, arrived: bool) -> float:
	_stop_feedback()
	if _motion:
		_motion.kill()
		_motion = null
	for node in _leaving:
		node.queue_free()
	_leaving.clear()
	_in_flight = {"w": 0, "b": 0}

	var board: String = _view["board"]
	var mover: Node2D = null
	if not move.is_empty():
		var path: Array = move["path"]
		if _nodes.has(path[0]) and move["captured"].all(func(square: int) -> bool: return _nodes.has(square)):
			mover = _nodes[path[0]]
			_nodes.erase(path[0])
			for square: int in move["captured"]:
				_leaving.append(_nodes[square])
				_in_flight[_nodes[square].side] += 1
				_nodes.erase(square)
			if _nodes.has(path[-1]):
				_nodes[path[-1]].queue_free()
			_nodes[path[-1]] = mover

	var size := Piece.scale_for(_metrics["cell"])
	for square in 64:
		var piece := board[square]
		if piece == ".":
			if _nodes.has(square):
				_nodes[square].queue_free()
				_nodes.erase(square)
			continue
		var node: Node2D = _nodes.get(square)
		if node == null:
			node = Piece.new()
			_pieces.add_child(node)
			_nodes[square] = node
		var king := piece == piece.to_upper()
		# A piece that is being crowned keeps its old look until it gets there.
		node.set_look(piece.to_lower(), king and (node != mover or node.king))
		node.position = _center(square)
		node.scale = size
		node.z_index = 0
		node.lift = 0.0

	if mover == null:
		return 0.0
	return _walk(mover, move["path"], arrived, board[move["path"][-1]])


func _walk(mover: Node2D, path: Array, arrived: bool, becomes: String) -> float:
	var duration := 0.0
	mover.z_index = 2
	_motion = create_tween()
	if not arrived:
		mover.position = _center(path[0])
		var step := minf(MOVE, PATH_MAX / (path.size() - 1))
		for i in range(1, path.size()):
			_glide(_motion, mover, _center(path[i]), step, 0.0)
			duration += step
	if not _leaving.is_empty():
		var taken := _taken()
		var placed := {"w": 0, "b": 0}
		for i in _leaving.size():
			var node := _leaving[i]
			var side: String = node.side
			var index: int = taken[side] - _in_flight[side] + placed[side]
			placed[side] += 1
			var tweener := _motion if i == 0 else _motion.parallel()
			node.z_index = 1
			tweener.tween_property(node, "position", _pile_spot(side, index), CAPTURE)
			_motion.parallel().tween_property(node, "scale", Piece.scale_for(_metrics["radius"] / Piece.SIZE), CAPTURE)
			_motion.parallel().tween_method(node.hop.bind(0.0), 0.0, 1.0, CAPTURE)
		duration += CAPTURE
	_motion.tween_callback(_land.bind(mover, becomes))
	# Keeps the tween valid when nothing else moves.
	_motion.tween_interval(0.01)
	return duration


func _land(mover: Node2D, becomes: String) -> void:
	for node in _leaving:
		node.queue_free()
	_leaving.clear()
	_in_flight = {"w": 0, "b": 0}
	mover.z_index = 0
	var crowned: bool = becomes == becomes.to_upper() and not mover.king
	mover.set_look(mover.side, becomes == becomes.to_upper(), mover.ring)
	if crowned:
		var rest := mover.scale
		mover.scale = rest * 1.25
		_feedback_tween(mover).tween_property(mover, "scale", rest, 0.15)
	_redraw()


## The colour at the bottom of the screen.
func _bottom_side() -> String:
	return "b" if _flipped else "w"


## Where the index-th captured piece of a colour rests: each player keeps what they took on their own side.
func _pile_spot(side: String, index: int) -> Vector2:
	var at_top := side == _bottom_side()
	var first: Vector2 = _metrics["top"] if at_top else _metrics["bottom"]
	var step: Vector2 = _metrics["top_step"] if at_top else _metrics["bottom_step"]
	return first + step * index


## A piece on its way: it rises and comes down on arrival. `from` is how high it starts.
func _glide(tween: Tween, node: Node2D, to: Vector2, seconds: float, from: float) -> void:
	tween.tween_property(node, "position", to, seconds).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_method(node.hop.bind(from), 0.0, 1.0, seconds)


## How many pieces of each colour are off the board.
func _taken() -> Dictionary:
	var taken := {"w": PIECES_PER_SIDE, "b": PIECES_PER_SIDE}
	for piece: String in _view["board"]:
		if piece != ".":
			taken[piece.to_lower()] -= 1
	return taken


## The same, without the ones still flying to their tray.
func _resting(side: String) -> int:
	return maxi(0, _taken()[side] - _in_flight[side])


## The slot behind each pile, long enough for every piece of a colour and the count.
func _trays() -> Array[Rect2]:
	var trays: Array[Rect2] = []
	for end: String in ["top", "bottom"]:
		var first: Vector2 = _metrics[end]
		var step: Vector2 = _metrics[end + "_step"]
		var last := first + step * (PIECES_PER_SIDE - 1) + step.normalized() * (36.0 if _wide else 30.0)
		trays.append(Rect2(first, Vector2.ZERO).expand(last).grow(_metrics["radius"] + 6.0))
	return trays


# --- choosing -----------------------------------------------------------------

## With a single piece able to move there is nothing to choose: its squares show at once.
func _auto_select() -> void:
	var starts := PathChoice.starts(_legal) if _can_act() else []
	_prefix = [starts[0]] if starts.size() == 1 else []


func _redraw() -> void:
	var starts := PathChoice.starts(_legal) if _can_act() and not _busy else []
	for square: int in _nodes:
		var node: Node2D = _nodes[square]
		node.set_look(node.side, node.king, Palette.TURN if starts.has(square) else Color.TRANSPARENT)
	_underlay.queue_redraw()
	_piles.queue_redraw()
	_overlay.queue_redraw()


func _square_rect(square: int, inset: float) -> Rect2:
	var cell: float = _metrics["cell"]
	return Rect2(_center(square) - Vector2.ONE * cell / 2.0, Vector2.ONE * cell).grow(-cell * inset)


func _draw_underlay() -> void:
	if _view.is_empty():
		return
	_draw_mode()
	for square: int in ([_view["last"][0], _view["last"][-1]] if not _view["last"].is_empty() else []):
		_underlay.draw_rect(_square_rect(square, 0.04), Palette.LAST, false, _metrics["cell"] * 0.065)

	for side: String in ["w", "b"]:
		var shown := _resting(side)
		var beside := Vector2(28, 0)
		if _wide:
			beside = Vector2(0, 32 if side == _bottom_side() else -32)
		if shown > 0:
			_text(_underlay, _pile_spot(side, shown - 1) + beside, str(shown), 18.0, Palette.TEXT)
		elif _wide:
			# The tray stands upright and is narrower than the words: they go past its closed end.
			var past := Vector2(0, -34 if side == _bottom_side() else 32)
			_text(_underlay, _pile_spot(side, 0) + past, "Sem capturas", 13.0, Palette.TEXT)
		else:
			# An empty tray says what it counts, from its left end.
			var from := _pile_spot(side, 0) - Vector2(_metrics["radius"], 0)
			_text(_underlay, from, "Sem capturas", 14.0, Palette.TEXT, -1)

	# What was taken by a move nobody saw go.
	for square: int in _taken_squares:
		var reach: Vector2 = Vector2.ONE * _metrics["cell"] * 0.2
		for flip: Vector2 in [Vector2.ONE, Vector2(-1, 1)]:
			_underlay.draw_line(_center(square) - reach * flip, _center(square) + reach * flip, Palette.WARNING,
					_metrics["cell"] * 0.08, true)

	# A move sent and not yet answered keeps its square and where it goes.
	if not _sent.is_empty():
		_underlay.draw_rect(_square_rect(_sent[0], 0.0), Color(Palette.TURN, 0.3))
		if not _dragged:
			_dashed(_underlay, _square_rect(_sent[-1], 0.06), 0.22)

	if _prefix.is_empty() or _busy:
		return
	_underlay.draw_rect(_square_rect(_prefix[0], 0.0), Color(Palette.TURN, 0.3))
	var offered := PathChoice.options(_legal, _prefix)
	var way: Array = offered["way"]
	for i in range(1, _prefix.size()):
		_underlay.draw_rect(_square_rect(_prefix[i], 0.06), Color(Palette.TURN, 0.45))
	for square: int in way.slice(_prefix.size()) + offered["forks"]:
		_dashed(_underlay, _square_rect(square, 0.06), 0.22)


func _draw_piles() -> void:
	if _view.is_empty():
		return
	for side: String in ["w", "b"]:
		for i in _resting(side):
			var at := _pile_spot(side, i)
			Piece.draw_shadow(_piles, at, _metrics["radius"])
			Piece.draw_disc(_piles, at, _metrics["radius"], side)
	if TITLES.has(_view["mode"]):
		for note: String in ["top_note", "bottom_note"]:
			Piece.draw_disc(_piles, _metrics[note] - Vector2(CLOCK.x / 2.0 - 15.0, 0), 9.0, _side_at(note))


## The squares of a multiple capture carry their order along the path.
func _draw_overlay() -> void:
	if not _metrics.is_empty():
		_draw_notice(_overlay, _metrics["origin"] + Vector2.ONE * _metrics["cell"] * 4.0)
	if _prefix.is_empty() or _busy:
		return
	var offered := PathChoice.options(_legal, _prefix)
	var way: Array = offered["way"]
	var forks: Array = offered["forks"]
	if PathChoice.matching(_legal, _prefix)[0].size() <= 2:
		return
	var numbers := {} # square -> order numbers; a king may cross the same square twice
	for i in range(1, way.size()):
		numbers[way[i]] = numbers.get(way[i], []) + [str(i)]
	for square: int in forks:
		numbers[square] = numbers.get(square, []) + [str(way.size())]
	for square: int in numbers:
		var at := _center(square)
		var cell: float = _metrics["cell"]
		if _nodes.has(square):
			at += Vector2(0.28, -0.28) * cell
		_panel(_overlay, Rect2(at - Vector2.ONE * cell * 0.24, Vector2.ONE * cell * 0.48), Palette.INK)
		_text(_overlay, at, "·".join(numbers[square]), cell * 0.34, Palette.TEXT)


# --- keyboard -----------------------------------------------------------------

## The pieces that can move; with one chosen, the squares that tell its paths apart, or where the one left ends.
func _key_targets() -> Array:
	if not _can_act() or _busy:
		return []
	var squares := PathChoice.starts(_legal)
	if not _prefix.is_empty():
		var offered := PathChoice.options(_legal, _prefix)
		squares = offered["forks"] if not offered["forks"].is_empty() else offered["way"].slice(-1)
	return squares.map(func(square: int) -> Dictionary: return {"id": square, "rect": _square_rect(square, 0.0)})


func _key_choose(square: Variant) -> void:
	if _prefix.is_empty():
		_prefix = [square]
		_redraw()
	else:
		_choose(PathChoice.tap(_legal, _prefix, square))


func _key_give_up() -> void:
	_prefix = []
	_auto_select()
	_redraw()


func _key_words() -> String:
	return "" if _prefix.is_empty() else "Enter confirma, Esc desiste"


func _notice_canvas() -> CanvasItem:
	return _overlay


# --- input --------------------------------------------------------------------

func _press_at(at: Vector2) -> void:
	if not _press.is_empty():
		_press = {}
		_refresh(false)
	if not _can_act():
		return
	if _busy:
		# Whoever is quicker than the animation gets the offers at once.
		_busy = false
		_redraw()
	var square := Geometry.square_at(at, _flipped, _metrics["origin"], _metrics["cell"])
	if not _prefix.is_empty() and square != _prefix[0] and _choose(PathChoice.tap(_legal, _prefix, square)):
		return
	var starts := PathChoice.starts(_legal)
	if starts.has(square):
		var chosen: bool = not _prefix.is_empty() and _prefix[0] == square
		if not chosen:
			_prefix = [square]
		_press = {"square": square, "start": at, "dragging": false, "chosen": chosen}
		_redraw()
		return
	# Another piece of this person cannot move now: it shakes.
	var mine: String = "b" if _view["black"] == _your_seat else "w"
	if _nodes.has(square) and _nodes[square].side == mine:
		_sounds.play("refused")
		if PathChoice.captures(_legal, _view["board"]):
			_notify(_overlay, "Você precisa capturar")
		if not _reduced:
			_shake(_nodes[square], _center(square), 0.0)
	_auto_select()
	_redraw()


func _drag_to(at: Vector2) -> void:
	if _press.is_empty():
		return
	if not _press["dragging"]:
		if at.distance_to(_press["start"]) < DRAG_START:
			return
		_press["dragging"] = true
	var node: Node2D = _nodes[_press["square"]]
	node.position = at
	node.z_index = 5
	node.lift = 1.0


func _release_at(at: Vector2, canceled: bool) -> void:
	if _press.is_empty():
		return
	var press := _press
	_press = {}
	var square: int = press["square"]
	var node: Node2D = _nodes[square]
	if press["dragging"]:
		node.z_index = 0
		var target := Geometry.square_at(at, _flipped, _metrics["origin"], _metrics["cell"])
		if not canceled and target >= 0 and _choose(PathChoice.drop(_legal, _prefix, target), true):
			return
		if _reduced:
			node.position = _center(square)
			node.lift = 0.0
		else:
			_glide(_feedback_tween(node), node, _center(square), MOVE, node.lift)
	elif not canceled and press["chosen"]:
		# A second tap on the piece: its own square may end a capture; otherwise start over.
		if _choose(PathChoice.tap(_legal, _prefix, square)):
			return
		_prefix = []
		_auto_select()
		_redraw()


## Follows a tap or a drop. False when the square meant nothing, or when a dragged piece must go back.
func _choose(choice: Dictionary, dragged := false) -> bool:
	if choice.has("move"):
		_send(choice["move"], dragged)
		return true
	if not choice.has("prefix"):
		return false
	if choice["prefix"] != _prefix:
		_prefix = choice["prefix"]
		_redraw()
	return not dragged


func _send(path: Array, dragged: bool) -> void:
	_sent = path
	_dragged = dragged
	if dragged:
		var node: Node2D = _nodes[path[0]]
		node.position = _center(path[-1])
		if _reduced:
			node.lift = 0.0
		else:
			_feedback_tween(node).tween_property(node, "lift", 0.0, 0.12)
	_emit_intent({"type": "move", "path": path})
	_auto_select()
	_redraw()
