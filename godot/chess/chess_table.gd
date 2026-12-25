extends "res://shared/board_table.gd"
## The chess table, the same for both modes. It decides no rule: it draws view, events and legal moves, and sends one
## of those moves.

const Model := preload("res://chess/model.gd")
const Geometry := preload("res://shared/board_geometry.gd")
const Piece := preload("res://chess/piece.gd")

# Safe areas. WIDE: the board in the middle, what was taken at its left, the other player's slips and your sheet at its
# right. Upright, the height follows the canvas (_design_size).
const WIDE := {
	"size": Vector2(800, 510), "origin": Vector2(176, 27), "cell": 56.0, "rim": 0.3, # ten units over the frame
	"top": Vector2(24, 66), "top_step": Vector2(28, 50), "bottom": Vector2(24, 478), "bottom_step": Vector2(28, -50),
	"row": 5, "icon": 40.0, "name": Rect2(660, 24, 132, 34), "clock": Rect2(660, 66, 84, 32),
	"sheet": Rect2(656, 420, 140, 80),
}
const TALL := {
	"size": Vector2(380, 540), "cell": 46.5, "rim": 0.085, # 46.5 is 44 px at 360 wide
	"top_step": Vector2(15, 0), "bottom_step": Vector2(15, 0), "row": 15, "icon": 24.0, "off": Vector2(-16, 28),
	"name": Rect2(10, 8, 170, 30),
	"clock": Rect2(286, 8, 84, 30),
}
const LOST_MAX := 15
const TITLES := {"xadrez-relampago": "Relâmpago: 3 min + 2 s por jogada"}
const ENDS := {
	"mate": ["Xeque-mate", ""], "stalemate": ["Empate", "rei afogado"], "material": ["Empate", "material insuficiente"],
	"repetition": ["Empate", "posição repetida 3×"], "fifty": ["Empate", "regra dos 50 lances"],
}
const DRAG_START := 8.0
# Weight, never effects (hub42/a, "Motion"): the taken piece is lifted off first and laid on the table; the taker
# lands, starting a little later.
const MOVE := 0.42
const TAKE := 0.62
const TAKE_LEAD := 0.3

@onready var _board: Node2D = $Board
@onready var _underlay: Node2D = $Underlay
@onready var _piles: Node2D = $Piles
@onready var _pieces: Node2D = $Pieces
@onready var _overlay: Node2D = $Overlay

var _leaving: Array[Node2D] = [] # the captured piece on its way out
var _in_flight := {"w": 0, "b": 0}
var _motion: Tween
var _second := -1
var _selected := -1
var _press := {}
var _promoting: Array = [] # the promotions of the pawn being moved, while this person chooses
var _sent := {} # move waiting for the server
var _dragged := false # the sent piece already stands at its destination
var _busy := false # the last move is still being shown: offers and the ending wait for it
var _taken_square := -1 # where a move shown without motion took a piece, marked until the next update
var _rook: Array = [] # and the rook's two squares, when it castled
var _over_square := -1 # the offered square under a dragged piece


func _ready() -> void:
	Piece.load_art()
	_metrics = WIDE
	_overlay.z_index = 20 # over the pieces, which lie row by row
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
	return _board_design(WIDE, TALL)


func _set_visible_area(area: Rect2) -> void:
	_board.visible_area = area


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

	_board.place(_metrics["origin"], _metrics["cell"], _metrics["rim"])
	_flipped = _plays_black()
	var moving: bool = message["animate"] and not _reduced
	var duration := _sync_pieces(move if moving else {}, arrived)
	_busy = duration > 0.0
	_taken_square = -1 if moving or move.is_empty() else int(move["captured"])
	_rook = [] if moving or move.is_empty() else move["rook"]
	_redraw()
	if message["animate"] and not move.is_empty():
		_sound_move(move, 0.0 if duration == 0.0 or arrived else (TAKE_LEAD + MOVE if move["captured"] >= 0 else MOVE),
				duration)
	# A board nobody has moved on yet: each player is told which pieces are theirs.
	if fresh and _match_seat != null and [_view["white"], _view["black"]].has(_match_seat):
		_notify(_overlay, "Você joga de %s" % ("pretas" if _view["black"] == _match_seat else "brancas"))
	_settle_after(duration, _seq)


