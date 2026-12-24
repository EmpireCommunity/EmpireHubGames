extends "res://shared/game_table.gd"
## The chess table, the same for both modes. It decides no rule: it draws view, events and legal moves, and sends one
## of those moves.

const Model := preload("res://chess/model.gd")
const Piece := preload("res://chess/piece.gd")
const Geometry := preload("res://shared/board_geometry.gd")
const Baked := preload("res://baked.gd")

# Safe areas: the checkers composition, with room for the fifteen pieces a side can lose.
const WIDE := {
	"size": Vector2(800, 510), "origin": Vector2(164.8, 19.8), "cell": 58.8,
	"top": Vector2(61, 44), "top_step": Vector2(0, 18), "bottom": Vector2(739, 466), "bottom_step": Vector2(0, -18),
	"icon": 36.0, "title": Vector2(718, 30), "top_note": Vector2(718, 132), "bottom_note": Vector2(82, 462),
	# Each player's name goes over their clock.
	"name_up": Vector2(0, -28), "name_down": Vector2(0, -28), "name_width": 130.0, "winner_width": 130.0,
}
const TALL := {
	"size": Vector2(380, 540), "origin": Vector2(4, 84), "cell": 46.5, "rim": 0.085, # 46.5 is 44 px at 360 wide
	"top": Vector2(26, 27), "top_step": Vector2(15, 0), "bottom": Vector2(26, 513), "bottom_step": Vector2(15, 0),
	"icon": 30.0, "title": Vector2(140, 487), "top_note": Vector2(325, 29), "bottom_note": Vector2(325, 514),
	# Between each tray and the board: under the top clock and over the bottom one.
	"name_up": Vector2(0, 28), "name_down": Vector2(0, -28), "name_width": 92.0, "winner_width": 70.0,
}
const LOST_MAX := 15
const TITLE_ROOM := 262.0 # the tall title's line ends before the bottom name
const TITLES := {"xadrez-relampago": ["Relâmpago", "3 min + 2 s", "por jogada"]}
const ENDS := {
	"mate": ["Xeque-mate", "", ""], "stalemate": ["Empate", "rei afogado", ""],
	"material": ["Empate", "material", "insuficiente"], "repetition": ["Empate", "posição", "repetida 3×"],
	"fifty": ["Empate", "regra dos", "50 lances"],
}
const CHECK := Color("d93a2b")
const CHOICE := Color("e3c79f")
const DRAG_START := 8.0
const MOVE := 0.26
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
var _leaving: Array[Node2D] = [] # the captured piece on its way out
var _in_flight := {"w": 0, "b": 0}
var _motion: Tween
var _second := -1
var _selected := -1
var _press := {}
var _promoting: Array = [] # the promotions of the pawn being moved, while this person chooses
var _sent := {} # move waiting for the server
var _dragged := false # the sent piece already stands at its destination
var _board_art: Node2D
var _busy := false # the last move is still being shown: offers and the ending wait for it
var _taken_square := -1 # where a move shown without motion took a piece, marked until the next update
var _over_square := -1 # the offered square under a dragged piece


func _ready() -> void:
	_board_art = Baked.new(_board)
	add_child(_board_art)
	move_child(_board_art, 0)
	_underlay.draw.connect(_draw_underlay)
	_piles.draw.connect(_draw_piles)
	_overlay.draw.connect(_draw_overlay)
	super()


## The clocks are the only thing that moves on its own: redraw when the second shown changes, not every frame.
func _process(_delta: float) -> void:
	if _view.is_empty() or _turn_at < 0 or _turn_seats.is_empty():
		return
	var second := ceili(_time_left_of_turn(Time.get_ticks_msec()) / 1000.0)
	if second != _second:
		_second = second
		_tick_clock(second, _underlay)
		_underlay.queue_redraw()


## The base stops the clock; with nothing offered (a spectator) nothing else would draw it again.
func apply_result(message: Dictionary) -> void:
	super(message)
	_underlay.queue_redraw()


func _design_size() -> Vector2:
	_metrics = WIDE if _wide else TALL
	return _metrics["size"]


