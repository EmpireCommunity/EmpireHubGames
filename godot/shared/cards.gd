extends Node
## The cards of the card games, drawn in code: French faces, the back and the faces of the discard game.
## A card is "<rank><suit>" ("7d", "10h"), "<colour>-<value>" ("2-7", "0-skip"), "wild", "wild4", or "" for the back.
## As a node it bakes each card into a texture once per size; the paint functions work on any canvas item.

const SIZE := Vector2(100, 140) # card units: everything below is drawn in this box, from its top left
const RADIUS := 10.0
const OVERSAMPLE := 2.0 # baked larger and shown smaller: the edges come out smooth
const BAKE_MAX := 640.0 # pixels of width, the most a texture takes

const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["d", "s", "h", "c"]
const VALUES := ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "skip", "reverse", "draw2"]

# The hub's purple night with gold.
const PAPER := Color("f8f5fc")
const EDGE := Color("7f6cac")
const RED := Color("b3202e")
const BLACK := Color("1e1730")
const NIGHT := Color("2a1d4a")
const NIGHT_LINE := Color("5b3e96")
const GOLD := Color("d4af37")
const GOLD_SOFT := Color("f0d77a")
const CREAM := Color("fbf6e6")
const INK := Color("14101c")

# The court figures (res://art, CREDITS.md there): four greys that take the suit's colour. The black suits take a
# pale violet, as their own ink would swallow the drawing.
const FIGURES := {"J": preload("res://art/jack.png"), "Q": preload("res://art/queen.png"),
		"K": preload("res://art/king.png")}
const FIGURE_SCALE := 48.0 / 304.0 # card units per pixel of the art: the king, the widest, fills the field
const TINT_RED := Color("ff6b72")
const TINT_BLACK := Color("b6aee0")

## The four colours of the discard game, in the order of the contract: leaf, drop, sun, flame.
const COLOURS := [Color("17794a"), Color("2457b8"), Color("e07b10"), Color("b9322a")]
const COLOUR_NAMES := ["Folha", "Gota", "Sol", "Chama"]

var _unit := 1.0
var _made := {} # card and width -> SubViewport


## {kind: "french"|"discard"|"wild"|"back"|"", rank, suit, colour, value}; kind "" for anything else.
static func parse(card: String) -> Dictionary:
	if card.is_empty():
		return {"kind": "back"}
	if card == "wild" or card == "wild4":
		return {"kind": "wild", "value": card}
	var dash := card.find("-")
	if dash >= 0:
		var colour := card.left(dash)
		var value := card.substr(dash + 1)
		if colour.length() == 1 and "0123".contains(colour) and VALUES.has(value):
			return {"kind": "discard", "colour": colour.to_int(), "value": value}
		return {"kind": ""}
	var rank := card.left(card.length() - 1)
	var suit := card.right(1)
	if RANKS.has(rank) and SUITS.has(suit):
		return {"kind": "french", "rank": rank, "suit": suit}
	return {"kind": ""}


# --- the cache ----------------------------------------------------------------

## unit: pixels of the canvas per table unit. True when the textures had to be dropped.
func fit(unit: float) -> bool:
	if is_equal_approx(unit, _unit):
		return false
	_unit = unit
	for view: SubViewport in _made.values():
		view.queue_free()
	_made.clear()
	return true


## Drops the faces no card shows any more. shown: the keys the cards on the table last drew. Backs are few and are
## drawn straight on the table as well, so they stay.
func keep(shown: Dictionary) -> void:
	for key: String in _made.keys():
		if not shown.has(key) and not key.begins_with(" "):
			_made[key].queue_free()
			_made.erase(key)


## {texture, key}: this card for a place this wide, in table units.
func face(card: String, width: float) -> Dictionary:
	var key := "%s %.1f" % [card, width]
	if not _made.has(key):
		_made[key] = _bake(card, minf(width * _unit * OVERSAMPLE, BAKE_MAX) / SIZE.x)
	var view: SubViewport = _made[key]
	return {"texture": view.get_texture(), "key": key}


