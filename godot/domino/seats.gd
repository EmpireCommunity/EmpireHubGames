extends RefCounted
## Where each seat goes around the table (ux.md section 5): yours at the bottom, then the playing order goes
## right, top, left. With four that puts the partner across. Pure.

const OFF := 70.0 # past the edge of the canvas, where a tile to or from a plate starts and ends


## Players from the bottom one (this person's, or the first for spectators), in turn order.
static func order(players: Array, your_seat: Variant) -> Array:
	for i in players.size():
		if players[i]["seat"] == your_seat:
			return players.slice(i) + players.slice(0, i)
	return players


## Just off the canvas, towards the hub's plate of the `index`th of `others` seats after the bottom one; -1 is the
## bottom seat when only watching. As sheet B of HUB-84: a phone has the plates in a row over the canvas, the next to
## play last; a wide low window in two columns, the left one shared with yours; else one at each side and one above.
## shortcut: the same places as plate_spot of shared/wood/card_table.gd (feat/open-truco-duno); call it once on main.
static func spot(index: int, others: int, area: Rect2, tall: bool) -> Vector2:
	if index < 0:
		return Vector2(area.get_center().x, area.end.y + OFF)
	var place: String = [["top"], ["right", "left"], ["right", "top", "left"]][clampi(others, 1, 3) - 1][mini(index, 2)]
	if tall:
		var row: Array = [["top"], ["left", "right"], ["left", "top", "right"]][clampi(others, 1, 3) - 1]
		return Vector2(area.position.x + area.size.x * (row.find(place) + 0.5) / row.size(), area.position.y - OFF)
	var low := area.size.x >= area.size.y * 2.0
	if place == "left":
		return Vector2(area.position.x - OFF, area.position.y + area.size.y * (0.25 if low else 0.45))
	if low:
		var share := 0.5 if others == 1 else (0.25 if place == "top" else 0.75)
		return Vector2(area.end.x + OFF, area.position.y + area.size.y * share)
	if place == "top":
		return Vector2(area.get_center().x, area.position.y - OFF)
	return Vector2(area.end.x + OFF, area.position.y + area.size.y * 0.45)