func _set_visible_area(area: Rect2) -> void:
	_board.visible_area = area
	_board_art.fit(area, scale.x)


func _cancel_input() -> void:
	_press = {}
	_selected = -1
	_over_square = -1
	_promoting = []


func _accepts_input() -> bool:
	return not _view.is_empty()


func apply_update(message: Dictionary) -> void:
	var view := Model.view(message["view"])
	var secret := {}
	if message["secret"] != null:
		secret = Model.secret(message["secret"])
	if view.is_empty() or (message["secret"] != null and secret.is_empty()):
		failed.emit("malformed chess update")
		return
	var move := Model.move(message["events"])
	# A dragged pawn still waiting for its promotion has nothing sent yet.
	var arrived: bool = _dragged and not _sent.is_empty() and not move.is_empty() and move["from"] == _sent["from"] \
			and move["to"] == _sent["to"]

	var fresh: bool = view["last"].is_empty() and (_view.is_empty() or not _view["last"].is_empty())
	_seq = message["seq"]
	_forget_result(_seq)
	_view = view
	_legal = secret.get("legal", [])
	_pending = false
	_sent = {}
	_dragged = false
	_cancel_input()
	_settle_round += 1

	_board.place(_metrics["origin"], _metrics["cell"], _trays(), _metrics.get("rim", _board.RIM))
	_flipped = _plays_black()
	var moving: bool = message["animate"] and not _reduced
	var duration := _sync_pieces(move if moving else {}, arrived)
	_busy = duration > 0.0
	_taken_square = -1 if moving or move.is_empty() else int(move["captured"])
	_redraw()
	if message["animate"] and not move.is_empty():
		_sound_move(move, duration)
	# A board nobody has moved on yet: each player is told which pieces are theirs.
	if fresh and _match_seat != null and [_view["white"], _view["black"]].has(_match_seat):
		_notify(_overlay, "Você joga de %s" % ("pretas" if _view["black"] == _match_seat else "brancas"))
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


## The piece that gave mate.
func _end_piece() -> Node2D:
	if _view.is_empty() or _view["end"] != "mate" or _view["last"].is_empty():
		return null
	return _nodes.get(_view["last"][1])


## The mover lands first; a captured piece reaches its tray CAPTURE later.
func _sound_move(move: Dictionary, duration: float) -> void:
	var taken: bool = move["captured"] >= 0
	var landing := maxf(duration - CAPTURE, 0.0) if taken else duration
	_sounds.play("piece", landing)
	var cell: float = _metrics["cell"]
	if taken:
		var colour: Color = Piece.LOOKS[_side_of(move["piece"]) != "w"][0]
		_effects.play("capture", _center(move["captured"]), {"colour": colour, "radius": cell * 0.45, "delay": landing})
	# The move that ends the match leaves the end to speak alone.
	if _turn_seats.is_empty():
		return
	if move["promotion"] != "":
		_sounds.play("call", duration + 0.1)
	if move["check"]:
		_sounds.play("call", duration + 0.15)


func _refresh(_animate: bool) -> void:
	if not is_node_ready():
		return
	_board.place(_metrics["origin"], _metrics["cell"], _trays(), _metrics.get("rim", _board.RIM))
	if _view.is_empty():
		return
	_flipped = _plays_black()
	_busy = false
	_sync_pieces({}, false)
	_redraw()


func _on_table_changed() -> void:
	_redraw()


func _on_rejected() -> void:
	var move := _sent
	_sent = {}
	_dragged = false
	_sounds.play("refused")
	_redraw()
	if move.is_empty() or not _nodes.has(move["from"]):
		return
	var node: Node2D = _nodes[move["from"]]
	var rest := _center(move["from"])
	if _reduced:
		node.position = rest
		return
	_glide(_feedback_tween(node), node, rest, MOVE, 0.0)
	_shake(node, rest, MOVE)


## By who played the match on screen, so that a chair freed as it ends does not turn the board round.
func _plays_black() -> bool:
	return _match_seat != null and _view["black"] == _match_seat


