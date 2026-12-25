extends Node2D
## One domino drawn in code as a slab: long axis vertical, values[0] on top. Its side and its shadow fall down the
## screen whatever the rotation, the light comes from the top left, and `lift` raises it while it moves.

const Palette := preload("res://domino/palette.gd")
const Wood := preload("res://shared/wood/wood.gd")
const STANDING := preload("res://domino/tile-standing.png")
const LYING := preload("res://domino/tile-lying.png")
const PIP := preload("res://domino/pip.png") # a hollow, lit like the tile: never turned either
const LINE_STANDING := preload("res://domino/line-standing.png")
const LINE_LYING := preload("res://domino/line-lying.png")
const UNIT := BASE / 52.0 # the pictures are three pixels to a unit, the face 52 wide
const BASE := 80.0 # drawn at this short side, then scaled
const CORNER := 12.0
const THICK := 9.7 # the front edge in the picture, 6.3 of 52 units of the face
const RISE := 14.0 # how far up a lifted tile goes
const NEAR := 0.08 # how much larger it looks up there
const CELL := Vector2(BASE + 28.0, BASE * 2.0 + 28.0) # the slab and its side, whatever the turn
const PIPS := {
	0: [], 1: [Vector2(0, 0)], 2: [Vector2(-1, -1), Vector2(1, 1)],
	3: [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
	4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)],
	5: [Vector2(-1, -1), Vector2(1, -1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, 1)],
	6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)],
}

# The pictures of set 4, loaded when first drawn and kept: a drawing holds only their ids, not the textures.
static var _black := {}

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


static func _black_picture(part: String) -> Texture2D:
	if not _black.has(part):
		_black[part] = load("res://domino/black-%s.png" % part)
	return _black[part]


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


## The shadow of a tile centred on the origin, to the right and down as the window is upper left; it grows and
## slides away as the tile goes up. In the tile's own units.
static func draw_shadow(canvas: CanvasItem, turn: float, raised := 0.0, fade := 1.0) -> void:
	var size := Vector2(BASE, BASE * 2.0) * (1.0 + NEAR * raised)
	Wood.shadow(canvas, Rect2(-size / 2.0, size), 14.0 + 44.0 * raised, turn) # 9 table units at rest
	# The close, darker part under the edge, which a picture this soft cannot give a small tile.
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(CORNER))
	box.bg_color = Color(Palette.SHADOW, (0.45 - 0.3 * raised) * fade)
	var away := (Vector2(5, THICK + 5) + Vector2(10, 16) * raised).rotated(-turn)
	canvas.draw_style_box(box, Rect2(-size / 2.0 + away, size))


## The tile itself, resting and centred on the origin: its picture (README.md) with the pips and the middle line on it.
## The picture is lit from the upper left, so it is never turned: standing or lying as the tile ends up, and the node's
## own turn is undone under it.
static func draw_slab(canvas: CanvasItem, shown: Array, turn: float, black := false) -> void:
	var size := Vector2(BASE, BASE * 2.0)
	var lies := posmod(roundi(turn / (PI / 2.0)), 2) == 1
	var picture: Texture2D = LYING if lies else STANDING
	var screen := Vector2(size.y, size.x) if lies else size
	var back := shown.is_empty()
	var dark := black and not back # set 4 is loaded only when chosen; a back looks the same in every set
	if dark:
		picture = _black_picture("lying" if lies else "standing")
	canvas.draw_set_transform(Vector2.ZERO, -turn)
	# The picture is the face with its front edge hanging under it (README.md): placed by the face.
	canvas.draw_texture_rect(picture, Rect2(-screen / 2.0, screen + Vector2(0, THICK)), false,
			Palette.BACK_TINT if back else Color.WHITE)
	if back:
		# The middle line in the paper's colour: a domino seen from behind, not a playing card.
		canvas.draw_set_transform(Vector2.ZERO)
		var line := Vector2(size.x * 0.34, 0)
		canvas.draw_line(-line, line, Palette.BACK_LINE, 4.0, true)
		canvas.draw_circle(Vector2.ZERO, 5.0, Palette.BACK_LINE, true, -1.0, true)
		return
	var groove: Texture2D = LINE_LYING if lies else LINE_STANDING
	var long := groove.get_size() * UNIT / 3.0
	if dark: # a dark groove on black is lost, and it is what says where a number ends
		var line := StyleBoxFlat.new()
		line.bg_color = Palette.BLACK_LINE
		line.set_corner_radius_all(int(minf(long.x, long.y) / 2.0))
		canvas.draw_style_box(line, Rect2(-long / 2.0, long))
	else:
		canvas.draw_texture_rect(groove, Rect2(-long / 2.0, long), false)
	var pip_picture: Texture2D = _black_picture("pip") if dark else PIP
	var hole := pip_picture.get_size() * UNIT / 3.0
	for half in 2:
		var center := Vector2(0, -size.y / 4.0 if half == 0 else size.y / 4.0)
		for pip: Vector2 in PIPS[shown[half]]:
			# A quarter of the width apart, turned to where the tile lies.
			var at := (center + pip * size.x * 0.25).rotated(turn)
			canvas.draw_texture_rect(pip_picture, Rect2(at - hole / 2.0, hole), false)
	canvas.draw_set_transform(Vector2.ZERO)
