extends Node2D
## One ball, drawn once; playback only moves it.

const PALE := Color("f4effa")
const WHITE := Color("fbf8f2")
const INK := Color("17131f")
const TABLE_RADIUS := 16.87 # the radius the measures below are written for

var _look := {}
var _radius := 0.0
var _unit := 1.0
var _font: Font


## look: {colour, striped, number}; radius in design units; unit: screen pixels in one design unit.
func setup(look: Dictionary, radius: float, unit: float, font: Font) -> void:
	_look = look
	_radius = radius
	_unit = unit
	_font = font
	queue_redraw()


func _draw() -> void:
	if _look.is_empty():
		return
	var line := _radius * 2.0 / TABLE_RADIUS
	var inner := _radius - line
	draw_circle(Vector2(1.5, 3.0) * (_radius / TABLE_RADIUS), _radius, Color(0, 0, 0, 0.3), true, -1.0, true)
	draw_circle(Vector2.ZERO, _radius, PALE, true, -1.0, true)
	var colour: Color = _look["colour"]
	draw_circle(Vector2.ZERO, inner, WHITE if _look["striped"] else colour, true, -1.0, true)
	if _look["striped"]:
		var band := PackedVector2Array()
		for i in 32:
			var point := Vector2.from_angle(TAU * i / 32.0) * inner
			band.append(Vector2(point.x, clampf(point.y, -inner * 0.6, inner * 0.6)))
		draw_colored_polygon(band, colour)
	if _look["number"] == 0:
		draw_circle(Vector2(-0.3, -0.3) * _radius, _radius * 0.2, Color.WHITE, true, -1.0, true)
		return
	draw_circle(Vector2.ZERO, _radius * 0.5, WHITE, true, -1.0, true)
	var text := str(_look["number"])
	var pixels := maxi(1, roundi(_radius * 0.76 * _unit))
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / _unit)
	var start := Vector2(-width / 2.0, (_font.get_ascent(pixels) - _font.get_descent(pixels)) / 2.0)
	draw_string(_font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, INK)
	draw_set_transform(Vector2.ZERO)