# --- pieces -------------------------------------------------------------------

func _center(square: int) -> Vector2:
	return Geometry.center(square, _flipped, _metrics["origin"], _metrics["cell"])


static func _side_of(piece: String) -> String:
	return "w" if Model.is_white(piece) else "b"


## Makes the pieces match the view. With a move, the moving piece flies (the rook with it, when castling) and then the
## captured one leaves. Returns how long that takes.
func _sync_pieces(move: Dictionary, arrived: bool) -> float:
	_stop_feedback()
	if _motion:
		_motion.kill()
		_motion = null
	for node in _leaving:
		node.queue_free()
	_leaving.clear()
	_in_flight = {"w": 0, "b": 0}

	var mover: Node2D = null
	var rook: Node2D = null
	if not move.is_empty() and _nodes.has(move["from"]) and (move["captured"] < 0 or _nodes.has(move["captured"])):
		mover = _nodes[move["from"]]
		_nodes.erase(move["from"])
		if move["captured"] >= 0:
			var victim: Node2D = _nodes[move["captured"]]
			_leaving.append(victim)
			_in_flight[_side_of(victim.piece)] += 1
			_nodes.erase(move["captured"])
		if _nodes.has(move["to"]):
			_nodes[move["to"]].queue_free()
		_nodes[move["to"]] = mover
		var castle: Array = move["rook"]
		if not castle.is_empty() and _nodes.has(castle[0]):
			rook = _nodes[castle[0]]
			_nodes.erase(castle[0])
			_nodes[castle[1]] = rook

	var board: PackedStringArray = _view["board"]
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
			node.piece = piece
			_pieces.add_child(node)
			_nodes[square] = node
		# A pawn being promoted keeps its look until it gets there.
		if node != mover or move["promotion"] == "":
			node.piece = piece
		node.position = _center(square)
		node.scale = size
		node.z_index = 0
		node.lift = 0.0

	if mover == null:
		return 0.0
	return _walk(mover, rook, move, arrived)


func _walk(mover: Node2D, rook: Node2D, move: Dictionary, arrived: bool) -> float:
	var duration := 0.0
	mover.z_index = 2
	_motion = create_tween()
	if not arrived:
		mover.position = _center(move["from"])
		_glide(_motion, mover, _center(move["to"]), MOVE, 0.0)
		duration += MOVE
	if rook != null:
		rook.position = _center(move["rook"][0])
		var tweener := _motion if arrived else _motion.parallel()
		tweener.tween_property(rook, "position", _center(move["rook"][1]), MOVE).set_trans(Tween.TRANS_SINE)
		if arrived:
			duration += MOVE
	for node in _leaving:
		var side := _side_of(node.piece)
		node.z_index = 1
		_motion.tween_property(node, "position", _pile_spot(side, maxi(0, _view["captured"][side].length() - 1)), CAPTURE)
		_motion.parallel().tween_property(node, "scale", Piece.scale_for(_metrics["icon"]), CAPTURE)
		_motion.parallel().tween_method(node.hop.bind(0.0), 0.0, 1.0, CAPTURE)
		duration += CAPTURE
	_motion.tween_callback(_land.bind(mover, _view["board"][move["to"]]))
	# Keeps the tween valid when nothing else moves.
	_motion.tween_interval(0.01)
	return duration


func _land(mover: Node2D, becomes: String) -> void:
	for node in _leaving:
		node.queue_free()
	_leaving.clear()
	_in_flight = {"w": 0, "b": 0}
	mover.z_index = 0
	if becomes != "." and becomes != mover.piece:
		mover.piece = becomes
		var rest := mover.scale
		mover.scale = rest * 1.25
		_feedback_tween(mover).tween_property(mover, "scale", rest, 0.18)
	_redraw()


## A piece on its way: it rises and comes down on arrival. `from` is how high it starts.
func _glide(tween: Tween, node: Node2D, to: Vector2, seconds: float, from: float) -> void:
	tween.tween_property(node, "position", to, seconds).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_method(node.hop.bind(from), 0.0, 1.0, seconds)


