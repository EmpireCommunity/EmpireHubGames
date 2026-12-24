extends "res://shared/wood/cards.gd"
## Duno ink faces on the wooden stock. The left index stays visible in a tight hand.

const INKS := [Color("24633f"), Color("234a77"), Color("cd872d"), Color("a3332a")]
const VIOLET_INK := Color("483672")
const AMBER_DISC := Color("92501b")
const PANEL := Rect2(38, 24, 37, 86)
const BADGES := [Vector2(0, -9), Vector2(9, 0), Vector2(0, 9), Vector2(-9, 0)]


func _paint(canvas: CanvasItem, card: String, pixels: float) -> void:
	var what := parse(card)
	Wood.nine(canvas, CARD, Rect2(Vector2.ZERO, SIZE), PAPER_UNIT, 36.0)
	if what["kind"] not in ["discard", "wild"]:
		_paint_back(canvas)
		return
	var wild: bool = what["kind"] == "wild"
	var color: int = -1 if wild else what["colour"]
	var value: String = ("+4" if card == "wild4" else "wild") if wild else what["value"]
	var ink: Color = VIOLET_INK if wild else INKS[color]
	_round(canvas, PANEL, 3.0, ink)
	if wild:
		for i in 4:
			_round(canvas, Rect2(6, 51 + 18 * i, 13, 14), 2.0, INKS[i])
		_compass(canvas, Vector2(56.5, 58.0 if value == "+4" else 67.0), 1.0, true)
		if value == "+4":
			_number(canvas, Vector2(56.5, 90), value, 23.0, Wood.PAPER, pixels)
	else:
		_round(canvas, Rect2(6, 51, 13, 68), 2.0, ink)
		var foreground := Wood.INK if color == 2 else Wood.PAPER
		colour_symbol(canvas, color, Vector2(56.5, 48), 25.0, foreground, ink)
		_rank(canvas, Vector2(56.5, 81), value, 37.0, foreground, pixels)
		if value in ["6", "9"]:
			canvas.draw_rect(Rect2(48.5, 100, 16, 2), foreground)
	_face_index(canvas, color, value, pixels, Transform2D.IDENTITY)
	_face_index(canvas, color, value, pixels, Transform2D(PI, SIZE))


func _face_index(canvas: CanvasItem, color: int, value: String, pixels: float, pose: Transform2D) -> void:
	var label := pose * Vector2(13, 18)
	if value == "wild":
		canvas.draw_set_transform_matrix(pose)
		_compass(canvas, Vector2(13, 18), 0.48)
	elif value in ["skip", "reverse"]:
		# Use the same action symbols as the previous Duno faces.
		canvas.draw_set_transform_matrix(pose)
		_value(canvas, Vector2(13, 18), value, 0.40, Wood.INK, pixels)
	else:
		_number(canvas, label, "+2" if value == "draw2" else value,
				18.0 if value in ["draw2", "+4"] else 24.0, Wood.INK, pixels, pose.get_rotation())
	if color < 0:
		canvas.draw_set_transform_matrix(pose)
		_compass(canvas, Vector2(13, 39), 0.48)
	else:
		canvas.draw_set_transform_matrix(pose)
		colour_symbol(canvas, color, Vector2(13, 39), 14.0, Wood.INK if color == 2 else INKS[color], Wood.PAPER)
	canvas.draw_set_transform(Vector2.ZERO)


func _rank(canvas: CanvasItem, at: Vector2, value: String, size: float, ink: Color, pixels: float) -> void:
	if value in ["skip", "reverse"]:
		_value(canvas, at, value, 0.64, ink, pixels)
	else:
		_number(canvas, at, "+2" if value == "draw2" else value, 28.0 if value == "draw2" else size, ink, pixels)


func _number(canvas: CanvasItem, at: Vector2, value: String, size: float, ink: Color, pixels: float,
		angle := 0.0) -> void:
	var font := Wood.HEAVY
	var height := maxi(1, roundi(size * pixels))
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	canvas.draw_set_transform(at, angle, Vector2.ONE / pixels)
	canvas.draw_string(font, Vector2(-width / 2.0, (font.get_ascent(height) - font.get_descent(height)) / 2.0),
			value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, ink)
	canvas.draw_set_transform(Vector2.ZERO)


func _compass(canvas: CanvasItem, at: Vector2, scale: float, badges := false, mono := false) -> void:
	for i in 4:
		var spot: Vector2 = at + BADGES[i] * scale
		var ink: Color = AMBER_DISC if badges and i == 2 else INKS[i]
		if badges:
			canvas.draw_circle(spot, 6.1 * scale, Wood.PAPER, true, -1.0, true)
			canvas.draw_circle(spot, 5.5 * scale, ink, true, -1.0, true)
		colour_symbol(canvas, i, spot, (7.0 if badges else 9.0) * scale,
				Wood.PAPER if badges or mono else ink, VIOLET_INK if mono else ink if badges else Wood.PAPER)


func _paint_back(canvas: CanvasItem) -> void:
	_round(canvas, Rect2(5, 5, 90, 130), 5.0, VIOLET_INK)
	var field := Rect2(10, 10, 80, 120)
	for x in range(-120, 100, 9):
		for direction in [-1, 1]:
			var low := maxf(field.position.x, x)
			var high := minf(field.end.x, x + field.size.y)
			if low >= high:
				continue
			var origin := field.position.y if direction == 1 else field.end.y
			canvas.draw_line(Vector2(low, origin + direction * (low - x)),
					Vector2(high, origin + direction * (high - x)), Color(Wood.PAPER, 0.35), 0.7, true)
	_round(canvas, Rect2(24, 44, 52, 52), 3.0, VIOLET_INK)
	_compass(canvas, SIZE / 2.0, 1.7, false, true)
