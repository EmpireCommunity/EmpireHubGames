extends Node2D
## Cena mínima de Jogo da Velha (template). Não decide regras: apenas desenha e envia intent.

const BridgeScript := preload("res://bridge/bridge.gd")
const Model := preload("res://model.gd")

const BG := Color("#e8ecf1")
const BOARD_BG := Color("#f8f9fc")
const GRID := Color("#2a3142")
const COLOR_X := Color("#3d2c7a")
const COLOR_O := Color("#a3231b")
const WIN_TINT := Color("#e2dcf8")
const FOCUS_DARK := Color("#14101c")
const FOCUS_LIGHT := Color("#ffffff")
const TEXT_COLOR := Color("#1b2230")

var _bridge: Node
var _seq := 0
var _your_seat: Variant = null
var _seats: Array = []
var _turn_seats: Array = []
var _view := {}
var _legal: Array[int] = []
var _pending := false
var _reduced := false
var _result := {}
var _status := "Aguardando partida"
var _focus_index := -1
var _show_focus := false
var _board_rect := Rect2()
var _cell_size := 100.0
var _shake := 0.0
var _tween: Tween


func _ready() -> void:
	# The canvas is in physical pixels: without this a phone shows everything at a third of the size.
	get_window().content_scale_factor = maxf(1.0, DisplayServer.screen_get_scale())
	_bridge = BridgeScript.new()
	add_child(_bridge)
	_bridge.received.connect(_on_message)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_bridge.start()


func _layout() -> void:
	var vp := get_viewport_rect().size
	# 64 px above the board belong to the status line, so it never covers the board.
	var board_size := clampf(minf(vp.x - 32.0, vp.y - 80.0), 96.0, 420.0)
	_cell_size = board_size / 3.0
	var origin := Vector2((vp.x - board_size) * 0.5, maxf(64.0, (vp.y - board_size) * 0.5))
	_board_rect = Rect2(origin, Vector2(board_size, board_size))
	queue_redraw()


func _on_message(msg: Dictionary) -> void:
	match msg.get("type"):
		"table":
			_your_seat = msg["yourSeat"]
			_seats = msg["seats"]
			_turn_seats = msg["turnSeats"]
			_update_status()
			queue_redraw()
		"update":
			apply_update(msg)
		"rejected":
			if int(msg.get("seq", -1)) == _seq:
				_pending = false
				_status = "Jogada recusada"
				_trigger_shake()
				queue_redraw()
		"result":
			_result = msg["result"]
			_legal.clear()
			_pending = false
			_update_status()
			queue_redraw()
		"settings":
			_reduced = bool(msg.get("reducedMotion", false))
			queue_redraw()


func apply_update(msg: Dictionary) -> void:
	var parsed := Model.parse_view(msg["view"])
	if parsed.is_empty():
		if _bridge != null:
			_bridge.send_error("Estado inválido recebido")
		return
	_seq = int(msg["seq"])
	_view = parsed
	_legal = Model.parse_legal(msg["secret"])
	_pending = false
	_result = {}
	if _legal.is_empty():
		_focus_index = -1
	elif _focus_index < 0 or _focus_index >= _legal.size():
		_focus_index = 0
	_update_status()
	queue_redraw()
	if bool(msg["animate"]) and not _reduced:
		if _tween:
			_tween.kill()
		_tween = create_tween()
		_tween.tween_interval(0.18)
		_tween.tween_callback(func() -> void:
			if _bridge != null:
				_bridge.send_animated(_seq))
	elif _bridge != null:
		_bridge.send_animated(_seq)


func _can_act() -> bool:
	return _result.is_empty() and not _pending and _your_seat != null and not _legal.is_empty()


func _trigger_shake() -> void:
	if _reduced:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(v: float) -> void:
		_shake = sin(v * PI * 4.0) * 6.0 * (1.0 - v)
		queue_redraw(), 0.0, 1.0, 0.16)
	_tween.tween_callback(func() -> void:
		_shake = 0.0
		queue_redraw())


func _update_status() -> void:
	if not _result.is_empty():
		var reason: String = str(_result.get("reason", ""))
		if reason == "draw":
			_status = "Empate"
		else:
			var winner_name := "Partida encerrada"
			for entry: Variant in _result.get("seats", []):
				if entry is Dictionary and entry.get("outcome") == "win":
					if _your_seat != null and int(entry.get("seat", -1)) == int(_your_seat):
						winner_name = "Você venceu!"
					else:
						winner_name = "%s venceu" % _seat_name(int(entry.get("seat", -1)))
			_status = winner_name
		return
	if _your_seat == null:
		_status = "Observando"
	elif not _legal.is_empty():
		_status = "Sua vez"
	else:
		_status = "Vez do oponente"