## The colour at the bottom of the screen.
func _bottom_side() -> String:
	return "b" if _flipped else "w"


## Where the index-th piece a colour lost rests: with the player who took it.
func _pile_spot(side: String, index: int) -> Vector2:
	var at_top := side == _bottom_side()
	var first: Vector2 = _metrics["top"] if at_top else _metrics["bottom"]
	var step: Vector2 = _metrics["top_step"] if at_top else _metrics["bottom_step"]
	return first + step * index


## The slot behind each row of lost pieces.
func _trays() -> Array[Rect2]:
	var trays: Array[Rect2] = []
	for end: String in ["top", "bottom"]:
		var first: Vector2 = _metrics[end]
		var last: Vector2 = first + _metrics[end + "_step"] * (LOST_MAX - 1)
		trays.append(Rect2(first, Vector2.ZERO).expand(last).grow(_metrics["icon"] * 0.55))
	return trays


# --- drawing ------------------------------------------------------------------

func _redraw() -> void:
	_underlay.queue_redraw()
	_piles.queue_redraw()
	_overlay.queue_redraw()


func _square_rect(square: int, inset: float) -> Rect2:
	var cell: float = _metrics["cell"]
	return Rect2(_center(square) - Vector2.ONE * cell / 2.0, Vector2.ONE * cell).grow(-cell * inset)


## The colour of the last move on a square: the one that shows on its wood.
static func _last_mark(square: int) -> Color:
	# a1 is 0 and dark, seen from either side.
	return Palette.LAST if (square % 8 + square / 8) % 2 == 0 else Palette.LAST_ON_LIGHT


## The squares the chosen piece may go to.
func _offered() -> Array:
	return Model.targets(_legal, _selected) if _selected >= 0 and _can_act() else []


func _draw_underlay() -> void:
	if _view.is_empty():
		return
	_draw_notes()
	var cell: float = _metrics["cell"]
	for square: int in _view["last"]:
		var mark := _last_mark(square)
		_underlay.draw_rect(_square_rect(square, 0.0), Color(mark, 0.35))
		_underlay.draw_rect(_square_rect(square, 0.04), mark, false, cell * 0.065)
	var check: int = _view["check"]
	if check >= 0:
		_underlay.draw_rect(_square_rect(check, 0.0), Color(CHECK, 0.8))
		_underlay.draw_circle(_center(check), cell * 0.45, Palette.TEXT, false, cell * 0.05, true)
	if _view["end"] == "stalemate":
		var stuck := _stalemated_king()
		if stuck >= 0:
			_underlay.draw_circle(_center(stuck), cell * 0.45, Palette.LAST, false, cell * 0.07, true)
	if _taken_square >= 0:
		var reach: Vector2 = Vector2.ONE * cell * 0.4
		for flip: Vector2 in [Vector2.ONE, Vector2(-1, 1)]:
			_underlay.draw_line(_center(_taken_square) - reach * flip, _center(_taken_square) + reach * flip,
					Palette.WARNING, cell * 0.06, true)
	# A move sent and not yet answered keeps its square and where it goes.
	if not _sent.is_empty():
		_underlay.draw_rect(_square_rect(_sent["from"], 0.0), Color(Palette.TURN, 0.55))
		if not _dragged:
			_dashed(_underlay, _square_rect(_sent["to"], 0.06), 0.22)
	if _busy:
		return
	if _selected >= 0 and _can_act():
		_underlay.draw_rect(_square_rect(_selected, 0.0), Color(Palette.TURN, 0.55))
	if _over_square >= 0:
		_underlay.draw_rect(_square_rect(_over_square, 0.0), Color(Palette.TURN, 0.55))
	for square: int in _offered():
		# En passant lands on an empty square and takes all the same.
		var takes: bool = _view["board"][square] != "." or _takes_in_passing(_selected, square)
		if takes:
			_corners(_square_rect(square, 0.0), cell * 0.27)
		else:
			_underlay.draw_circle(_center(square), cell * 0.17, Palette.INK, true, -1.0, true)
			_underlay.draw_circle(_center(square), cell * 0.13, Palette.TURN, true, -1.0, true)