func _on_settled() -> void:
	_busy = false
	_redraw()


## The piece that gave mate.
func _end_piece() -> Node2D:
	if _view.is_empty() or _view["end"] != "mate" or _view["last"].is_empty():
		return null
	return _nodes.get(_view["last"][1])


func _decided_at() -> Vector2:
	return Vector2.INF if _view.is_empty() or _view["last"].is_empty() else _center(_view["last"][1])


func _end_reason() -> String:
	var end: String = _view.get("end", "")
	if end == "mate":
		return "Xeque-mate"
	if ENDS.has(end):
		return ENDS[end][1]
	if _result["reason"] == "timeout" and _winner_seat() < 0:
		return "Tempo esgotado, sem peças para dar mate"
	return super()


## The piece is heard where it lands, `landing` seconds from now.
func _sound_move(move: Dictionary, landing: float, duration: float) -> void:
	_sounds.play("capture" if move["captured"] >= 0 else "piece", landing)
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
	_board.place(_metrics["origin"], _metrics["cell"], _metrics["rim"])
	if _view.is_empty():
		return
	_flipped = _plays_black()
	_busy = false
	_dragged = false # a piece dropped and not yet answered is back on its square
	_sync_pieces({}, false)
	_redraw()
	_ending.place(_end_at())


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
		node.z_index = _depth(square)
		node.lift = 0.0

	if mover == null:
		return 0.0
	return _walk(mover, rook, move, arrived)


func _walk(mover: Node2D, rook: Node2D, move: Dictionary, arrived: bool) -> float:
	var duration := 0.0
	var lead := TAKE_LEAD if not _leaving.is_empty() else 0.0
	mover.z_index = 10
	_motion = create_tween().set_parallel()
	if not arrived:
		mover.position = _center(move["from"])
		_glide(_motion, mover, _center(move["to"]), MOVE, 0.0, lead)
		duration = lead + MOVE
	if rook != null:
		rook.position = _center(move["rook"][0])
		_motion.tween_property(rook, "position", _center(move["rook"][1]), MOVE).set_trans(Tween.TRANS_CUBIC)
		duration = maxf(duration, MOVE)
	for node in _leaving:
		var side := _side_of(node.piece)
		node.z_index = 9
		_motion.tween_property(node, "position", _pile_spot(side, maxi(0, _view["captured"][side].length() - 1)), TAKE) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_motion.tween_property(node, "scale", Piece.scale_for(_metrics["icon"]), TAKE)
		_motion.tween_method(node.hop.bind(0.0), 0.0, 1.0, TAKE)
		duration = maxf(duration, TAKE)
	_motion.chain().tween_callback(_land.bind(mover, move["to"], _view["board"][move["to"]]))
	return duration


func _land(mover: Node2D, square: int, becomes: String) -> void:
	for node in _leaving:
		node.queue_free()
	_leaving.clear()
	_in_flight = {"w": 0, "b": 0}
	mover.z_index = _depth(square)
	if becomes != "." and becomes != mover.piece:
		mover.piece = becomes
		# No pop on the move that ends the match: the paper takes the size it finds as the piece's own.
		if not _turn_seats.is_empty():
			var rest := mover.scale
			mover.scale = rest * 1.25
			_feedback_tween(mover).tween_property(mover, "scale", rest, 0.18)
	_redraw()


## A piece on its way: it rises in one arc and comes down on arrival. `from` is how high it starts.
func _glide(tween: Tween, node: Node2D, to: Vector2, seconds: float, from: float, wait := 0.0) -> void:
	tween.tween_property(node, "position", to, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT) \
			.set_delay(wait)
	tween.parallel().tween_method(node.hop.bind(from), 0.0, 1.0, seconds).set_delay(wait)


