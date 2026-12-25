extends RefCounted
## The wooden table of direction A (DESIGN.md), for any table that asks: the wood under one window, paper, painted
## blocks, their shadows and the type. Pictures beside this file, fonts from res://fonts. README.md here.

const TABLE := preload("res://shared/wood/table.webp")
const LIGHT := preload("res://shared/wood/light.png")
const PAPER_SHEET := preload("res://shared/wood/paper.png")
const SHADOW_REST := preload("res://shared/wood/shadow-rest.png")
const SHADOW_LIFT := preload("res://shared/wood/shadow-lift.png")
const BLOCKS := {"violet": preload("res://shared/wood/block-violet.png"), "brick": preload("res://shared/wood/block-brick.png"),
		"tan": preload("res://shared/wood/block-tan.png")}
const FACE := preload("res://fonts/alegreya-sans-800-latin.woff2")
const HEAVY := preload("res://fonts/alegreya-sans-900-latin.woff2") # the one word that matters

# Ink on paper, violet for what you choose, brick for the raise, tan for the way out. Lit colours (shared/wood/README.md).
const INK := Color("241a3d")
const SOFT_INK := Color("5a4a3a")
const PAPER := Color("fbf9f3")
const ON_BLOCK := Color("f6f0e2") # words on violet and brick
const CHOICE := Color("3d2c7a")
const BRICK := Color("a3231b")

const REPEAT := 760.0 # units one tile of the wood covers
# The rim of a slip and of a card as they show on screen (not the picture's own edge pixels, which are darker), and
# the slip's corner in picture pixels.
const PAPER_EDGE := Color("faf6ed")
const PAPER_CORNER := 7.0

# Motion (hub42/a): weight, never effects. A dealt card slides, the next one a gap later; then the faces turn.
const DEAL_TIME := 0.36
const DEAL_GAP := 0.1
const TURN_TIME := 0.26
const VIRA_TURNS := 0.72
const HAND_TURNS := 1.0
const GATHER := 0.28 # the finished trick goes back into the deck, one card after the other
const GATHER_GAP := 0.05


## The table under everything, `area` in the caller's units. The window's falloff lies on the wood alone: the colours
## of paper, cards and blocks are already lit.
static func table(canvas: CanvasItem, area: Rect2) -> void:
	canvas.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var unit := REPEAT / TABLE.get_width()
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * unit)
	canvas.draw_texture_rect(TABLE, Rect2(area.position / unit, area.size / unit), true)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_texture_rect(LIGHT, area, false)


## A nine-slice picture drawn at its own density: `rect` in the caller's units, `unit` of them to a picture pixel,
## `margin` in picture pixels, `under` the transform already in force.
static func nine(canvas: CanvasItem, picture: Texture2D, rect: Rect2, unit: float, margin: float,
		under := Transform2D.IDENTITY) -> void:
	# Never less room than the picture: squeezed, its rows jump and the mipmaps draw a grey line beside the shape.
	unit = minf(unit, minf(rect.size.x, rect.size.y) / picture.get_width())
	var box := StyleBoxTexture.new()
	box.texture = picture
	box.set_texture_margin_all(margin)
	canvas.draw_set_transform_matrix(under * Transform2D(0.0, Vector2.ONE * unit, 0.0, Vector2.ZERO))
	canvas.draw_style_box(box, Rect2(rect.position / unit, rect.size / unit))
	canvas.draw_set_transform_matrix(under)


## The shadow of what lies `high` units over the table: right and down, as the window is upper left. `turned` is
## the thing's own rotation, which the light does not share.
static func shadow(canvas: CanvasItem, rect: Rect2, high: float, turned := 0.0, under := Transform2D.IDENTITY) -> void:
	var offset := Vector2(2.0, 2.0).max(Vector2(0.65, 0.61) * high).rotated(-turned)
	var at := Rect2(rect.position + offset, rect.size)
	if high > 7.0: # density 1, 28 units of it outside the shape
		nine(canvas, SHADOW_LIFT, at.grow(28.0), 1.0, 44.0, under)
	else: # density 2, 8 units outside
		nine(canvas, SHADOW_REST, at.grow(8.0), 0.5, 48.0, under)


## The web's renderer has no multisampling in 2D, so a tilted edge is a stair. A ramp one screen pixel wide, from the
## edge's colour to nothing, laid just outside `edge`, smooths it. `inside` is any point of the shape, to tell which
## side is out; `pixel` is a screen pixel in the canvas's units (pixel()).
static func feather(canvas: CanvasItem, edge: PackedVector2Array, inside: Vector2, colour: Color, pixel: float) -> void:
	var ramps := Ramps.new()
	ramps.add(edge, inside, colour, pixel)
	ramps.draw(canvas)


## The ramps of several edges as one triangle list: a draw call for each segment, or each side, costs frames.
class Ramps:
	var _points := PackedVector2Array()
	var _colours := PackedColorArray()
	var _triangles := PackedInt32Array()

	func add(edge: PackedVector2Array, inside: Vector2, colour: Color, pixel: float) -> void:
		var clear := Color(colour, 0.0)
		for i in edge.size() - 1:
			var a := edge[i]
			var b := edge[i + 1]
			if a.distance_squared_to(b) < 0.0001:
				continue
			var out := (b - a).orthogonal().normalized() * pixel
			if out.dot(a - inside) < 0.0:
				out = -out
			# Opaque edges start half a pixel inside, or pinholes show where ramp and shape do not meet exactly.
			var into := out * (0.5 if colour.a >= 1.0 else 0.0)
			var at := _points.size()
			_points.append_array([a - into, b - into, b + out, a + out])
			_colours.append_array([colour, colour, clear, clear])
			_triangles.append_array([at, at + 1, at + 2, at, at + 2, at + 3])

	func draw(canvas: CanvasItem) -> void:
		if not _triangles.is_empty():
			RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _triangles, _points, _colours)


static func pixel(canvas: CanvasItem) -> float:
	return 1.0 / maxf(canvas.get_global_transform_with_canvas().get_scale().x, 0.01)


## The closed outline of a rectangle with round corners, for feather().
static func rounded(rect: Rect2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var inner := rect.grow(-radius)
	var centres := [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for corner in 4:
		for step in 5:
			points.append(centres[corner] + Vector2.from_angle(PI + corner * PI / 2.0 + step * PI / 8.0) * radius)
	points.append(points[0])
	return points


## A slip of paper lying on the wood, `angle` as it was put down. Words go on it afterwards.
static func slip(canvas: CanvasItem, rect: Rect2, angle := 0.0) -> void:
	var under := Transform2D(angle, rect.get_center())
	var about := Rect2(-rect.size / 2.0, rect.size)
	shadow(canvas, about, 0.0, angle, under)
	nine(canvas, PAPER_SHEET, about, 1.0 / 3.0, 18.0, under)
	var radius := PAPER_CORNER * minf(1.0 / 3.0, minf(about.size.x, about.size.y) / PAPER_SHEET.get_width())
	feather(canvas, rounded(about, radius), Vector2.ZERO, PAPER_EDGE, pixel(canvas))
	canvas.draw_set_transform(Vector2.ZERO)


## A painted block, "violet", "brick" or "tan", sunk when it is pressed. Returns its face, for the words.
static func block(canvas: CanvasItem, rect: Rect2, paint: String, down := false) -> Rect2:
	var face := Rect2(rect.position + Vector2(0, 2 if down else 0), rect.size - Vector2(0, 3))
	shadow(canvas, face, 3.0 if down else 7.0)
	nine(canvas, BLOCKS[paint], face, 1.0 / 3.0, 42.0)
	return face