func _bake(card: String, pixels: float) -> SubViewport:
	var view := SubViewport.new()
	view.disable_3d = true
	view.transparent_bg = true
	view.size = Vector2i((SIZE * pixels).round()).max(Vector2i(2, 2))
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var paper := Node2D.new()
	paper.scale = Vector2(view.size) / SIZE
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS # the figures are far larger than a card
	paper.draw.connect(func() -> void: _paint(paper, card, pixels))
	view.add_child(paper)
	add_child(view)
	return view


## What a baked face shows. A table with a skin of its own overrides it, and the shadow below.
func _paint(canvas: CanvasItem, card: String, pixels: float) -> void:
	paint(canvas, card, pixels)


## The shadow under a card as it is drawn on the table: `lift` 0 rests on it, 1 is held above it, a longer one.
## `turned` is the card's own rotation, as the light does not turn with it.
func shadow(canvas: CanvasItem, rect: Rect2, lift: float, turned: float, _under := Transform2D.IDENTITY) -> void:
	var drop := Vector2(1.5, 2.5).lerp(Vector2(6, 11), lift).rotated(-turned)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, lerpf(0.45, 0.3, lift))
	box.set_corner_radius_all(maxi(1, roundi(rect.size.x * RADIUS / SIZE.x)))
	canvas.draw_style_box(box, Rect2(rect.position + drop, rect.size))


# --- the cards ----------------------------------------------------------------

## Draws a whole card at (0, 0)..SIZE. pixels: of the target per card unit, so that text is rasterized at its
## own size. A card that cannot be read is drawn as a back.
static func paint(canvas: CanvasItem, card: String, pixels: float) -> void:
	var what := parse(card)
	match what["kind"]:
		"french":
			_french(canvas, what["rank"], what["suit"], pixels)
		"discard":
			_discard(canvas, what["colour"], what["value"], pixels)
		"wild":
			_wild(canvas, what["value"] == "wild4", pixels)
		_:
			_back(canvas)


static func _french(canvas: CanvasItem, rank: String, suit: String, pixels: float) -> void:
	var ink: Color = RED if suit == "d" or suit == "h" else BLACK
	_plate(canvas, PAPER, EDGE, 2.0)
	match rank:
		"J", "Q", "K":
			_court(canvas, rank, suit, ink)
		"A":
			canvas.draw_arc(Vector2(55, 82), 33.0, 0.0, TAU, 48, GOLD, 3.0, true)
			symbol(canvas, suit, Vector2(55, 82), 42.0, ink)
		_:
			symbol(canvas, suit, Vector2(57, 88), 58.0, ink)
	# The index: large, in the corner that stays visible when cards overlap.
	var size := 36.0 if rank.length() > 1 else 44.0
	_word(canvas, Vector2(22, 27), rank, size, ink, pixels)
	symbol(canvas, suit, Vector2(22, 60), 24.0, ink)


## Jack, queen and king: a gold framed field with the suit at its head and the figure standing at its foot.
static func _court(canvas: CanvasItem, rank: String, suit: String, ink: Color) -> void:
	var field := Rect2(42, 22, 50, 106)
	_round(canvas, field, 8.0, Color(GOLD, 0.16))
	_outline(canvas, field, 8.0, GOLD, 2.5)
	symbol(canvas, suit, Vector2(67, 39), 22.0, ink)
	# One scale for the three, so that the king stays the broadest.
	var art: Texture2D = FIGURES[rank]
	var size := art.get_size() * FIGURE_SCALE
	var foot := Vector2(field.get_center().x, field.end.y - 1.5)
	canvas.draw_texture_rect(art, Rect2(foot - Vector2(size.x / 2.0, size.y), size), false,
			TINT_RED if ink == RED else TINT_BLACK)


static func _back(canvas: CanvasItem) -> void:
	_plate(canvas, PAPER, EDGE, 2.0)
	var field := Rect2(5, 5, 90, 130)
	_round(canvas, field, 7.0, NIGHT)
	# A lattice, clipped to the field by drawing each line between its sides.
	var inner := field.grow(-5.0)
	for offset in range(-120, 130, 18):
		_clipped_line(canvas, inner, offset, 1.0, NIGHT_LINE)
		_clipped_line(canvas, inner, offset, -1.0, NIGHT_LINE)
	_outline(canvas, inner, 5.0, GOLD, 2.0)
	var middle := SIZE / 2.0
	canvas.draw_circle(middle, 23.0, NIGHT)
	canvas.draw_arc(middle, 23.0, 0.0, TAU, 48, GOLD, 3.0, true)
	crown(canvas, middle, 27.0, GOLD)