## The nearer row lies over the farther one.
func _depth(square: int) -> int:
	return 1 + Geometry.cell(square, _flipped).y


# --- drawing ------------------------------------------------------------------

func _redraw() -> void:
	_underlay.queue_redraw()
	_piles.queue_redraw()
	_overlay.queue_redraw()


func _square_rect(square: int, inset: float) -> Rect2:
	var cell: float = _metrics["cell"]
	return Rect2(_center(square) - Vector2.ONE * cell / 2.0, Vector2.ONE * cell).grow(-cell * inset)


## The squares the chosen piece may go to.
func _offered() -> Array:
	return Model.targets(_legal, _selected) if _selected >= 0 and _can_act() else []


func _draw_underlay() -> void:
	if _view.is_empty():
		return
	_draw_slips()
	var cell: float = _metrics["cell"]
	for square: int in _view["last"] + _rook:
		_ring(_underlay, _center(square), LAST)
	var check: int = _view["check"]
	if check >= 0:
		_underlay.draw_rect(_square_rect(check, 0.0), Color(Wood.BRICK, 0.55))
		_ring(_underlay, _center(check), Wood.BRICK, 1.4)
	if _view["end"] == "stalemate":
		var stuck := _stalemated_king()
		if stuck >= 0:
			_ring(_underlay, _center(stuck), Wood.CHOICE, 1.6)
	if _taken_square >= 0:
		_cross_out(_underlay, _center(_taken_square))
	# A move sent and not yet answered keeps its square and where it goes.
	if not _sent.is_empty():
		_ring(_underlay, _center(_sent["from"]), Wood.CHOICE)
		if not _dragged:
			_dashed_ring(_underlay, _center(_sent["to"]))
	if _busy:
		return
	if _selected >= 0 and _can_act():
		_ring(_underlay, _center(_selected), Wood.CHOICE)
	if _over_square >= 0:
		_underlay.draw_rect(_square_rect(_over_square, 0.0), Color(Wood.CHOICE, 0.45))
	for square: int in _offered():
		# En passant lands on an empty square and takes all the same.
		var takes: bool = _view["board"][square] != "." or _takes_in_passing(_selected, square)
		if takes:
			_ring(_underlay, _center(square), Wood.CHOICE, 1.4)
		else:
			_underlay.draw_circle(_center(square), cell * DOT, Wood.CHOICE, true, -1.0, true)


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


func _draw_slips() -> void:
	var colour := "p" if _bottom_side() == "w" else "P"
	_draw_seats(_underlay, _clock_said, func(at: Vector2) -> void:
		Piece.draw_piece(_underlay, at + Vector2(0, 3), 26.0, colour),
		"Xeque" if _view["check"] >= 0 and not _busy else TITLES.get(_view["mode"], ""))


func _draw_piles() -> void:
	if _view.is_empty():
		return
	for side: String in ["w", "b"]:
		var lost: String = _view["captured"][side]
		var sorted := _far_first(side, maxi(0, mini(lost.length(), LOST_MAX) - _in_flight[side]))
		for i: int in sorted:
			Piece.draw_shade(_piles, _pile_spot(side, i), _metrics["icon"], lost[i])
		for i: int in sorted:
			Piece.draw_body(_piles, _pile_spot(side, i), _metrics["icon"], lost[i])


