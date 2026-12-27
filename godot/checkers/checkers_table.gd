extends "res://shared/board_table.gd"
## The checkers table, the same for the three modes. It decides no rule: it draws view, events and legal paths,
## and sends one of those paths.

const Model := preload("res://checkers/model.gd")
const Geometry := preload("res://shared/board_geometry.gd")
const PathChoice := preload("res://checkers/path_choice.gd")
const Piece := preload("res://checkers/piece.gd")

# Safe areas, as the chess ones: the board in the middle, what was taken at its left in rows of four, the other
# player's slips and your sheet at its right. Upright, the height follows the canvas.
const WIDE := {
	"size": Vector2(800, 510), "origin": Vector2(176, 27), "cell": 56.0, "rim": 0.3, # ten units over the frame
	"top": Vector2(24, 56), "top_step": Vector2(36, 40), "bottom": Vector2(24, 478), "bottom_step": Vector2(36, -40),
	"row": 4, "icon": 40.0, "name": Rect2(660, 24, 132, 34), "clock": Rect2(660, 66, 84, 32),
	"sheet": Rect2(656, 420, 140, 80),
}
const TALL := {
	"size": Vector2(380, 540), "cell": 46.5, "rim": 0.085, # 46.5 is 44 px at 360 wide
	"top_step": Vector2(30, 0), "bottom_step": Vector2(30, 0), "row": 12, "icon": 32.0, "off": Vector2(-25, 27), "name": Rect2(10, 8, 170, 30),
	"clock": Rect2(286, 8, 84, 30),
}
const PIECES_PER_SIDE := 12
# What sets a mode apart, said on your sheet; brasileira is the plain game.
const TITLES := {
	"relampago": "Relâmpago: quem zerar o tempo perde", "perde-ganha": "Perde-ganha: quem ficar sem peças vence",
}
# Why the rules called a draw.
const DRAWS := {
	"repetition": "posição repetida", "king_moves": "15 jogadas só de damas",
	"material": "sem captura nem nova dama", "endgame": "limite de jogadas no final",
}
const DRAG_START := 8.0
# Weight, never effects (hub42/a, "Motion"): a taken piece is lifted off first and laid on the table; the taker
# lands, starting a little later.
const MOVE := 0.42 # one step of the path
const PATH_MAX := 1.2 # a long capture shortens its steps
const TAKE := 0.62
const TAKE_LEAD := 0.3

@onready var _board: Node2D = $Board
@onready var _underlay: Node2D = $Underlay
@onready var _piles: Node2D = $Piles
@onready var _pieces: Node2D = $Pieces
@onready var _overlay: Node2D = $Overlay

var _leaving: Array[Node2D] = [] # captured pieces on their way out
var _in_flight := {"w": 0, "b": 0}
var _motion: Tween
var _second := -1
var _prefix: Array = [] # empty: no piece chosen
var _press := {}
var _sent: Array = [] # path waiting for the server
var _dragged := false # the sent piece already stands at its destination
var _busy := false # the last move is still being shown: offers and the ending wait for it
var _draw_reason := ""
var _taken_squares: Array = [] # what a move shown without motion took, marked until the next update
var _landings: Array = [] # and the squares it came down on between its two ends
var _over_square := -1 # the square under a dragged piece, when a drop there plays or narrows


func _ready() -> void:
	Piece.load_art()
	_metrics = WIDE
	_overlay.z_index = 20 # over the pieces, which lie row by row
	_underlay.draw.connect(_draw_underlay)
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


## The other player's slips and your sheet.
func _draw_slips() -> void:
	var far := "b" if _bottom_side() == "w" else "w"
	_draw_seats(_underlay, _note_of, func(at: Vector2) -> void:
		Piece.draw_body(_underlay, at, 26.0, far, false), TITLES.get(_view["mode"], ""))


## What counts for a seat: its clock in Relâmpago, the pieces it still has to lose in Perde-ganha.
func _note_of(seat: int) -> Array:
	if _view["mode"] == "relampago":
		return _clock_said(seat)
	if _view["mode"] != "perde-ganha":
		return []
	var left: int = PIECES_PER_SIDE - _taken()["w" if _view["white"] == seat else "b"]
	return ["%s %d" % ["falta" if left == 1 else "faltam", left], false]


func _decided_at() -> Vector2:
	return Vector2.INF if _view.is_empty() or _view["last"].is_empty() else _center(_view["last"][-1])


## How it ended, under the words of who won, or why nobody did.
func _end_reason() -> String:
	if _winner_seat() < 0:
		return DRAWS.get(_draw_reason, super())
	if _result["reason"] == "normal" and not _view.is_empty():
		return "Fim das peças" if _taken().values().has(PIECES_PER_SIDE) else "Sem jogada"
	return super()