## One diagonal of the lattice: y - centre = slope * (x - centre - offset), kept inside the rect.
static func _clipped_line(canvas: CanvasItem, rect: Rect2, offset: float, slope: float, color: Color) -> void:
	var middle := rect.get_center()
	var x_at := func(y: float) -> float: return middle.x + offset + (y - middle.y) / slope
	var top: float = x_at.call(rect.position.y)
	var bottom: float = x_at.call(rect.end.y)
	var from := maxf(rect.position.x, minf(top, bottom))
	var to := minf(rect.end.x, maxf(top, bottom))
	if to <= from:
		return
	var y_at := func(x: float) -> float: return middle.y + slope * (x - middle.x - offset)
	canvas.draw_line(Vector2(from, y_at.call(from)), Vector2(to, y_at.call(to)), color, 1.6, true)


static func _discard(canvas: CanvasItem, colour: int, value: String, pixels: float) -> void:
	var ground: Color = COLOURS[colour]
	var mark: Color = INK if colour == 2 else Color.WHITE # the sun is light: dark on it
	_plate(canvas, PAPER, EDGE, 2.0)
	_round(canvas, Rect2(5, 5, 90, 130), 7.0, ground)
	var centre := Rect2(19, 34, 62, 78)
	_round(canvas, centre, 14.0, CREAM)
	var deep: Color = INK if colour == 2 else ground.darkened(0.15)
	_value(canvas, Vector2(50, 73), value, 1.0, deep, pixels)
	colour_symbol(canvas, colour, Vector2(79, 20), 24.0, mark, ground)
	_value(canvas, Vector2(22, 20), value, 0.42, mark, pixels)
	# Also under the value: in a tight hand the left edge is all that shows, and the shape must show with it.
	colour_symbol(canvas, colour, Vector2(13, 43), 15.0, mark, ground)
	colour_symbol(canvas, colour, Vector2(50, 123), 17.0, mark, ground)


static func _wild(canvas: CanvasItem, four: bool, pixels: float) -> void:
	_plate(canvas, PAPER, EDGE, 2.0)
	_round(canvas, Rect2(5, 5, 90, 130), 7.0, INK)
	_outline(canvas, Rect2(10, 10, 80, 120), 5.0, GOLD, 2.0)
	# The four symbols round a centre, each on its own colour: a compass, told apart by shape.
	var at := Vector2(50, 70) if not four else Vector2(50, 56)
	var reach := 24.0 if not four else 20.0
	var spots := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	for i in 4:
		var spot: Vector2 = at + spots[i] * reach * 1.12
		canvas.draw_circle(spot, reach * 0.68, COLOURS[i], true, -1.0, true)
		colour_symbol(canvas, i, spot, reach * 0.92, INK if i == 2 else Color.WHITE, COLOURS[i])
	if four:
		_word(canvas, Vector2(50, 110), "+4", 34.0, GOLD_SOFT, pixels)
		_word(canvas, Vector2(22, 22), "+4", 19.0, GOLD_SOFT, pixels)
	else:
		_word(canvas, Vector2(50, 118), "COR", 16.0, GOLD_SOFT, pixels)


