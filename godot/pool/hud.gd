extends Node2D
## The strip under the controls (pool/modes.gd trays and versus): who has what, and the balls on and off the table.

const Ball := preload("res://pool/ball.gd")
const Modes := preload("res://pool/modes.gd")

const Wood := preload("res://shared/wood/wood.gd")
const SOCKET := Color("3a2618")
const RING := Color("8a6242")
const RISK := Color("ff8080")
const RADIUS := 10.0

var _balls: Array[Node2D] = []
var _rows: Array = [] # {rect, border, label, note, sockets: [Vector2]}
var _label_width := 0.0
var _font := 0.0 # the panel's text on a small canvas; 0 for the sizes below
var _text: Callable # game_table._text
var _marks := Node2D.new() # over the balls, which are children too


func setup(text: Callable) -> void:
	_text = text
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


## rows: from the table, each {rect, border, label, note, balls: [{n, down, on, risk (the last two optional)}],
## keyed (optional): the note explains the risk mark}. font: as _font.
## Where ball `n` lies in its strip, or INF when no strip holds it.
func spot(n: int) -> Vector2:
	for row: Dictionary in _rows:
		for i in row["balls"].size():
			if row["balls"][i]["n"] == n:
				return _socket(row, i)
	return Vector2.INF


func _step(row: Dictionary) -> float:
	return minf(RADIUS * 2.0 + 3.0, (row["rect"].size.x - _label_width - 8.0) / maxi(row["balls"].size(), 1))


func _socket(row: Dictionary, i: int) -> Vector2:
	var rect: Rect2 = row["rect"]
	return Vector2(rect.position.x + _label_width + _step(row) * (i + 0.5), rect.get_center().y)


func show_rows(rows: Array, mode: String, numbers: Texture2D, label_width: float, font := 0.0) -> void:
	_font = font
	_label_width = label_width
	for ball in _balls:
		ball.queue_free()
	_balls.clear()
	_rows = rows
	for row: Dictionary in rows:
		var rect: Rect2 = row["rect"]
		var sockets: Array = []
		var marked: Array = [] # the next ball to play
		var risky: Array = [] # a foul if touched first and not potted
		var step := _step(row)
		for i in row["balls"].size():
			var entry: Dictionary = row["balls"][i]
			var at := _socket(row, i)
			var ball := Ball.new()
			ball.position = at
			add_child(ball)
			var radius := minf(RADIUS, step / 2.0 - 1.0)
			# A pocketed ball lies deep in a ringed pocket: much smaller and faded beside one still to be potted.
			ball.setup(Modes.look(mode, entry["n"]), radius * 0.6 if entry["down"] else radius, numbers)
			ball.modulate = Color(0.95, 0.95, 0.95, 0.85) if entry["down"] else Color.WHITE
			_balls.append(ball)
			if entry["down"]:
				sockets.append([at, radius])
			elif entry.get("on", false):
				marked.append([at, radius])
			if entry.get("risk", false):
				risky.append(at + Vector2(radius, -radius) * 0.8)
		row["sockets"] = sockets
		row["marked"] = marked
		row["risky"] = risky
	move_child(_marks, -1)
	_marks.queue_redraw()
	queue_redraw()


## A warning triangle with "!": told apart by its shape, not only its colour.
static func risk_mark(canvas: CanvasItem, at: Vector2, size: float) -> void:
	var corners := PackedVector2Array([
		at + Vector2(0, -size), at + Vector2(size * 1.1, size * 0.8), at + Vector2(-size * 1.1, size * 0.8)])
	canvas.draw_colored_polygon(corners, RISK)
	corners.append(corners[0])
	canvas.draw_polyline(corners, SOCKET, 1.2, true)
	canvas.draw_line(at + Vector2(0, -size * 0.45), at + Vector2(0, size * 0.2), SOCKET, size * 0.28)
	canvas.draw_circle(at + Vector2(0, size * 0.53), size * 0.16, SOCKET)


## The strip's marks, above its balls.
func _draw_marks() -> void:
	for row: Dictionary in _rows:
		for at: Vector2 in row["risky"]:
			risk_mark(_marks, at, 5.5)


func _draw() -> void:
	for row: Dictionary in _rows:
		var rect: Rect2 = row["rect"]
		Wood.slip(self, rect)
		if row["border"].a > 0.0: # whose turn, with the sentence that says it
			draw_rect(rect.grow(1.0), row["border"], false, 3.0)
		for socket: Array in row["sockets"]:
			draw_circle(socket[0], socket[1], SOCKET, true, -1.0, true)
			draw_arc(socket[0], socket[1], 0.0, TAU, 24, RING, 1.6, true)
		for mark: Array in row["marked"]:
			draw_arc(mark[0], mark[1] + 1.8, 0.0, TAU, 24, Wood.CHOICE, 2.0, true)
		var middle := rect.get_center().y
		var left := rect.position.x + 8.0
		var title := maxf(14.0, _font)
		var small := maxf(12.5, _font)
		var up := middle - (_font * 0.52 if _font > 0.0 else 8.0)
		var down := middle + (_font * 0.52 if _font > 0.0 else 9.0)
		if row.get("keyed", false):
			_text.call(self, Vector2(left, up), row["label"], title, Wood.INK, -1)
			risk_mark(self, Vector2(left + 6.0, down), 5.5)
			_text.call(self, Vector2(left + 16.0, down), row["note"], small, Wood.SOFT_INK, -1)
		elif row["note"].is_empty():
			_text.call(self, Vector2(left, middle), row["label"], title, Wood.INK, -1)
		else:
			_text.call(self, Vector2(left, up), row["label"], title, Wood.INK, -1)
			_text.call(self, Vector2(left, down), row["note"], small, Wood.SOFT_INK, -1)
