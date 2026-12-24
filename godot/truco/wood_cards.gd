extends "res://shared/cards.gd"
## The wood table's cards, direction A: card stock with a big index, suit pictures, the kit's court figures in two
## halves and a lattice back. Pictures from res://art/wood (README.md and CREDITS.md there).

const CARD := preload("res://art/wood/card.png")
const SUIT_STRIP := preload("res://art/wood/suits.png") # d s h c, white
const COURTS := preload("res://art/wood/courts.png") # four bodies and three heads, top halves
const SHADOW_REST := preload("res://art/wood/shadow-rest.png")
const SHADOW_LIFT := preload("res://art/wood/shadow-lift.png")
const FACE := preload("res://fonts/alegreya-sans-800-latin.woff2")
const HEAVY := preload("res://fonts/alegreya-sans-900-latin.woff2")

const RED_INK := Color("e03a30") # already lit (art/wood/README.md)
const BLACK_INK := Color("352e3d")
const BACK_VIOLET := Color("5a469a")
const BACK_LINE := Color("faf6ea")
const FRACTION := 100.0 / 480.0 # card units per unit of the 480 x 672 face the recipes are written in
const ORDER := "dshc"
# Card units (cards.gd, SIZE): where pips and the court figure lie (hub42/a, engine.js face()).
const PIPS := {2: [[1, 0], [1, 1]], 3: [[1, 0], [1, 0.5], [1, 1]], 4: [[0, 0], [2, 0], [0, 1], [2, 1]],
		5: [[0, 0], [2, 0], [1, 0.5], [0, 1], [2, 1]], 6: [[0, 0], [2, 0], [0, 0.5], [2, 0.5], [0, 1], [2, 1]],
		7: [[0, 0], [2, 0], [1, 0.25], [0, 0.5], [2, 0.5], [0, 1], [2, 1]]}
const HALF := Rect2(23.1, 22.7, 53.8, 47.3) # the court figure's upper half; the lower one is it turned round
const PAPER_UNIT := 12.0 / 36.0 * 100.0 / 130.0 # card units per pixel of card.png: 12 units of margin on 130


## A nine-slice picture drawn at its own density: `rect` in the caller's units, `unit` of them to a picture pixel,
## `margin` in picture pixels, `under` the transform already in force.
static func nine(canvas: CanvasItem, picture: Texture2D, rect: Rect2, unit: float, margin: float,
		under := Transform2D.IDENTITY, tint := Color.WHITE) -> void:
	var box := StyleBoxTexture.new()
	box.modulate_color = tint
	box.texture = picture
	box.set_texture_margin_all(margin)
	canvas.draw_set_transform_matrix(under * Transform2D(0.0, Vector2.ONE * unit, 0.0, Vector2.ZERO))
	canvas.draw_style_box(box, Rect2(rect.position / unit, rect.size / unit))
	canvas.draw_set_transform_matrix(under)


func _paint(canvas: CanvasItem, card: String, pixels: float) -> void:
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var what := parse(card)
	if what["kind"] != "french":
		_back_of(canvas)
		return
	nine(canvas, CARD, Rect2(Vector2.ZERO, SIZE), PAPER_UNIT, 36.0)
	var rank: String = what["rank"]
	var suit: String = what["suit"]
	var ink := RED_INK if suit == "d" or suit == "h" else BLACK_INK
	if rank in ["J", "Q", "K"]:
		_figure(canvas, rank, suit)
		_figure_turned(canvas, rank, suit)
	elif rank == "A":
		_suit(canvas, suit, SIZE / 2.0, 52.0, ink, false)
	else:
		for spot: Array in PIPS[int(rank)]:
			var at := Vector2(50.0 + (spot[0] - 1) * 17.5, 70.0 + (spot[1] - 0.5) * 87.5)
			_suit(canvas, suit, at, 20.0, ink, spot[1] > 0.5)
	_index(canvas, rank, suit, ink, pixels, Transform2D.IDENTITY)
	_index(canvas, rank, suit, ink, pixels, Transform2D(PI, SIZE))