## The value of a discard card, `scale` 1 in the middle of it.
static func _value(canvas: CanvasItem, at: Vector2, value: String, scale: float, color: Color, pixels: float) -> void:
	match value:
		"skip": # jump over: two arrows and a wall
			for x: float in [-23.0, -3.0]:
				canvas.draw_colored_polygon(Transform2D(0.0, Vector2.ONE * scale, 0.0, at)
						* PackedVector2Array([Vector2(x, -19), Vector2(x + 20, 0), Vector2(x, 19)]), color)
			canvas.draw_rect(Rect2(at + Vector2(17, -19) * scale, Vector2(7, 38) * scale), color)
		"reverse": # two arrows, one each way
			for side: float in [1.0, -1.0]:
				var arrow := PackedVector2Array([Vector2(-22, -15), Vector2(4, -15), Vector2(4, -24),
						Vector2(24, -10), Vector2(4, 4), Vector2(4, -5), Vector2(-22, -5)])
				canvas.draw_colored_polygon(
						Transform2D(0.0, Vector2.ONE * scale * side, 0.0, at + Vector2(0, 2) * side * scale) * arrow, color)
		"draw2":
			_word(canvas, at, "+2", 40.0 * scale * (1.0 if scale == 1.0 else 1.2), color, pixels)
		_:
			var size := 62.0 * scale * (1.0 if scale == 1.0 else 1.15)
			_word(canvas, at, value, size, color, pixels)
			if value == "6" or value == "9": # told apart when turned
				canvas.draw_rect(Rect2(at + Vector2(-13, 27) * scale, Vector2(26, 5) * scale), color)


# --- symbols ------------------------------------------------------------------

## A French suit centred on `at`, `size` high.
static func symbol(canvas: CanvasItem, suit: String, at: Vector2, size: float, color: Color) -> void:
	var place := Transform2D(0.0, Vector2.ONE * size, 0.0, at)
	match suit:
		"d":
			var points := PackedVector2Array()
			var corners := [Vector2(0, -0.5), Vector2(0.4, 0), Vector2(0, 0.5), Vector2(-0.4, 0)]
			for i in 4:
				var from: Vector2 = corners[i]
				var to: Vector2 = corners[(i + 1) % 4]
				var bend := (from + to) / 2.0 * 0.78 # sides curving in
				for step in 8:
					var t := step / 8.0
					points.append(from.lerp(bend, t).lerp(bend.lerp(to, t), t))
			canvas.draw_colored_polygon(place * points, color)
		"h":
			canvas.draw_colored_polygon(place * _heart(1.0), color)
		"s":
			canvas.draw_colored_polygon(place * (Transform2D(PI, Vector2(0, -0.08)) * _heart(0.84)), color)
			canvas.draw_colored_polygon(place * _stem(), color)
		"c":
			for lobe: Vector2 in [Vector2(0, -0.25), Vector2(-0.245, 0.1), Vector2(0.245, 0.1)]:
				canvas.draw_circle(at + lobe * size, 0.235 * size, color, true, -1.0, true)
			canvas.draw_circle(at + Vector2(0, 0.04) * size, 0.12 * size, color)
			canvas.draw_colored_polygon(place * _stem(), color)


static func _stem() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-0.035, 0.08), Vector2(0.035, 0.08), Vector2(0.07, 0.32), Vector2(0.19, 0.5),
			Vector2(-0.19, 0.5), Vector2(-0.07, 0.32)])