## The king of whoever has no move: the side that did not move last.
func _stalemated_king() -> int:
	if _view["last"].is_empty():
		return -1
	var moved: String = _view["board"][_view["last"][1]]
	if moved == ".":
		return -1
	return _view["board"].find("k" if Model.is_white(moved) else "K")


func _takes_in_passing(from: int, to: int) -> bool:
	return _view["board"][from].to_lower() == "p" and from % 8 != to % 8


## The four corners of a square that holds something to take.
func _corners(rect: Rect2, size: float) -> void:
	for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
			Vector2(rect.position.x, rect.end.y)]:
		var across := Vector2(signf(rect.get_center().x - corner.x) * size, 0)
		var down := Vector2(0, signf(rect.get_center().y - corner.y) * size)
		var points := PackedVector2Array([corner, corner + across, corner + down])
		_underlay.draw_colored_polygon(points, Palette.TURN)
		_underlay.draw_line(corner + across, corner + down, Palette.INK, 1.5, true)


## The mode or how the match ended, and each end's clock under its colour.
func _draw_notes() -> void:
	var lines: Array = TITLES.get(_view["mode"], [])
	if ENDS.has(_view["end"]) and not _busy:
		lines = ENDS[_view["end"]]
	elif _view["check"] >= 0:
		lines = ["Xeque", "", ""]
	var winner := "" if _busy else _winner(14.0 if _wide else 15.0, _metrics["winner_width"])
	var bare := false # time ran out against who could not mate: a draw, and the board says why
	# A draw by rule has said so already.
	if winner != "" and (_view["end"] == "mate" or not ENDS.has(_view["end"])):
		var head: String = "Xeque-mate" if _view["end"] == "mate" else ENDED.get(_result["reason"], "Fim da partida")
		bare = _result["reason"] == "timeout" and _winner_seat() < 0
		if bare:
			lines = [head, "Empate, sem peças", "para dar mate"]
		elif _wide:
			var whole := _winner(14.0, _metrics["winner_width"])
			var fits: bool = _text_width(whole, 14.0) <= _metrics["winner_width"]
			lines = [head] + ([whole, ""] if fits else _winner_lines(14.0, _metrics["winner_width"]))
		else:
			lines = [head, _winner(15.0, TITLE_ROOM - _text_width("%s:  venceu" % head, 15.0)), ""]
	if not lines.is_empty():
		var title: Vector2 = _metrics["title"]
		if _wide:
			for i in lines.size():
				_text(_underlay, title + Vector2(0, 0 if i == 0 else 6.0 + 17.0 * i), lines[i], 18 if i == 0 else 14,
						Palette.TEXT)
		elif bare: # one line would not fit between the board and the trays
			_text(_underlay, title - Vector2(0, 6), "%s: empate" % lines[0], 13, Palette.TEXT)
			_text(_underlay, title + Vector2(0, 8), "sem peças para dar mate", 13, Palette.TEXT)
		else:
			var rest := " ".join(PackedStringArray(lines.slice(1))).strip_edges()
			_text(_underlay, title, lines[0] if rest.is_empty() else "%s: %s" % [lines[0], rest], 15, Palette.TEXT)
	var bottom := _bottom_side()
	for note: String in ["top_note", "bottom_note"]:
		var side := bottom if note == "bottom_note" else ("w" if bottom == "b" else "b")
		var seat: int = _view["white" if side == "w" else "black"]
		_draw_clock(_underlay, _metrics[note], seat)
		Piece.draw_piece(_underlay, _metrics[note] - Vector2(CLOCK.x / 2.0 - 14.0, 1.0), 28.0,
				"P" if side == "w" else "p")
		var offset: Vector2 = _metrics["name_down" if note == "bottom_note" else "name_up"]
		_name_plate(_underlay, _metrics[note] + offset, _seat_label(seat, 15.0, _metrics["name_width"]),
				_turn_seats.has(seat), 15.0)


