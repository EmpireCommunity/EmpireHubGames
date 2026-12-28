extends RefCounted
## What a table with a vira says without being asked: the manilha and the order of the cards. Whose turn, the score
## and what each one holds are on the hub's plates.
## The table lends its pen (`_text`, `_text_width`); colours and paper are the wood table's.

const Wood := preload("res://shared/wood/wood.gd")
const SUITS := preload("res://shared/wood/suits.png") # d s h c, white
const RANKS := "4567QJKA23" # weakest first, as games/truco/rules/src/cards.ts has them
const MANILHAS := "dshc" # ouros, espadas, copas, paus: weakest first
const VIRA_ROOM := 68.0 # of the paper's left, for the card that names the manilha


## Where a card stands, weak to strong: its rank, or above every rank when it is a manilha, by its suit.
static func strength(card: String, manilha: String) -> int:
	if card[0] == manilha:
		return RANKS.length() + MANILHAS.find(card[1])
	return RANKS.find(card[0])


## The paper of the manilha: the card that names it on the left (the table lays it), its rank in words, and the
## order of the cards weak to strong, the ranks and then the four manilhas. Filled: in this person's own hand; framed:
## on the table. It reads nothing else, so it cannot tell what anyone holds. With no manilha yet (a new hand being
## dealt) the paper says nothing of it.
static func panel(canvas: CanvasItem, table: Node2D, box: Rect2, manilha: String, mine: Array, played: Array) -> void:
	Wood.slip(canvas, box, 0.004)
	var x := box.position.x + VIRA_ROOM
	var right := box.end.x - 8.0
	if manilha == "":
		table._text(canvas, Vector2(x, box.position.y + 16.0), "Manilha", 18.0, Wood.INK, -1)
		return
	table._text(canvas, Vector2(x, box.position.y + 16.0), "Manilha é o " + manilha, 18.0, Wood.INK, -1)
	table._text(canvas, Vector2(x, box.position.y + 36.0), "fraco", 14.0, Wood.INK, -1)
	table._text(canvas, Vector2(right, box.position.y + 36.0), "forte", 14.0, Wood.BRICK, 1)
	var ranks := RANKS.replace(manilha, "")
	var cell := (right - x - 4.0) / (ranks.length() + 4)
	var high := box.size.y - 52.0
	var top := box.end.y - high - 6.0
	canvas.draw_rect(Rect2(x + ranks.length() * cell + 2.0, top - 2.0, cell * 4 + 2.0, high + 4.0), Color(Wood.BRICK, 0.16))
	for i in ranks.length() + 4:
		var rank := ranks[i] if i < ranks.length() else manilha
		var suit := "" if i < ranks.length() else MANILHAS[i - ranks.length()]
		var held := mine.any(func(card: String) -> bool: return card[0] == rank and (suit == "" or card[1] == suit))
		var down := played.any(func(card: String) -> bool: return card[0] == rank and (suit == "" or card[1] == suit))
		var at := Rect2(x + i * cell + (4.0 if suit != "" else 0.0), top, cell - 1.0, high)
		if held:
			canvas.draw_rect(at, Wood.CHOICE)
		if down:
			canvas.draw_rect(at.grow(-0.5), Wood.BRICK, false, 2.0)
		var ink: Color = Wood.PAPER if held else Wood.INK
		if suit == "":
			table._text(canvas, at.get_center(), rank, 18.0, ink)
		else:
			var side := minf(cell - 4.0, high * 0.44)
			var part := Vector2(SUITS.get_width() / 4.0, SUITS.get_height())
			var red := suit == "d" or suit == "h"
			table._text(canvas, Vector2(at.get_center().x, at.position.y + high * 0.28), rank, 13.0, ink)
			canvas.draw_texture_rect_region(SUITS, Rect2(Vector2(at.get_center().x - side / 2.0, at.end.y - side - 1.0),
					Vector2.ONE * side), Rect2(Vector2(part.x * MANILHAS.find(suit), 0), part),
					Wood.PAPER if held else Wood.BRICK if red else Wood.INK)
