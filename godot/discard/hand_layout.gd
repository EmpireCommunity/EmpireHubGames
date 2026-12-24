extends RefCounted
## Where each card of a hand of any size goes: side by side while they fit, then overlapped, then in rows. Pure.

const PER_ROW := 8 # more than this and another row starts
const ROWS := 3
const GAP := 4.0
const ROW_STEP := 0.56 # of the card's height: the top of the row behind stays readable


## The cards in the order they are held: by colour, then by value, the wilds last.
static func order(hand: Array) -> Array[int]:
	var indices: Array[int] = []
	indices.assign(range(hand.size()))
	var key := func(index: int) -> String:
		var card: String = hand[index]
		if card.begins_with("wild"):
			return "9 " + card
		var value := card.substr(2)
		return "%s %s" % [card.left(1), value if value.length() == 1 else "s " + value]
	indices.sort_custom(func(a: int, b: int) -> bool:
		var first: String = key.call(a)
		var second: String = key.call(b)
		return a < b if first == second else first < second)
	return indices


## {spots: [centre], width, strip} for `count` cards inside `area`, the lowest row at its foot. strip: how much of
## a card is left to tap when the next one lies on it.
static func layout(count: int, area: Rect2, width: float) -> Dictionary:
	var spots: Array[Vector2] = []
	if count <= 0:
		return {"spots": spots, "width": width, "strip": width}
	var rows := clampi(ceili(count / float(PER_ROW)), 1, ROWS)
	var per_row := ceili(count / float(rows))
	var high := width * 1.4
	# Rows that would not fit the area make the cards smaller.
	var needed := high * (1.0 + ROW_STEP * (rows - 1))
	if needed > area.size.y:
		width *= area.size.y / needed
		high = width * 1.4
	var step := width + GAP
	if per_row > 1:
		step = minf(step, (area.size.x - width) / (per_row - 1))
	for i in count:
		var row := i / per_row
		var in_row := mini(per_row, count - row * per_row)
		var column := i - row * per_row
		var x := area.get_center().x + (column - (in_row - 1) / 2.0) * step
		var y := area.end.y - high / 2.0 - (rows - 1 - row) * high * ROW_STEP
		spots.append(Vector2(x, y))
	return {"spots": spots, "width": width, "strip": minf(width, step)}