## Rank over suit in a corner; `corner` turns it round for the far one.
func _index(canvas: CanvasItem, rank: String, suit: String, ink: Color, pixels: float, corner: Transform2D) -> void:
	var size := maxi(1, roundi(28.0 * pixels))
	var width := FACE.get_string_size(rank, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / pixels
	# Lettered at the pixels of the texture and scaled back, so that it is sharp.
	canvas.draw_set_transform_matrix(corner * Transform2D(0.0, Vector2.ONE / pixels, 0.0, Vector2(12.0 - width / 2.0, 24.0)))
	canvas.draw_string(FACE, Vector2.ZERO, rank, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	canvas.draw_set_transform_matrix(corner)
	_suit(canvas, suit, Vector2(12.1, 33.0), 16.0, ink, false)
	canvas.draw_set_transform(Vector2.ZERO)


func _suit(canvas: CanvasItem, suit: String, at: Vector2, size: float, ink: Color, turned: bool) -> void:
	var cell := Vector2(SUIT_STRIP.get_width() / 4.0, SUIT_STRIP.get_height())
	var box := Rect2(at - Vector2.ONE * size / 2.0, Vector2.ONE * size)
	var source := Rect2(Vector2(cell.x * ORDER.find(suit), 0), cell)
	if turned:
		box = Rect2(box.position + box.size, -box.size)
	canvas.draw_texture_rect_region(SUIT_STRIP, box, source, ink)


## Where the figures lie in courts.png: the one place that knows its layout. A body, then its head on it.
func _figure(canvas: CanvasItem, rank: String, suit: String) -> void:
	var body := Rect2(212.0 * ORDER.find(suit), 0, 212, 187)
	var head := Rect2(113.0 * "JQK".find(rank), 191, 109, 82)
	var unit := HALF.size.x / body.size.x # card units per picture pixel
	canvas.draw_texture_rect_region(COURTS, HALF, body)
	canvas.draw_texture_rect_region(COURTS, Rect2(HALF.position + Vector2(81, 3) * unit, head.size * unit), head)


## The same figure turned round about the middle of its foot.
func _figure_turned(canvas: CanvasItem, rank: String, suit: String) -> void:
	canvas.draw_set_transform(Vector2(HALF.get_center().x, HALF.end.y) * 2.0, PI)
	_figure(canvas, rank, suit)
	canvas.draw_set_transform(Vector2.ZERO)


## A violet lattice on the paper (art/wood/README.md, "The back").
func _back_of(canvas: CanvasItem) -> void:
	nine(canvas, CARD, Rect2(Vector2.ZERO, SIZE), PAPER_UNIT, 36.0)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * FRACTION)
	var box := StyleBoxFlat.new()
	box.bg_color = BACK_VIOLET
	box.set_corner_radius_all(14)
	var field := Rect2(30, 30, 420, 612)
	canvas.draw_style_box(box, field)
	for at in range(-612, 480 + 612, 42): # both ways, each line cut to the field
		for way: int in [1, -1]:
			var from := Vector2(at, field.position.y)
			var to := from + Vector2(way * field.size.y, field.size.y)
			var cut := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([from, to]),
					PackedVector2Array([field.position, Vector2(field.end.x, field.position.y), field.end,
					Vector2(field.position.x, field.end.y)]))
			for piece: PackedVector2Array in cut:
				canvas.draw_polyline(piece, BACK_LINE, 5.0, true)
	for row in range(1, 15):
		for x in range(1, 12):
			var dot := Vector2((x - (0.5 if row % 2 == 0 else 0.0)) * 42.0, 9.0 + row * 42.0)
			if field.grow(-8.0).has_point(dot):
				canvas.draw_circle(dot, 5.0, BACK_LINE, true, -1.0, true)
	box.draw_center = false
	box.border_color = BACK_VIOLET
	box.set_border_width_all(5)
	box.set_corner_radius_all(20)
	canvas.draw_style_box(box, Rect2(20, 20, 440, 632))
	canvas.draw_set_transform(Vector2.ZERO)


## The one window of the table, upper left: every shadow falls right and down, further the higher the card is.
func shadow(canvas: CanvasItem, rect: Rect2, lift: float, turned: float, under := Transform2D.IDENTITY) -> void:
	var high := lift * 14.0
	var offset := Vector2(2.0, 2.0).max(Vector2(0.65, 0.61) * high).rotated(-turned)
	var at := Rect2(rect.position + offset, rect.size)
	if lift > 0.5: # density 1, 28 units of it outside the shape
		nine(canvas, SHADOW_LIFT, at.grow(28.0), 1.0, 44.0, under)
	else: # density 2, 8 units outside
		nine(canvas, SHADOW_REST, at.grow(8.0), 0.5, 48.0, under)
