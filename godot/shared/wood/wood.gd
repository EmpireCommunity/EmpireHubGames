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


## A slip of paper lying on the wood, `angle` as it was put down. Words go on it afterwards.
static func slip(canvas: CanvasItem, rect: Rect2, angle := 0.0) -> void:
	var under := Transform2D(angle, rect.get_center())
	var about := Rect2(-rect.size / 2.0, rect.size)
	shadow(canvas, about, 0.0, angle, under)
	nine(canvas, PAPER_SHEET, about, 1.0 / 3.0, 18.0, under)
	canvas.draw_set_transform(Vector2.ZERO)


## A painted block, "violet", "brick" or "tan", sunk when it is pressed. Returns its face, for the words.
static func block(canvas: CanvasItem, rect: Rect2, paint: String, down := false) -> Rect2:
	var face := Rect2(rect.position + Vector2(0, 2 if down else 0), rect.size - Vector2(0, 3))
	shadow(canvas, face, 3.0 if down else 7.0)
	nine(canvas, BLOCKS[paint], face, 1.0 / 3.0, 42.0)
	return face