func _design_size() -> Vector2:
	return _board_design(WIDE, TALL)


func _set_visible_area(area: Rect2) -> void:
	_board.visible_area = area


func _cancel_input() -> void:
	_press = {}
	_over_square = -1
	_auto_select()


func _accepts_input() -> bool:
	return not _view.is_empty()


## The pieces this person chose; they change at once, in the middle of a match too.
func apply_settings(message: Dictionary) -> void:
	super(message)
	var greeted := not _notice.is_empty() and _notice == _greeting()
	if Piece.use(message.get("pieces", {}).get("checkers", "")):
		if greeted:
			_notice = _greeting()
		for node: Node2D in _pieces.get_children():
			node.redraw()
		_redraw()


## What a player of the match is told on a board nobody has moved on yet.
func _greeting() -> String:
	var black: bool = not _view.is_empty() and _view["black"] == _match_seat
	return "Você joga de %s" % (Piece.dark_word() if black else "brancas")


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
	_over_square = -1
	_settle_round += 1

	var moving: bool = message["animate"] and not _reduced
	_board.place(_metrics["origin"], _metrics["cell"], _metrics["rim"])
	_flipped = _match_seat != null and _view["black"] == _match_seat
	var duration := _sync_pieces(move if moving else {}, arrived)
	_busy = duration > 0.0
	_taken_squares = [] if moving or move.is_empty() else move["captured"]
	_landings = [] if moving or move.is_empty() else move["path"].slice(1, -1)
	_auto_select()
	_redraw()
	if message["animate"] and not move.is_empty():
		_sound_move(move, duration, arrived, crowned)
	# A board nobody has moved on yet: each player is told which pieces are theirs.
	if fresh and _match_seat != null and [_view["white"], _view["black"]].has(_match_seat):
		_notify(_overlay, _greeting())
	_settle_after(duration, _seq)


func _on_settled() -> void:
	_busy = false
	_redraw()


func _end_piece() -> Node2D:
	if _view.is_empty() or _view["last"].is_empty() or _result.get("reason") != "normal":
		return null
	return _nodes.get(_view["last"][-1])


## Each taken piece is heard as the jump over it lands, the mover where it stops.
func _sound_move(move: Dictionary, duration: float, arrived: bool, crowned: bool) -> void:
	var steps: int = move["path"].size() - 1
	var step := minf(MOVE, PATH_MAX / steps)
	var lead := 0.0 if arrived or move["captured"].is_empty() else TAKE_LEAD
	var moving := duration > 0.0 and not arrived
	_sounds.play("man_move", lead + steps * step if moving else 0.0)
	for i in move["captured"].size():
		var landing := lead + mini(i + 1, steps) * step if moving else 0.0
		_sounds.play("man_take" if i == 0 else "man_chain", landing if duration > 0.0 else 0.0)
	# The move that ends the match leaves the end to speak alone.
	if crowned and not _turn_seats.is_empty():
		_sounds.play("crown", duration + 0.05)


## Whether this move turns a man into a king, seen on the board still shown.
func _crowns(move: Dictionary, board: String) -> bool:
	if move.is_empty() or _view.is_empty():
		return false
	var was: String = _view["board"][move["path"][0]]
	return was in ["w", "b"] and board[move["path"][-1]] == was.to_upper()


func _refresh(_animate: bool) -> void:
	if not is_node_ready():
		return
	_board.place(_metrics["origin"], _metrics["cell"], _metrics["rim"])
	if _view.is_empty():
		return
	_flipped = _match_seat != null and _view["black"] == _match_seat
	_busy = false
	_dragged = false # a piece dropped and not yet answered is back on its square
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
		node.z_index = _depth(square)
		node.lift = 0.0

	if mover == null:
		return 0.0
	return _walk(mover, move["path"], arrived, board[move["path"][-1]])


