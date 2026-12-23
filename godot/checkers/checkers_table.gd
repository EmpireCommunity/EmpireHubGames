extends "res://shared/game_table.gd"
## The checkers table, the same for the three modes. It decides no rule: it draws view, events and legal paths,
## and sends one of those paths.

const Model := preload("res://checkers/model.gd")
const PathChoice := preload("res://checkers/path_choice.gd")
const Geometry := preload("res://checkers/geometry.gd")
const Piece := preload("res://checkers/piece.gd")

# Safe areas (ux.md, prototype mesa-damas). Piles: the first captured disc and the step to the next.
const WIDE := {
	"size": Vector2(800, 510), "origin": Vector2(164.8, 19.8), "cell": 58.8, "radius": 12.0,
	"top": Vector2(61, 58), "top_step": Vector2(0, 14), "bottom": Vector2(739, 470), "bottom_step": Vector2(0, -14),
}
const TALL := {
	"size": Vector2(380, 500), "origin": Vector2(16.4, 76), "cell": 43.4, "radius": 12.0,
	"top": Vector2(27, 29), "top_step": Vector2(18, 0), "bottom": Vector2(27, 474), "bottom_step": Vector2(18, 0),
}
const PIECES_PER_SIDE := 12
const DRAG_START := 8.0
const MOVE := 0.22 # one step of the path
const PATH_MAX := 0.9 # a long capture shortens its steps
const CAPTURE := 0.3

@onready var _board: Node2D = $Board
@onready var _underlay: Node2D = $Underlay
@onready var _pieces: Node2D = $Pieces
@onready var _overlay: Node2D = $Overlay

var _metrics: Dictionary = WIDE
var _view := {}
var _flipped := false
var _nodes := {} # square -> Piece
var _leaving: Array[Node2D] = [] # captured pieces on their way out
var _in_flight := {"w": 0, "b": 0}
var _motion: Tween
var _prefix: Array = [] # empty: no piece chosen
var _press := {}
var _sent: Array = [] # path waiting for the server
var _dragged := false # the sent piece already stands at its destination


func _ready() -> void:
	_underlay.draw.connect(_draw_underlay)
	_overlay.draw.connect(_draw_overlay)
	super()


func _design_size() -> Vector2:
	_metrics = WIDE if _wide else TALL
	return _metrics["size"]


func _set_visible_area(area: Rect2) -> void:
	_board.visible_area = area


func _cancel_input() -> void:
	_press = {}
	_auto_select()


func _accepts_input() -> bool:
	return not _view.is_empty()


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
	_seq = message["seq"]
	_view = view
	_legal = secret.get("legal", [])
	_pending = false
	_sent = []
	_dragged = false
	_press = {}
	_settle_round += 1

	var moving: bool = message["animate"] and not _reduced
	_board.place(_metrics["origin"], _metrics["cell"])
	_flipped = _your_seat != null and _view["black"] == _your_seat
	var duration := _sync_pieces(move if moving else {}, arrived)
	_auto_select()
	_redraw()
	if message["animate"] and not move.is_empty():
		_sounds.play("tile" if move["captured"].is_empty() else "capture", duration)
		if crowned:
			_sounds.play("points", duration + 0.1)
	_settle_after(duration, _seq)


## Whether this move turns a man into a king, seen on the board still shown.
func _crowns(move: Dictionary, board: String) -> bool:
	if move.is_empty() or _view.is_empty():
		return false
	var was: String = _view["board"][move["path"][0]]
	return was in ["w", "b"] and board[move["path"][-1]] == was.to_upper()


func _refresh(_animate: bool) -> void:
	if not is_node_ready():
		return
	_board.place(_metrics["origin"], _metrics["cell"])
	if _view.is_empty():
		return
	_flipped = _your_seat != null and _view["black"] == _your_seat
	_sync_pieces({}, false)
	_auto_select()
	_redraw()


func _on_table_changed() -> void:
	_redraw()


