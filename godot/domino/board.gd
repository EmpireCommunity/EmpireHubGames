extends Node2D
## A wooden table: planks of 80 units with relief, drawn past the safe area to the edges of the canvas, the lamp
## over them and a raised rim. The light comes from the top left.

const Palette := preload("res://domino/palette.gd")
const PLANK := 80.0
const PERIOD := 936.0
const RIM := 9.0

var visible_area := Rect2():
	set(value):
		if value != visible_area:
			visible_area = value
			queue_redraw()
var _lamp := GradientTexture2D.new()


func _init() -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 0.92, 0.76, 0.13), Color(0, 0, 0, 0.0), Color(0.08, 0.03, 0, 0.42)])
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	_lamp.gradient = gradient
	_lamp.fill = GradientTexture2D.FILL_RADIAL
	_lamp.fill_from = Vector2(0.42, 0.38)
	_lamp.fill_to = Vector2(1.08, 0.95)
	_lamp.width = 128
	_lamp.height = 128


func _draw() -> void:
	draw_rect(visible_area, Palette.WOOD)
	var first := floori(visible_area.position.y / PLANK)
	var last := ceili(visible_area.end.y / PLANK)
	var left := visible_area.position.x
	var right := visible_area.end.x
	for row in range(first, last):
		var y := row * PLANK
		if posmod(row, 2) == 1:
			draw_rect(Rect2(left, y, visible_area.size.x, PLANK), Palette.WOOD_ALT)
		for i in 4: # grain, the same on every redraw
			_grain(y + 14.0 + i * 17.0 + posmod(row * 7 + i * 5, 9), row * 4 + i)
		# The groove between planks, and the rounded edges on both sides of it.
		draw_line(Vector2(left, y + 3.0), Vector2(right, y + 3.0), Color(1, 0.85, 0.65, 0.16), 2.0)
		draw_line(Vector2(left, y - 3.0), Vector2(right, y - 3.0), Color(0, 0, 0, 0.16), 3.0)
		draw_line(Vector2(left, y), Vector2(right, y), Palette.WOOD_JOINT, 3.0)
		var joint := posmod(row * 389, int(PERIOD))
		var x := joint + PERIOD * floorf((left - PERIOD) / PERIOD)
		while x < right:
			draw_line(Vector2(x, y), Vector2(x, y + PLANK), Palette.WOOD_JOINT, 3.0)
			draw_line(Vector2(x + 2.5, y + 2.0), Vector2(x + 2.5, y + PLANK - 2.0), Color(1, 0.85, 0.65, 0.14), 2.0)
			for offset: float in [-12.0, 14.0]: # one nail at the end of each plank
				_nail(Vector2(x + offset, y + PLANK / 2.0))
			x += PERIOD
	draw_texture_rect(_lamp, visible_area, false)
	_rim()


func _grain(y: float, variety: int) -> void:
	var points := PackedVector2Array()
	var x := floorf(visible_area.position.x / 60.0) * 60.0
	while x < visible_area.end.x + 60.0:
		points.append(Vector2(x, y + sin(x * 0.011 + variety * 1.7) * 3.0 + sin(x * 0.029 + variety) * 1.4))
		x += 30.0
	draw_polyline(points, Color(Palette.WOOD_GRAIN, 0.55 if posmod(variety, 3) == 0 else 0.28), 1.6, true)


## Small and faint, so that it is never read as a pip.
func _nail(at: Vector2) -> void:
	draw_circle(at + Vector2(0.6, 0.8), 1.7, Color(1, 0.85, 0.65, 0.22), true, -1.0, true)
	draw_circle(at, 1.6, Color(0.13, 0.08, 0.05, 0.55), true, -1.0, true)


## A raised border round the table: its near faces in shadow, the far ones lit.
func _rim() -> void:
	var a := visible_area.position
	var c := visible_area.end
	var b := Vector2(c.x, a.y)
	var d := Vector2(a.x, c.y)
	var inner := visible_area.grow(-RIM)
	var e := inner.position
	var g := inner.end
	var f := Vector2(g.x, e.y)
	var h := Vector2(e.x, g.y)
	draw_colored_polygon(PackedVector2Array([a, b, f, e]), Color("8a6242"))
	draw_colored_polygon(PackedVector2Array([a, e, h, d]), Color("7c5639"))
	draw_colored_polygon(PackedVector2Array([b, c, g, f]), Color("4a3222"))
	draw_colored_polygon(PackedVector2Array([d, h, g, c]), Color("533825"))
	draw_line(e, f, Color(0, 0, 0, 0.5), 3.0, true)
	draw_line(e, h, Color(0, 0, 0, 0.5), 3.0, true)
	draw_line(h, g, Color(1, 0.9, 0.72, 0.35), 2.0, true)
	draw_line(f, g, Color(1, 0.9, 0.72, 0.35), 2.0, true)
