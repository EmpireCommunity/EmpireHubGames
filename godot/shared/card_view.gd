extends Node2D
## One card on a table, centred on its position. The face is a texture from cards.gd; here are its size, its
## shadow, the ring that says it can be played and the dimming of one that cannot.

const Cards := preload("res://shared/cards.gd")
const Palette := preload("res://shared/palette.gd")

var art: Node # cards.gd of the table
var art_key := "" # the texture this card last drew
var card := "": # "" is the back
	set(value):
		if value != card:
			card = value
			queue_redraw()
var width := 60.0: # table units, at rest
	set(value):
		if value != width:
			width = value
			queue_redraw()
var ring := Color.TRANSPARENT:
	set(value):
		if value != ring:
			ring = value
			queue_redraw()
var dim := false:
	set(value):
		if value != dim:
			dim = value
			queue_redraw()
var face_up := 1.0: # -1 shows the back, 1 the face; on the way the card turns over, edge on at 0
	set(value):
		if value != face_up:
			face_up = value
			queue_redraw()
var lift := 0.0: # 0 rests on the table, 1 is held above it: a longer shadow
	set(value):
		if value != lift:
			lift = value
			queue_redraw()


func _init(card_art: Node) -> void:
	art = card_art
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		queue_redraw() # the card sits on whole pixels


static func size_of(card_width: float) -> Vector2:
	return Vector2(card_width, card_width * Cards.SIZE.y / Cards.SIZE.x)


func _draw() -> void:
	var size := size_of(width)
	var corner := -size / 2.0
	var under := Transform2D(Vector2(absf(face_up), 0), Vector2(0, 1), Vector2.ZERO) # narrower while it turns
	draw_set_transform_matrix(under)
	art.shadow(self, Rect2(corner, size), lift, rotation, under)
	var box := StyleBoxFlat.new()
	var baked: Dictionary = art.face(card if face_up > 0.0 else "", width)
	art_key = baked["key"]
	# On whole pixels of the canvas, or the face is blurred between them.
	if is_zero_approx(global_rotation):
		var to_canvas := get_global_transform_with_canvas()
		var from := to_canvas * corner
		corner += to_canvas.affine_inverse().basis_xform(from.round() - from)
	var tint := Color(0.62, 0.6, 0.68) if dim else Color.WHITE
	draw_texture_rect(baked["texture"], Rect2(corner, size), false, tint)
	art.smooth(self, Rect2(corner, size), tint)
	if ring.a > 0.0:
		box.draw_center = false
		box.border_color = ring
		box.set_border_width_all(3)
		box.set_corner_radius_all(maxi(1, roundi(width * Cards.RADIUS / Cards.SIZE.x)) + 3)
		draw_style_box(box, Rect2(corner, size).grow(3.0))