func _draw_piles() -> void:
	if _view.is_empty():
		return
	for side: String in ["w", "b"]:
		var lost: String = _view["captured"][side]
		var order := range(maxi(0, mini(lost.length(), LOST_MAX) - _in_flight[side]))
		if _pile_spot(side, 1).y < _pile_spot(side, 0).y:
			order.reverse() # a stack going up is drawn from its top, so that each piece keeps its head in sight
		for i: int in order:
			Piece.draw_piece(_piles, _pile_spot(side, i), _metrics["icon"], lost[i])


## The mark of the checked king, over the pieces, and the choice of a promotion.
func _draw_overlay() -> void:
	if _view.is_empty():
		return
	var cell: float = _metrics["cell"]
	_draw_notice(_overlay, _metrics["origin"] + Vector2.ONE * cell * 4.0)
	var check: int = _view["check"]
	if check >= 0:
		var badge := _center(check) + Vector2(0.33, -0.33) * cell
		_overlay.draw_circle(badge, cell * 0.19, Palette.TEXT, true, -1.0, true)
		_overlay.draw_circle(badge, cell * 0.155, CHECK, true, -1.0, true)
		_text(_overlay, badge, "!", cell * 0.3, Palette.TEXT)
	if _promoting.is_empty():
		return
	var squares := Rect2(_metrics["origin"], Vector2.ONE * cell * 8.0)
	_overlay.draw_rect(squares, Color(Palette.INK, 0.6))
	var panel := _choice_rect(0).merge(_choice_rect(3)).grow_individual(10, 34, 10, 10)
	_panel(_overlay, panel, Palette.INK, Palette.TURN, 2)
	_text(_overlay, Vector2(panel.get_center().x, panel.position.y + 17), "Promover para", 15, Palette.TEXT)
	for i in _promoting.size():
		var rect := _choice_rect(i)
		_panel(_overlay, rect, CHOICE)
		var which: String = _promoting[i]["promotion"]
		Piece.draw_piece(_overlay, rect.get_center(), rect.size.x,
				which.to_upper() if _bottom_side() == "w" else which)


## The buttons of the promotion choice, side by side over the middle of the board.
func _choice_rect(index: int) -> Rect2:
	var side := 60.0
	var gap := 8.0
	var centre: Vector2 = _metrics["origin"] + Vector2.ONE * _metrics["cell"] * 4.0
	var left := centre.x - (side * 4.0 + gap * 3.0) / 2.0
	return Rect2(Vector2(left + index * (side + gap), centre.y - side / 2.0), Vector2.ONE * side)


# --- keyboard -----------------------------------------------------------------

## The pieces that can move, then the squares of the one chosen; while a pawn is promoted, the four pieces.
func _key_targets() -> Array:
	if not _can_act() or _busy:
		return []
	if not _promoting.is_empty():
		return range(_promoting.size()).map(func(i: int) -> Dictionary:
			return {"id": "promotion%d" % i, "rect": _choice_rect(i)})
	var squares := _offered()
	if _selected < 0:
		for move: Dictionary in _legal:
			if not squares.has(move["from"]):
				squares.append(move["from"])
	return squares.map(func(square: int) -> Dictionary: return {"id": square, "rect": _square_rect(square, 0.0)})


func _key_choose(id: Variant) -> void:
	if id is String:
		_choose_promotion(_choice_rect(id.to_int()).get_center())
	elif _selected < 0:
		_selected = id
		_redraw()
	else:
		_move(_selected, id, false)


func _key_give_up() -> void:
	if not _promoting.is_empty():
		_choose_promotion(Vector2(-1000, -1000)) # outside the four pieces: the move is given up
		return
	_selected = -1
	_redraw()


func _key_words() -> String:
	return "" if _selected < 0 else "Enter confirma, Esc desiste"


func _notice_canvas() -> CanvasItem:
	return _overlay


# --- input --------------------------------------------------------------------