func _walk(mover: Node2D, path: Array, arrived: bool, becomes: String) -> float:
	var steps := path.size() - 1
	var step := minf(MOVE, PATH_MAX / steps)
	var lead := TAKE_LEAD if not _leaving.is_empty() and not arrived else 0.0
	var duration := 0.0
	mover.z_index = 10
	_motion = create_tween().set_parallel()
	if not arrived:
		mover.position = _center(path[0])
		for i in range(1, path.size()):
			var wait := lead + (i - 1) * step
			_motion.tween_property(mover, "position", _center(path[i]), step).from(_center(path[i - 1])) \
					.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_delay(wait)
			_motion.tween_method(mover.hop.bind(0.0), 0.0, 1.0, step).set_delay(wait)
		duration = lead + steps * step
	var taken := _taken()
	var placed := {"w": 0, "b": 0}
	for i in _leaving.size():
		var node := _leaving[i]
		var side: String = node.side
		var index: int = taken[side] - _in_flight[side] + placed[side]
		placed[side] += 1
		node.z_index = 9
		# Each leaves as the mover comes to jump it.
		var wait := mini(i, steps - 1) * step
		_motion.tween_property(node, "position", _pile_spot(side, index), TAKE).set_trans(Tween.TRANS_CUBIC) \
				.set_ease(Tween.EASE_IN_OUT).set_delay(wait)
		_motion.tween_property(node, "scale", Piece.scale_for(_metrics["icon"]), TAKE).set_delay(wait)
		_motion.tween_method(node.hop.bind(0.0), 0.0, 1.0, TAKE).set_delay(wait)
		duration = maxf(duration, wait + TAKE)
	_motion.chain().tween_callback(_land.bind(mover, path[-1], becomes))
	return duration


func _land(mover: Node2D, square: int, becomes: String) -> void:
	for node in _leaving:
		node.queue_free()
	_leaving.clear()
	_in_flight = {"w": 0, "b": 0}
	mover.z_index = _depth(square)
	var crowned: bool = becomes == becomes.to_upper() and not mover.king
	mover.set_look(mover.side, becomes == becomes.to_upper())
	# No pop on the move that ends the match: the paper takes the size it finds as the piece's own.
	if crowned and not _turn_seats.is_empty():
		var rest := mover.scale
		mover.scale = rest * 1.25
		_feedback_tween(mover).tween_property(mover, "scale", rest, 0.18)
	_redraw()


## The nearer row lies over the farther one.
func _depth(square: int) -> int:
	return 1 + Geometry.cell(square, _flipped).y


