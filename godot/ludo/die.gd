extends Node2D
## The die, SIDE units wide before scaling, in the colour of whoever rolls it. It tumbles for TUMBLE seconds.

const Art := preload("res://ludo/art.gd")

const SIDE := 100.0
const TUMBLE := 0.7
const PIPS := {
	1: [Vector2.ZERO],
	2: [Vector2(-1, -1), Vector2(1, 1)],
	3: [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)],
	4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
	5: [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)],
	6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
}
const FACES := [3, 5, 1, 6, 2, 4] # what shows while it tumbles

var value := 0: # 0 before anything was rolled
	set(next):
		if next != value:
			value = next
			queue_redraw()
var colour := 0:
	set(next):
		if next != colour:
			colour = next
			queue_redraw()


## One moment of a roll that ends on `result`: t from 0 to 1. `size` is the scale at rest.
func tumble(t: float, result: int, size: float) -> void:
	value = result if t >= 1.0 else FACES[int(t * 11.0) % FACES.size()]
	rotation = sin(t * PI * 5.0) * 0.5 * (1.0 - t)
	scale = Vector2.ONE * size * (1.0 + 0.18 * sin(PI * t))


func _draw() -> void:
	var rect := Rect2(Vector2.ONE * -SIDE / 2.0, Vector2.ONE * SIDE)
	var box := StyleBoxFlat.new()
	box.bg_color = Art.PAPER
	box.border_color = Art.COLOURS[colour]
	box.set_border_width_all(9)
	box.set_corner_radius_all(18)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 8
	box.shadow_offset = Vector2(4, 8)
	draw_style_box(box, rect)
	if value == 0:
		Art.symbol(self, Vector2.ZERO, 20.0, colour, Art.COLOURS[colour], Art.INK)
		return
	for pip: Vector2 in PIPS[value]:
		draw_circle(pip * 24.0, 9.5, Art.INK, true, -1.0, true)