## The mark of the checked king, over the pieces, and the choice of a promotion.
func _draw_overlay() -> void:
	if _view.is_empty():
		return
	var cell: float = _metrics["cell"]
	_draw_notice(_overlay, _metrics["origin"] + Vector2.ONE * cell * 4.0)
	var check: int = _view["check"]
	if check >= 0:
		var badge := _center(check) + Vector2(0.33, -0.33) * cell
		_overlay.draw_circle(badge, cell * 0.19, Wood.PAPER, true, -1.0, true)
		_overlay.draw_circle(badge, cell * 0.155, Wood.BRICK, true, -1.0, true)
		_text(_overlay, badge, "!", cell * 0.3, Wood.PAPER)
	if _promoting.is_empty():
		return
	var panel := _choice_rect(0).merge(_choice_rect(3)).grow_individual(12, 36, 12, 14)
	Wood.slip(_overlay, panel, -0.01)
	_text(_overlay, Vector2(panel.get_center().x, panel.position.y + 18), "Promover para", 17, Wood.INK)
	# Light pieces on the violet block, dark ones on the tan: pale on pale cannot be told apart.
	var white := _bottom_side() == "w"
	for i in _promoting.size():
		var face := Wood.block(_overlay, _choice_rect(i), "violet" if white else "tan")
		var which: String = _promoting[i]["promotion"]
		Piece.draw_piece(_overlay, face.get_center() + Vector2(0, face.size.y * 0.12), face.size.x * 0.66,
				which.to_upper() if white else which)


## The buttons of the promotion choice, side by side over the middle of the board.
func _choice_rect(index: int) -> Rect2:
	var side := 60.0
	var gap := 8.0
	var centre: Vector2 = _metrics["origin"] + Vector2.ONE * _metrics["cell"] * 4.0
	var left := centre.x - (side * 4.0 + gap * 3.0) / 2.0
	return Rect2(Vector2(left + index * (side + gap), centre.y - side / 2.0), Vector2.ONE * side)


# --- keyboard -----------------------------------------------------------------

## The pieces that can move, then the squares of the one chosen (castling is the king's square two over); while a
## pawn is promoted, the four pieces.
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
	_drop_press()
	if id is String:
		_choose_promotion(_choice_rect(id.to_int()).get_center())
	elif _selected < 0:
		_selected = id
		_redraw()
	else:
		_move(_selected, id, false)


func _key_give_up() -> void:
	_drop_press()
	if not _promoting.is_empty():
		_choose_promotion(Vector2(-1000, -1000)) # outside the four pieces: the move is given up
		return
	_selected = -1
	_redraw()


## A finger's press does not outlive a change made by key: released, it would act on a choice no longer there.
func _drop_press() -> void:
	if _press.is_empty():
		return
	var square: int = _press["square"]
	_press = {}
	_over_square = -1
	var node: Node2D = _nodes[square]
	node.position = _center(square)
	node.z_index = _depth(square)
	node.lift = 0.0
	_underlay.queue_redraw()


func _key_words() -> String:
	return "" if _selected < 0 else "Enter confirma, Esc desiste"


## The keys only reach what is offered, so a check is why they pass the other pieces by.
func _key_reason() -> String:
	return "Seu rei está em xeque" if _can_act() and _view["check"] >= 0 else ""


func _notice_canvas() -> CanvasItem:
	return _overlay


# --- input --------------------------------------------------------------------

func _press_at(at: Vector2) -> void:
	if not _press.is_empty():
		_press = {}
		_refresh(false)
	if _holding():
		_too_early(at)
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
	elif _selected >= 0 and square >= 0:
		_refused_square()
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
	node.z_index = 10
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
		node.z_index = _depth(square)
		var target := Geometry.square_at(at, _flipped, _metrics["origin"], _metrics["cell"])
		if not canceled and target >= 0 and _offered().has(target):
			_move(square, target, true)
		else:
			if not canceled and target >= 0 and target != square:
				_refused_square()
			_back(node, square)
	elif not canceled and press["chosen"]:
		_selected = -1 # a second tap on the piece drops the choice
		_redraw()


## The chosen piece may not go there: in check, the reason is said.
func _refused_square() -> void:
	if _view["check"] < 0:
		return
	_sounds.play("refused")
	_notify(_overlay, "Seu rei está em xeque")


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
		node.z_index = _depth(to)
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
