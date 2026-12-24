extends Node2D
## One domino drawn in code as a slab: long axis vertical, values[0] on top. Its side and its shadow fall down the
## screen whatever the rotation, the light comes from the top left, and `lift` raises it while it moves.

const Palette := preload("res://domino/palette.gd")
const BASE := 80.0 # drawn at this short side, then scaled
const CORNER := 12.0
const THICK := 9.0 # the side of the slab
const RISE := 14.0 # how far up a lifted tile goes
const NEAR := 0.08 # how much larger it looks up there
const SUN := Vector2(-0.6, -0.8) # towards the light, on screen
const CELL := Vector2(BASE + 28.0, BASE * 2.0 + 28.0) # the slab and its side, whatever the turn
const PIPS := {
	0: [], 1: [Vector2(0, 0)], 2: [Vector2(-1, -1), Vector2(1, 1)],
	3: [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
	4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
	5: [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
	6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
}

var art: Node # tile_art.gd of the table
var art_key := "" # the texture this tile last drew
var values: Array = [] # empty: face down
var rest_width := 0.0: # table units; the texture is made for this size and only scaled on the way to it
	set(value):
		if value != rest_width:
			rest_width = value
			queue_redraw()
var ring := Color.TRANSPARENT:
	set(value):
		if value != ring:
			ring = value
			queue_redraw()
var lift := 0.0: # 0 rests on the table, 1 is held above it
	set(value):
		if value != lift:
			lift = value
			queue_redraw()


func _init(tile_art: Node) -> void:
	art = tile_art
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		queue_redraw() # the shadow always falls down the screen, and the slab sits on whole pixels


func set_values(next: Array) -> void:
	if next != values:
		values = next.duplicate()
		queue_redraw()


## One step of a flight from one height to another, rising on the way.
func hop(t: float, from: float, to: float) -> void:
	lift = maxf(lerpf(from, to, t), sin(PI * t))


static func scale_for(width: float) -> Vector2:
	return Vector2.ONE * (width / BASE)


func _draw() -> void:
	draw_shadow(self, rotation, lift)
	var grown := 1.0 + NEAR * lift
	var baked: Dictionary = art.slab(values, rotation, rest_width)
	art_key = baked["key"]
	var size: Vector2 = baked["size"] * grown
	var rise := Vector2(0, -RISE * lift).rotated(-rotation)
	# On whole pixels of the canvas, or the texture is blurred between them.
	var to_canvas := get_global_transform_with_canvas()
	var corner := to_canvas * (rise - size / 2.0)
	var nudge := to_canvas.affine_inverse().basis_xform(corner.round() - corner)
	draw_texture_rect(baked["texture"], Rect2(rise - size / 2.0 + nudge, size), false)
	if ring.a > 0.0:
		var face := Vector2(BASE, BASE * 2.0) * grown
		var rect := Rect2(rise - face / 2.0, face)
		var line := StyleBoxFlat.new()
		line.draw_center = false
		line.border_color = ring
		line.set_border_width_all(7)
		line.set_corner_radius_all(18)
		draw_style_box(line, rect.merge(Rect2(rect.position + Vector2(0, THICK).rotated(-rotation), face)).grow(7))


## The soft shadow of a tile centred on the origin; it stays on the table while the tile goes up.
static func draw_shadow(canvas: CanvasItem, turn: float, raised := 0.0, fade := 1.0) -> void:
	var size := Vector2(BASE, BASE * 2.0) * (1.0 + NEAR * raised)
	var away := (Vector2(5, 6) + Vector2(10, 16) * raised).rotated(-turn)
	var side := Vector2(0, THICK).rotated(-turn)
	var shadow := Color(Palette.SHADOW, (0.62 - 0.2 * raised) * fade)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(CORNER))
	box.bg_color = shadow
	box.shadow_color = shadow
	box.shadow_size = int(5.0 + 6.0 * raised)
	canvas.draw_style_box(box, Rect2(-size / 2.0 + side + away, size).grow(-3.0))


## The slab itself, resting and centred on the origin: side, face, bevel and what is on the face.
static func draw_slab(canvas: CanvasItem, shown: Array, turn: float) -> void:
	var size := Vector2(BASE, BASE * 2.0)
	var rect := Rect2(-size / 2.0, size)
	var side := Vector2(0, THICK).rotated(-turn)
	var back := shown.is_empty()
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(CORNER))
	var edge := Palette.BACK.darkened(0.3) if back else Palette.TILE_EDGE
	for layer: Array in [[1.0, edge.darkened(0.4)], [0.75, edge], [0.4, edge.lightened(0.14)]]:
		box.bg_color = layer[1]
		canvas.draw_style_box(box, Rect2(rect.position + side * layer[0], size))

	# The face, a little paler towards the light, with a bevel all round.
	var base := Palette.BACK if back else Palette.TILE_FACE
	var points := _rounded(rect, CORNER)
	var colours := PackedColorArray()
	var bevel := PackedColorArray()
	for point in points:
		var from_middle := (point / (size / 2.0)).rotated(turn)
		var towards := clampf(from_middle.dot(SUN), -1.0, 1.0)
		var tone := base.lightened(0.14 * towards) if towards > 0.0 else base.darkened(-0.09 * towards)
		colours.append(tone)
		var glint := Color(1, 1, 1, 0.95 * towards) if towards > 0.0 else Color(edge.darkened(0.25), -towards)
		bevel.append(glint)
	canvas.draw_polygon(points, colours)
	points.append(points[0])
	bevel.append(bevel[0])
	canvas.draw_polyline_colors(points, bevel, 3.5, true)

	var down := Vector2(0.9, 1.3).rotated(-turn) # from a groove to its lit lower wall
	if back:
		# The groove of the middle on both sides of the mark: a domino seen from behind, not a playing card.
		var inlay := StyleBoxFlat.new()
		inlay.draw_center = false
		inlay.set_corner_radius_all(int(CORNER) - 4)
		inlay.set_border_width_all(4)
		inlay.border_color = Palette.BACK_LINE
		canvas.draw_style_box(inlay, rect.grow(-7.0))
		var mark := PackedVector2Array()
		var core := PackedVector2Array()
		for corner: Vector2 in [Vector2(0, -34), Vector2(23, 0), Vector2(0, 34), Vector2(-23, 0), Vector2(0, -34)]:
			mark.append(corner)
			core.append(corner * 0.35)
		var cast := Transform2D(0.0, down * 2.0) * mark
		canvas.draw_polyline(cast, Color(0, 0, 0, 0.35), 6.0, true)
		canvas.draw_polyline(mark, Palette.BACK_MARK, 6.0, true)
		canvas.draw_colored_polygon(core.slice(0, 4), Palette.BACK_MARK)
		for side_x: float in [-1.0, 1.0]:
			var from := Vector2(side_x * 27.0, 0)
			var to := Vector2(side_x * 39.0, 0)
			canvas.draw_line(from + down, to + down, Color(1, 1, 1, 0.5), 5.0, true)
			canvas.draw_line(from, to, base.darkened(0.45), 5.0, true)
	else:
		var left := Vector2(-28, 0)
		var right := Vector2(28, 0)
		canvas.draw_line(left + down, right + down, Color.WHITE, 4.0, true)
		canvas.draw_line(left, right, Palette.TILE_EDGE.darkened(0.3), 4.0, true)
		for half in 2:
			var center := Vector2(0, -40.0 if half == 0 else 40.0)
			for pip: Vector2 in PIPS[shown[half]]:
				var at := center + pip * 21.0
				canvas.draw_circle(at + down, 8.8, Color.WHITE, true, -1.0, true)
				canvas.draw_circle(at, 8.6, Palette.TILE_INK, true, -1.0, true)
		# The brass pin of the middle.
		canvas.draw_circle(down, 6.0, Color(0, 0, 0, 0.3), true, -1.0, true)
		canvas.draw_circle(Vector2.ZERO, 5.5, Palette.GOLD.darkened(0.2), true, -1.0, true)
		canvas.draw_circle(-down, 2.6, Color(1, 0.95, 0.7), true, -1.0, true)


static func _rounded(rect: Rect2, corner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var centres := [rect.end - Vector2(corner, corner), Vector2(rect.position.x + corner, rect.end.y - corner),
			rect.position + Vector2(corner, corner), Vector2(rect.end.x - corner, rect.position.y + corner)]
	for quarter in 4:
		for step in 7:
			points.append(centres[quarter] + Vector2.from_angle((quarter + step / 6.0) * PI / 2.0) * corner)
	return points
