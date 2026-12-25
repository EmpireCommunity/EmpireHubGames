extends RefCounted
## What capote says without being asked: lives, the bid against the tricks won, and the order of the cards.
## The table lends its pen (`_text`, `_text_width`); colours and paper are the wood table's.

const Wood := preload("res://shared/wood/wood.gd")
const HEART := preload("res://capote/heart.png") # Kenney Board Game Icons (CC0), white, tinted here
const BROKEN := preload("res://capote/heart-broken.png")
const SUITS := preload("res://shared/wood/suits.png") # d s h c, white
const RANKS := "4567QJKA23" # weakest first, as games/truco/rules/src/cards.ts has them
const MANILHAS := "dshc" # ouros, espadas, copas, paus: weakest first


## Where a card stands, weak to strong: its rank, or above every rank when it is a manilha, by its suit.
static func strength(card: String, manilha: String) -> int:
	if card[0] == manilha:
		return RANKS.length() + MANILHAS.find(card[1])
	return RANKS.find(card[0])


## A heart a life left, a broken one a life lost. With one left it stands on brick.
static func lives(canvas: CanvasItem, at: Vector2, left: int, limit: int, size: float, alpha: float) -> void:
	var step := size + 2.0
	var start := at.x - step * limit / 2.0 + step / 2.0
	if left == 1:
		var band := StyleBoxFlat.new()
		band.bg_color = Color(Wood.BRICK, alpha)
		band.set_corner_radius_all(6)
		canvas.draw_style_box(band, Rect2(at.x - step * limit / 2.0 - 5.0, at.y - size / 2.0 - 3.0, step * limit + 10.0, size + 6.0))
	for i in limit:
		var whole := i < left
		var ink: Color = Wood.PAPER if left == 1 else Wood.BRICK if whole else Color(Wood.SOFT_INK, 0.55)
		canvas.draw_texture_rect(HEART if whole else BROKEN, Rect2(Vector2(start + i * step, at.y) - Vector2.ONE * size / 2.0,
				Vector2.ONE * size), false, Color(ink, ink.a * alpha))


## -1 still missing, 0 made, 1 already over.
static func state(bid: int, taken: int) -> int:
	return signi(taken - bid)


static func words(bid: int, taken: int) -> String:
	var off := absi(bid - taken)
	if taken < bid:
		return ("falta %d" if off == 1 else "faltam %d") % off
	return "certo" if taken == bid else "passou %d" % off


static func check(canvas: CanvasItem, at: Vector2, size: float, ink: Color) -> void:
	canvas.draw_polyline(PackedVector2Array([at + Vector2(-0.5, 0.0) * size, at + Vector2(-0.12, 0.38) * size,
			at + Vector2(0.55, -0.4) * size]), ink, maxf(2.0, size * 0.22), true)


static func cross(canvas: CanvasItem, at: Vector2, size: float, ink: Color) -> void:
	for side: float in [1.0, -1.0]:
		canvas.draw_line(at + Vector2(-0.4, -0.4 * side) * size, at + Vector2(0.4, 0.4 * side) * size, ink,
				maxf(2.0, size * 0.22), true)


## Direction A, "fichas": a little card a trick bid, filled as it is won; a trick too many is a brick card with a cross.
static func bet_cards(canvas: CanvasItem, table: Node2D, at: Vector2, bid: int, taken: int, k := 1.0) -> void:
	var size := Vector2(15, 20) * k
	var count := maxi(maxi(bid, taken), 1)
	var mark := 18.0 * k if state(bid, taken) == 0 else 0.0
	var left := at.x - (count * (size.x + 3.0) - 3.0 + mark) / 2.0
	for i in count:
		var box := Rect2(Vector2(left + i * (size.x + 3.0), at.y - size.y / 2.0), size)
		if i >= bid and i >= taken: # nothing bid: the place says so
			canvas.draw_rect(box, Wood.SOFT_INK, false, 1.5)
			table._text(canvas, box.get_center(), "0", 14.0 * k, Wood.SOFT_INK)
		elif i >= bid: # over
			canvas.draw_rect(box, Wood.BRICK)
			cross(canvas, box.get_center(), 11.0 * k, Wood.PAPER)
		elif i < taken:
			canvas.draw_rect(box, Wood.CHOICE)
			canvas.draw_rect(box.grow(-3.0), Wood.PAPER, false, 1.0)
		else: # still to win: an empty, dashed place
			var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
			for side in 4:
				canvas.draw_dashed_line(corners[side], corners[(side + 1) % 4], Wood.CHOICE, 1.5, 4.0)
	if mark > 0.0:
		check(canvas, Vector2(left + count * (size.x + 3.0) + 6.0 * k, at.y), 13.0 * k, Wood.CHOICE)