## A piece on its way: it rises and comes down on arrival. `from` is how high it starts.
func _glide(tween: Tween, node: Node2D, to: Vector2, seconds: float, from: float) -> void:
	tween.tween_property(node, "position", to, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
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


# --- choosing -----------------------------------------------------------------

## With a single piece able to move there is nothing to choose: its squares show at once.
func _auto_select() -> void:
	var starts := PathChoice.starts(_legal) if _can_act() else []
	_prefix = [starts[0]] if starts.size() == 1 else []


func _redraw() -> void:
	_underlay.queue_redraw()
	_piles.queue_redraw()
	_overlay.queue_redraw()


func _draw_underlay() -> void:
	if _view.is_empty():
		return
	_draw_slips()
	if not _view["last"].is_empty():
		for square: int in [_view["last"][0], _view["last"][-1]]:
			_ring(_underlay, _center(square), LAST)
	for square: int in _landings:
		_underlay.draw_circle(_center(square), float(_metrics["cell"]) * DOT, LAST, true, -1.0, true)
	for square: int in _taken_squares:
		_cross_out(_underlay, _center(square))
	# A move sent and not yet answered keeps its square and where it goes.
	if not _sent.is_empty():
		_ring(_underlay, _center(_sent[0]), Wood.CHOICE)
		if not _dragged:
			_dashed_ring(_underlay, _center(_sent[-1]))
	if _busy or not _can_act():
		return
	# The pieces that can move are ringed only when some cannot: a whole side is not outlined.
	var starts := PathChoice.starts(_legal)
	var mine := "b" if _plays_black() else "w"
	var own: int = _view["board"].count(mine) + _view["board"].count(mine.to_upper())
	if starts.size() < own:
		for square: int in starts:
			_ring(_underlay, _center(square), Wood.CHOICE)
	if _prefix.is_empty():
		return
	_ring(_underlay, _center(_prefix[0]), Wood.CHOICE, 1.6)
	var offered := PathChoice.options(_legal, _prefix)
	var way: Array = offered["way"]
	for i in range(1, _prefix.size()):
		_ring(_underlay, _center(_prefix[i]), Wood.CHOICE)
	if _over_square >= 0:
		var cell: float = _metrics["cell"]
		_underlay.draw_rect(Rect2(_center(_over_square) - Vector2.ONE * cell / 2.0, Vector2.ONE * cell),
				Color(Wood.CHOICE, 0.45))
	for square: int in way.slice(_prefix.size()) + offered["forks"]:
		_underlay.draw_circle(_center(square), float(_metrics["cell"]) * DOT, Wood.CHOICE, true, -1.0, true)


func _plays_black() -> bool:
	return _match_seat != null and _view["black"] == _match_seat


func _draw_piles() -> void:
	if _view.is_empty():
		return
	for side: String in ["w", "b"]:
		var sorted := _far_first(side, _resting(side))
		for i: int in sorted:
			Piece.draw_shade(_piles, _pile_spot(side, i), _metrics["icon"], false)
		for i: int in sorted:
			Piece.draw_body(_piles, _pile_spot(side, i), _metrics["icon"], side, false)


## The squares of a multiple capture carry their order along the path.
func _draw_overlay() -> void:
	if _view.is_empty():
		return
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
		var said := " e ".join(numbers[square])
		var wide := maxf(cell * 0.46, _text_width(said, cell * 0.34) + 8.0)
		_chip(_overlay, Rect2(at - Vector2(wide / 2.0, cell * 0.23), Vector2(wide, cell * 0.46)))
		_text(_overlay, at, said, cell * 0.34, Wood.INK)


# --- keyboard -----------------------------------------------------------------

## The pieces that can move; with one chosen, the next square of its way, one step at a time, or the squares that
## tell its paths apart.
func _key_targets() -> Array:
	if not _can_act() or _busy:
		return []
	var squares := PathChoice.starts(_legal)
	if not _prefix.is_empty():
		var offered := PathChoice.options(_legal, _prefix)
		var way: Array = offered["way"]
		squares = [way[_prefix.size()]] if way.size() > _prefix.size() else offered["forks"]
	var cell: float = _metrics["cell"]
	return squares.map(func(square: int) -> Dictionary:
		return {"id": square, "rect": Rect2(_center(square) - Vector2.ONE * cell / 2.0, Vector2.ONE * cell)})


func _key_choose(square: Variant) -> void:
	_drop_press()
	var next: Array = _prefix + [square]
	if not _prefix.is_empty():
		var left := PathChoice.matching(_legal, next)
		if left.size() == 1 and left[0].size() == next.size():
			_send(left[0], false)
			return
	_prefix = next
	_redraw()


func _key_give_up() -> void:
	_drop_press()
	_auto_select()
	_redraw()


## A finger's press does not outlive a change made by key: released, it would act on a choice no longer there, and
## move another piece.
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
	return "" if _prefix.is_empty() else "Enter confirma, Esc desiste"


## The keys only reach what is offered, so a capture to make is why they pass the other pieces by: said to them as a
## refused tap says it.
func _key_reason() -> String:
	return _must_capture() if _can_act() and PathChoice.captures(_legal, _view["board"]) else ""


func _notice_canvas() -> CanvasItem:
	return _overlay


# --- input --------------------------------------------------------------------

func _press_at(at: Vector2) -> void:
	if not _press.is_empty():
		_press = {}
		_over_square = -1
		_refresh(false)
	if _holding():
		_too_early(at)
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
			_notify(_overlay, _must_capture())
		if not _reduced:
			_shake(_nodes[square], _center(square), 0.0)
	elif not _prefix.is_empty() and square >= 0:
		_refused_square()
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
	node.z_index = 10
	node.lift = 1.0
	# The finger hides the piece: the square it would go to lights up, as in chess.
	var under := Geometry.square_at(at, _flipped, _metrics["origin"], _metrics["cell"])
	var choice := PathChoice.drop(_legal, _prefix, under)
	var plays: bool = choice.has("move") or (choice.has("prefix") and choice["prefix"] != _prefix)
	var over := under if plays else -1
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
		if not canceled and target >= 0:
			var choice := PathChoice.drop(_legal, _prefix, target)
			# Read before _choose, which moves _prefix on at a fork. A square on the way only, as the first of two
			# landings, leaves the choice where it was.
			var stays: bool = choice.is_empty() or choice.get("prefix") == _prefix
			if _choose(choice, true):
				return
			if stays and target != square:
				_refused_square()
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


## The chosen piece may not go there: with a capture to make, the reason is said.
func _refused_square() -> void:
	if not PathChoice.captures(_legal, _view["board"]):
		return
	_sounds.play("refused")
	_notify(_overlay, _must_capture())


## Only the largest captures are offered, one piece a step: a piece that takes fewer is refused too, so say how many.
func _must_capture() -> String:
	var most: int = _legal.map(func(path: Array) -> int: return path.size() - 1).max()
	return "Você precisa capturar" if most < 2 else "Capturar %d peças é obrigatório" % most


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
		node.z_index = _depth(path[-1])
		if _reduced:
			node.lift = 0.0
		else:
			_feedback_tween(node).tween_property(node, "lift", 0.0, 0.12)
	_emit_intent({"type": "move", "path": path})
	_auto_select()
	_redraw()