func _press_at(at: Vector2) -> void:
	if not _press.is_empty():
		_press = {}
		_refresh(false)
	if not _can_act():
		return
	if not _promoting.is_empty():
		_choose_promotion(at)
		return
	# Whoever is quicker than the animation gets the offers at once.
	_busy = false
	var square := Geometry.square_at(at, _flipped, _metrics["origin"], _metrics["cell"])
	if square >= 0 and _offered().has(square):
		_move(_selected, square, false)
		return
	if square >= 0 and not Model.targets(_legal, square).is_empty():
		_press = {"square": square, "start": at, "dragging": false, "chosen": _selected == square}
		_selected = square
		_redraw()
		return
	# Another piece of this person cannot move now: it shakes.
	var mine := "b" if _plays_black() else "w"
	if _nodes.has(square) and _side_of(_nodes[square].piece) == mine:
		_sounds.play("refused")
		if _view["check"] >= 0:
			_notify(_overlay, "Seu rei está em xeque")
		if not _reduced:
			_shake(_nodes[square], _center(square), 0.0)
	_selected = -1
	_redraw()


func _drag_to(at: Vector2) -> void:
	if _press.is_empty():
		return
	if not _press["dragging"]:
		if at.distance_to(_press["start"]) < DRAG_START:
			return
		_press["dragging"] = true
		_hold_still()
	var node: Node2D = _nodes[_press["square"]]
	node.position = at
	node.z_index = 5
	node.lift = 1.0
	# The finger hides the piece: the square it would go to lights up.
	var under := Geometry.square_at(at, _flipped, _metrics["origin"], _metrics["cell"])
	var over := under if under >= 0 and _offered().has(under) else -1
	if over != _over_square:
		_over_square = over
		_underlay.queue_redraw()


func _release_at(at: Vector2, canceled: bool) -> void:
	if _press.is_empty():
		return
	var press := _press
	_press = {}
	_over_square = -1
	_underlay.queue_redraw()
	var square: int = press["square"]
	var node: Node2D = _nodes[square]
	if press["dragging"]:
		node.z_index = 0
		var target := Geometry.square_at(at, _flipped, _metrics["origin"], _metrics["cell"])
		if not canceled and target >= 0 and _offered().has(target):
			_move(square, target, true)
		else:
			_back(node, square)
	elif not canceled and press["chosen"]:
		_selected = -1 # a second tap on the piece drops the choice
		_redraw()


## Stops returns and shakes, which would fight the finger, and leaves every piece on its square.
func _hold_still() -> void:
	_stop_feedback()
	for square: int in _nodes:
		var node: Node2D = _nodes[square]
		node.position = _center(square)
		node.scale = Piece.scale_for(_metrics["cell"])
		node.lift = 0.0


func _back(node: Node2D, square: int) -> void:
	if _reduced:
		node.position = _center(square)
		node.lift = 0.0
	else:
		_glide(_feedback_tween(node), node, _center(square), MOVE, node.lift)


## Sends the move, or asks first which piece a pawn becomes.
func _move(from: int, to: int, dragged: bool) -> void:
	var moves := Model.between(_legal, from, to)
	if dragged:
		var node: Node2D = _nodes[from]
		# Over the piece it takes, which stays until the server answers.
		_pieces.move_child(node, -1)
		node.position = _center(to)
		node.lift = 0.0
	if moves.size() == 1 and moves[0]["promotion"] == "":
		_send(moves[0], dragged)
		return
	moves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Model.PROMOTIONS.find(a["promotion"]) < Model.PROMOTIONS.find(b["promotion"]))
	_promoting = moves
	_dragged = dragged
	_redraw()


## A tap while choosing: one of the pieces sends the move, anywhere else gives it up.
func _choose_promotion(at: Vector2) -> void:
	var moves := _promoting
	_promoting = []
	for i in moves.size():
		if _choice_rect(i).has_point(at):
			_send(moves[i], _dragged)
			return
	if _dragged:
		_dragged = false
		_back(_nodes[moves[0]["from"]], moves[0]["from"])
	_selected = -1
	_redraw()


func _send(move: Dictionary, dragged: bool) -> void:
	_sent = move
	_dragged = dragged
	_selected = -1
	_emit_intent({"type": "move", "move": move["uci"]})
	_redraw()