static func _heart(height: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 48:
		var t := TAU * i / 48.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		points.append(Vector2(x / 32.0, (y - 2.5) / 29.0) * height)
	return points


## The symbol of a discard colour. ground: what is behind it, for the lines cut into it.
static func colour_symbol(canvas: CanvasItem, colour: int, at: Vector2, size: float, color: Color,
		ground: Color) -> void:
	var place := Transform2D(0.0, Vector2.ONE * size, 0.0, at)
	match colour:
		0: # leaf, pointed at both ends, with its veins and stalk
			var leaf := PackedVector2Array()
			for i in 13: # one side from the tip to the stalk, the other back
				var t := i / 12.0
				leaf.append(Vector2(0.31 * pow(maxf(0.0, sin(PI * t)), 0.9), lerpf(-0.54, 0.32, t)))
			for i in range(11, 0, -1):
				var t := i / 12.0
				leaf.append(Vector2(-0.31 * pow(maxf(0.0, sin(PI * t)), 0.9), lerpf(-0.54, 0.32, t)))
			var tilted := place * Transform2D(0.7, Vector2.ZERO)
			canvas.draw_colored_polygon(tilted * leaf, color)
			canvas.draw_line(tilted * Vector2(0, -0.32), tilted * Vector2(0, 0.33), ground, 0.05 * size, true)
			for y: float in [-0.14, 0.08]:
				for x: float in [-0.19, 0.19]:
					canvas.draw_line(tilted * Vector2(0, y + 0.1), tilted * Vector2(x, y - 0.05), ground, 0.045 * size, true)
			canvas.draw_line(tilted * Vector2(0, 0.3), tilted * Vector2(0, 0.55), color, 0.08 * size, true)
		1: # drop
			var drop := PackedVector2Array([Vector2(0, -0.52)])
			for i in 25:
				var angle := lerpf(-PI / 6.0, PI + PI / 6.0, i / 24.0)
				drop.append(Vector2(cos(angle), sin(angle)) * 0.34 + Vector2(0, 0.16))
			canvas.draw_colored_polygon(place * drop, color)
		2: # sun
			canvas.draw_circle(at, 0.26 * size, color, true, -1.0, true)
			for i in 8:
				var turn := Transform2D(TAU * i / 8.0, Vector2.ZERO)
				canvas.draw_colored_polygon(place * (turn * PackedVector2Array(
						[Vector2(-0.085, -0.31), Vector2(0, -0.52), Vector2(0.085, -0.31)])), color)
		3: # flame
			var flame := PackedVector2Array([Vector2(0.04, -0.52), Vector2(0.14, -0.31), Vector2(0.28, -0.14),
					Vector2(0.36, 0.06), Vector2(0.34, 0.26), Vector2(0.22, 0.43), Vector2(0.02, 0.5),
					Vector2(-0.2, 0.44), Vector2(-0.34, 0.28), Vector2(-0.36, 0.08), Vector2(-0.27, -0.14),
					Vector2(-0.17, -0.02), Vector2(-0.12, -0.24), Vector2(-0.06, -0.38)])
			canvas.draw_colored_polygon(place * flame, color)
			canvas.draw_colored_polygon(place * PackedVector2Array([Vector2(0.01, 0.04), Vector2(0.14, 0.24),
					Vector2(0.11, 0.38), Vector2(0.01, 0.43), Vector2(-0.1, 0.38), Vector2(-0.13, 0.26)]), ground)


## The crown of the back, `width` wide.
static func crown(canvas: CanvasItem, at: Vector2, width: float, color: Color) -> void:
	var place := Transform2D(0.0, Vector2.ONE * width, 0.0, at)
	canvas.draw_colored_polygon(place * PackedVector2Array([Vector2(-0.44, 0.26), Vector2(-0.5, -0.24),
			Vector2(-0.22, 0.0), Vector2(0, -0.34), Vector2(0.22, 0.0), Vector2(0.5, -0.24), Vector2(0.44, 0.26)]), color)
	canvas.draw_rect(Rect2(at + Vector2(-0.44, 0.33) * width, Vector2(0.88, 0.09) * width), color)


# --- shapes and text ----------------------------------------------------------

static func _plate(canvas: CanvasItem, fill: Color, border: Color, width: float) -> void:
	_round(canvas, Rect2(Vector2.ZERO, SIZE), RADIUS, fill)
	_outline(canvas, Rect2(Vector2.ZERO, SIZE), RADIUS, border, width)


static func _round(canvas: CanvasItem, rect: Rect2, radius: float, fill: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(int(radius))
	box.corner_detail = 12
	canvas.draw_style_box(box, rect)


static func _outline(canvas: CanvasItem, rect: Rect2, radius: float, color: Color, width: float) -> void:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = color
	box.set_border_width_all(maxi(1, roundi(width)))
	box.set_corner_radius_all(int(radius))
	box.corner_detail = 12
	canvas.draw_style_box(box, rect)


## Bold text centred on a point, rasterized at `size * pixels`. Leaves the canvas transform reset.
static func _word(canvas: CanvasItem, at: Vector2, text: String, size: float, color: Color, pixels: float) -> void:
	var font := ThemeDB.fallback_font
	var high := maxi(1, roundi(size * pixels))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	canvas.draw_set_transform(at, 0.0, Vector2.ONE / pixels)
	var start := Vector2(-width / 2.0, (font.get_ascent(high) - font.get_descent(high)) / 2.0)
	canvas.draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, high, color)
	canvas.draw_set_transform(Vector2.ZERO)