## Direction B, "placar": won over bid in one mark whose shape is the state: dashed ring missing, full disc made,
## brick square over.
static func bet_badge(canvas: CanvasItem, table: Node2D, at: Vector2, bid: int, taken: int, radius := 17.0) -> void:
	var now := state(bid, taken)
	var figure := "%d/%d" % [taken, bid]
	if now < 0:
		for i in 12:
			canvas.draw_arc(at, radius, i * TAU / 12.0, (i + 0.6) * TAU / 12.0, 6, Wood.CHOICE, 2.0, true)
		table._text(canvas, at, figure, 17.0, Wood.INK)
	elif now == 0:
		canvas.draw_circle(at, radius + 1.0, Wood.CHOICE, true, -1.0, true)
		table._text(canvas, at, figure, 17.0, Wood.PAPER)
		var corner := at + Vector2(radius, -radius * 0.6)
		canvas.draw_circle(corner, 8.0, Wood.PAPER, true, -1.0, true)
		check(canvas, corner, 9.0, Wood.CHOICE)
	else:
		canvas.draw_rect(Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), Wood.BRICK)
		table._text(canvas, at, figure, 17.0, Wood.PAPER)
		var corner := at + Vector2(radius, -radius * 0.8)
		canvas.draw_circle(corner, 8.0, Wood.PAPER, true, -1.0, true)
		cross(canvas, corner, 10.0, Wood.BRICK)


## The order of the cards, weak to strong: the ranks, then the four manilhas. Filled: in this person's own hand;
## framed: on the table. It reads nothing else, so it cannot tell what anyone holds.
static func strip(canvas: CanvasItem, table: Node2D, box: Rect2, manilha: String, mine: Array, played: Array) -> void:
	Wood.slip(canvas, box, 0.004)
	var labelled := box.size.x > 300.0
	var edge := 50.0 if labelled else 6.0
	var ranks := RANKS.replace(manilha, "")
	var cell := (box.size.x - edge * 2.0 - 6.0) / (ranks.length() + 4)
	var middle := box.get_center().y
	if not labelled: # a narrow strip says it above the cells
		middle += 11.0
		table._text(canvas, Vector2(box.position.x + 30.0, box.position.y + 12.0), "fraco", 17.0, Wood.INK)
		table._text(canvas, Vector2(box.end.x - 30.0, box.position.y + 12.0), "forte", 17.0, Wood.BRICK)
	if labelled:
		table._text(canvas, Vector2(box.position.x + 27.0, middle), "fraco", 17.0, Wood.INK)
		table._text(canvas, Vector2(box.end.x - 27.0, middle), "forte", 17.0, Wood.BRICK)
	var x := box.position.x + edge
	var high := minf(box.size.y - (6.0 if labelled else 28.0), 40.0)
	var backing := Rect2(x + ranks.length() * cell + 4.0, middle - high / 2.0 - 2.0, cell * 4 + 2.0, high + 4.0)
	canvas.draw_rect(backing, Color(Wood.BRICK, 0.16))
	for i in ranks.length() + 4:
		var rank := ranks[i] if i < ranks.length() else manilha
		var suit := "" if i < ranks.length() else MANILHAS[i - ranks.length()]
		var held := mine.any(func(card: String) -> bool: return card[0] == rank and (suit == "" or card[1] == suit))
		var down := played.any(func(card: String) -> bool: return card[0] == rank and (suit == "" or card[1] == suit))
		var at := Rect2(x + i * cell + (6.0 if suit != "" else 0.0), middle - high / 2.0, cell - 1.0, high)
		if held:
			canvas.draw_rect(at, Wood.CHOICE)
		if down:
			canvas.draw_rect(at.grow(-0.5), Wood.BRICK, false, 2.0)
		var ink: Color = Wood.PAPER if held else Wood.INK
		if suit == "":
			table._text(canvas, at.get_center(), rank, 16.0 if high <= 28.0 else 20.0, ink)
		else:
			var side := minf(cell - 4.0, 17.0)
			var part := Vector2(SUITS.get_width() / 4.0, SUITS.get_height())
			var red := suit == "d" or suit == "h"
			table._text(canvas, at.get_center() - Vector2(0, 7), rank, 11.0, ink)
			canvas.draw_texture_rect_region(SUITS, Rect2(at.get_center() + Vector2(-side / 2.0, -1.0), Vector2.ONE * side),
					Rect2(Vector2(part.x * MANILHAS.find(suit), 0), part),
					Wood.PAPER if held else Wood.BRICK if red else Wood.INK)