func _seat_name(seat: int) -> String:
	for s: Variant in _seats:
		if s is Dictionary and int(s.get("seat", -1)) == seat:
			var name_text := str(s.get("name", "Jogador"))
			return name_text.left(20)
	return "Jogador"


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_show_focus = false
		_handle_press(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_show_focus = false
		_handle_press(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)


func _handle_press(pos: Vector2) -> void:
	if not _can_act() or not _board_rect.has_point(pos):
		return
	var col := clampi(int((pos.x - _board_rect.position.x) / _cell_size), 0, 2)
	var row := clampi(int((pos.y - _board_rect.position.y) / _cell_size), 0, 2)
	_try_play(row * 3 + col)


func _handle_key(keycode: Key) -> void:
	if not _can_act():
		return
	match keycode:
		KEY_RIGHT, KEY_DOWN:
			_show_focus = true
			_focus_index = (_focus_index + 1) % _legal.size()
			queue_redraw()
		KEY_LEFT, KEY_UP:
			_show_focus = true
			_focus_index = (_focus_index - 1 + _legal.size()) % _legal.size()
			queue_redraw()
		KEY_ENTER, KEY_SPACE:
			if _show_focus and _focus_index >= 0 and _focus_index < _legal.size():
				_try_play(_legal[_focus_index])
		KEY_ESCAPE:
			_show_focus = false
			queue_redraw()


func _try_play(cell: int) -> void:
	if not _can_act() or not _legal.has(cell):
		return
	_pending = true
	_status = "Enviando..."
	_bridge.send_intent(_seq, {"type": "play", "cell": cell})
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), BG)

	var board_rect := Rect2(_board_rect.position + Vector2(_shake, 0.0), _board_rect.size)
	draw_rect(board_rect, BOARD_BG)

	var win_line: Array = _view.get("winLine", [])
	for idx in win_line:
		var cr := _cell_rect(board_rect, int(idx))
		draw_rect(cr, WIN_TINT)

	# Grade 3x3
	for i in range(1, 3):
		var x := board_rect.position.x + _cell_size * i
		var y := board_rect.position.y + _cell_size * i
		draw_line(Vector2(x, board_rect.position.y), Vector2(x, board_rect.end.y), GRID, 4.0)
		draw_line(Vector2(board_rect.position.x, y), Vector2(board_rect.end.x, y), GRID, 4.0)
	draw_rect(board_rect, GRID, false, 4.0)

	# Marcas X e O
	var board: Array = _view.get("board", [])
	var marks: Dictionary = _view.get("marks", {})
	for i in board.size():
		var seat: int = int(board[i])
		if seat < 0:
			continue
		var cr := _cell_rect(board_rect, i)
		var mark := str(marks.get(seat, "X" if seat == 0 else "O"))
		_draw_mark(cr, mark)

	# Foco por teclado (claro e escuro para contraste em qualquer fundo)
	if _show_focus and _can_act() and _focus_index >= 0 and _focus_index < _legal.size():
		var fr := _cell_rect(board_rect, _legal[_focus_index]).grow(-6.0)
		draw_rect(fr, FOCUS_DARK, false, 5.0)
		draw_rect(fr, FOCUS_LIGHT, false, 2.5)

	# Status como texto puro (nunca BBCode)
	var font := ThemeDB.fallback_font
	var font_size := 22
	var baseline := Vector2(20.0, board_rect.position.y - 24.0)
	draw_string(font, baseline, _status, HORIZONTAL_ALIGNMENT_CENTER, vp.x - 40.0, font_size, TEXT_COLOR)


func _cell_rect(board_rect: Rect2, index: int) -> Rect2:
	var row := index / 3
	var col := index % 3
	return Rect2(board_rect.position + Vector2(col * _cell_size, row * _cell_size), Vector2(_cell_size, _cell_size))


func _draw_mark(cr: Rect2, mark: String) -> void:
	var pad := cr.size.x * 0.24
	if mark == "X":
		var a := cr.position + Vector2(pad, pad)
		var b := cr.end - Vector2(pad, pad)
		var c := Vector2(cr.end.x - pad, cr.position.y + pad)
		var d := Vector2(cr.position.x + pad, cr.end.y - pad)
		draw_line(a, b, COLOR_X, 7.0, true)
		draw_line(c, d, COLOR_X, 7.0, true)
	else:
		var radius := cr.size.x * 0.28
		draw_arc(cr.get_center(), radius, 0.0, TAU, 48, COLOR_O, 7.0, true)
