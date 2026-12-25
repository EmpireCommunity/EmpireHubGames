extends "res://shared/cards.gd"
## The wood table's cards, direction A: card stock with a big index, suit pictures, the kit's court figures in two
## halves and a lattice back. Pictures from res://art/wood (README.md and CREDITS.md there).

const Wood := preload("res://shared/wood/wood.gd")
const CARD := preload("res://shared/wood/card.png")
const SUIT_STRIP := preload("res://shared/wood/suits.png") # d s h c, white
const FIGURES_SHEET := preload("res://shared/wood/figures.png") # J Q K, one bust each

const RED_INK := Color("e03a30") # already lit (shared/wood/README.md)
const BLACK_INK := Color("352e3d")
const BACK_VIOLET := Color("5a469a")
const BACK_LINE := Color("faf6ea")
const FRACTION := 100.0 / 480.0 # card units per unit of the 480 x 672 face the recipes are written in
const ORDER := "dshc"
const CORNER := 0.062 # of the width: card.png's round corner
# Card units (cards.gd, SIZE): where pips and the court figure lie (hub42/a, engine.js face()).
const PIPS := {2: [[1, 0], [1, 1]], 3: [[1, 0], [1, 0.5], [1, 1]], 4: [[0, 0], [2, 0], [0, 1], [2, 1]],
		5: [[0, 0], [2, 0], [1, 0.5], [0, 1], [2, 1]], 6: [[0, 0], [2, 0], [0, 0.5], [2, 0.5], [0, 1], [2, 1]],
		7: [[0, 0], [2, 0], [1, 0.25], [0, 0.5], [2, 0.5], [0, 1], [2, 1]]}
# The court figure's panel and its one large suit, in card units (shared/wood/README.md).
const PANEL_AT := Rect2(26.0 * FRACTION, 208.0 * FRACTION, 428.0 * FRACTION, 438.0 * FRACTION)
const BIG_SUIT := Vector2(380.0 * FRACTION, 118.0 * FRACTION)
const PAPER_UNIT := 12.0 / 36.0 * 100.0 / 130.0 # card units per pixel of card.png: 12 units of margin on 130


func _paint(canvas: CanvasItem, card: String, pixels: float) -> void:
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var what := parse(card)
	if what["kind"] in ["discard", "wild"]: # that game's cards are its own: colour, sign and value
		paint(canvas, card, pixels)
		return
	if what["kind"] != "french":
		_back_of(canvas)
		return
	Wood.nine(canvas, CARD, Rect2(Vector2.ZERO, SIZE), PAPER_UNIT, 36.0)
	var rank: String = what["rank"]
	var suit: String = what["suit"]
	var ink := RED_INK if suit == "d" or suit == "h" else BLACK_INK
	if rank in ["J", "Q", "K"]:
		_figure(canvas, rank)
		_suit(canvas, suit, BIG_SUIT, 150.0 * FRACTION, ink, false)
	elif rank == "A":
		_suit(canvas, suit, SIZE / 2.0, 52.0, ink, false)
	else:
		for spot: Array in PIPS[int(rank)]:
			var at := Vector2(50.0 + (spot[0] - 1) * 17.5, 70.0 + (spot[1] - 0.5) * 87.5)
			_suit(canvas, suit, at, 20.0, ink, spot[1] > 0.5)
	_index(canvas, rank, suit, ink, pixels, Transform2D.IDENTITY)
	if not rank in ["J", "Q", "K"]: # a bust has one way up
		_index(canvas, rank, suit, ink, pixels, Transform2D(PI, SIZE))


## Rank over suit in a corner; `corner` turns it round for the far one.
func _index(canvas: CanvasItem, rank: String, suit: String, ink: Color, pixels: float, corner: Transform2D) -> void:
	var size := maxi(1, roundi(28.0 * pixels))
	var width := Wood.FACE.get_string_size(rank, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / pixels
	# Lettered at the pixels of the texture and scaled back, so that it is sharp.
	canvas.draw_set_transform_matrix(corner * Transform2D(0.0, Vector2.ONE / pixels, 0.0, Vector2(12.0 - width / 2.0, 24.0)))
	canvas.draw_string(Wood.FACE, Vector2.ZERO, rank, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	canvas.draw_set_transform_matrix(corner)
	_suit(canvas, suit, Vector2(12.1, 33.0), 16.0, ink, false)
	canvas.draw_set_transform(Vector2.ZERO)


func _suit(canvas: CanvasItem, suit: String, at: Vector2, size: float, ink: Color, turned: bool) -> void:
	var cell := Vector2(SUIT_STRIP.get_width() / 4.0, SUIT_STRIP.get_height())
	var box := Rect2(at - Vector2.ONE * size / 2.0, Vector2.ONE * size)
	var source := Rect2(Vector2(cell.x * ORDER.find(suit), 0), cell)
	if turned:
		box = Rect2(box.position, -box.size) # a negative size flips in place
	canvas.draw_texture_rect_region(SUIT_STRIP, box, source, ink)


## The bust of a rank in figures.png, the one place that knows its layout, in its ruled panel.
func _figure(canvas: CanvasItem, rank: String) -> void:
	var source := Rect2(352.0 * "JQK".find(rank), 0, 348, 356)
	canvas.draw_texture_rect_region(FIGURES_SHEET, PANEL_AT, source)
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = BLACK_INK
	line.set_border_width_all(maxi(1, roundi(4.0 * FRACTION)))
	line.set_corner_radius_all(roundi(14.0 * FRACTION))
	canvas.draw_style_box(line, PANEL_AT)


## A violet lattice on the paper (shared/wood/README.md, "The back").
func _back_of(canvas: CanvasItem) -> void:
	Wood.nine(canvas, CARD, Rect2(Vector2.ZERO, SIZE), PAPER_UNIT, 36.0)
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


func smooth(canvas: CanvasItem, rect: Rect2, tint: Color) -> void:
	Wood.feather(canvas, Wood.rounded(rect, rect.size.x * CORNER), rect.get_center(), Wood.PAPER_EDGE * tint,
			Wood.pixel(canvas))


func shadow(canvas: CanvasItem, rect: Rect2, lift: float, turned: float, under := Transform2D.IDENTITY) -> void:
	Wood.shadow(canvas, rect, lift * 14.0, turned, under)