func _on_rejected() -> void:
	var path := _sent
	_sent = []
	_dragged = false
	_auto_select()
	_redraw()
	if path.is_empty() or not _nodes.has(path[0]):
		return
	var node: Node2D = _nodes[path[0]]
	var rest := _center(path[0])
	if _reduced:
		node.position = rest
		return
	_feedback_tween(node).tween_property(node, "position", rest, MOVE)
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
			_motion.tween_property(mover, "position", _center(path[i]), step).set_trans(Tween.TRANS_SINE)
			duration += step
	if not _leaving.is_empty():
		var taken := {"w": PIECES_PER_SIDE, "b": PIECES_PER_SIDE}
		for piece: String in _view["board"]:
			if piece != ".":
				taken[piece.to_lower()] -= 1
		var placed := {"w": 0, "b": 0}
		for i in _leaving.size():
			var node := _leaving[i]
			var side: String = node.side
			var index: int = taken[side] - _in_flight[side] + placed[side]
			placed[side] += 1
			var tweener := _motion if i == 0 else _motion.parallel()
			tweener.tween_property(node, "position", _pile_spot(side, index), CAPTURE)
			_motion.parallel().tween_property(node, "scale", Piece.scale_for(_metrics["radius"] / 0.34), CAPTURE)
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


# --- choosing -----------------------------------------------------------------

## With a single piece able to move there is nothing to choose: its squares show at once.
func _auto_select() -> void:
	var starts := PathChoice.starts(_legal) if _can_act() else []
	_prefix = [starts[0]] if starts.size() == 1 else []


func _redraw() -> void:
	var starts := PathChoice.starts(_legal) if _can_act() else []
	for square: int in _nodes:
		var node: Node2D = _nodes[square]
		node.set_look(node.side, node.king, Palette.TURN if starts.has(square) else Color.TRANSPARENT)
	_underlay.queue_redraw()
	_overlay.queue_redraw()


func _square_rect(square: int, inset: float) -> Rect2:
	var cell: float = _metrics["cell"]
	return Rect2(_center(square) - Vector2.ONE * cell / 2.0, Vector2.ONE * cell).grow(-cell * inset)


func _draw_underlay() -> void:
	if _view.is_empty():
		return
	for square: int in ([_view["last"][0], _view["last"][-1]] if not _view["last"].is_empty() else []):
		_underlay.draw_rect(_square_rect(square, 0.04), Palette.LAST, false, _metrics["cell"] * 0.065)

	var taken := {"w": PIECES_PER_SIDE, "b": PIECES_PER_SIDE}
	for piece: String in _view["board"]:
		if piece != ".":
			taken[piece.to_lower()] -= 1
	for side: String in ["w", "b"]:
		var shown: int = maxi(0, taken[side] - _in_flight[side])
		for i in shown:
			Piece.draw_disc(_underlay, _pile_spot(side, i), _metrics["radius"], side)
		if shown > 0:
			var last := _pile_spot(side, shown - 1)
			var beside := Vector2(28, 0)
			if _wide:
				beside = Vector2(0, 32 if side == _bottom_side() else -32)
			_text(_underlay, last + beside, str(shown), 18.0, Palette.TEXT)

	if _prefix.is_empty():
		return
	_underlay.draw_rect(_square_rect(_prefix[0], 0.0), Color(Palette.TURN, 0.3))
	var offered := PathChoice.options(_legal, _prefix)
	var way: Array = offered["way"]
	for i in range(1, _prefix.size()):
		_underlay.draw_rect(_square_rect(_prefix[i], 0.06), Color(Palette.TURN, 0.45))
	for square: int in way.slice(_prefix.size()) + offered["forks"]:
		_dashed(_underlay, _square_rect(square, 0.06), 0.22)


## The squares of a multiple capture carry their order along the path.
func _draw_overlay() -> void:
	if _prefix.is_empty():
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


# --- input --------------------------------------------------------------------

func _press_at(at: Vector2) -> void:
	if not _press.is_empty():
		_press = {}
		_refresh(false)
	if not _can_act():
		return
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
	if _nodes.has(square) and _nodes[square].side == mine and not _reduced:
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
		else:
			_feedback_tween(node).tween_property(node, "position", _center(square), MOVE)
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
		_nodes[path[0]].position = _center(path[-1])
	_emit_intent({"type": "move", "path": path})
	_auto_select()
	_redraw()
