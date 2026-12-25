extends RefCounted
## Where each seat goes around the table (ux.md section 5): yours at the bottom, then the playing order goes
## right, top, left. With four that puts the partner across. Pure.

# Every chip carries its player's name, so a place never depends on how the hub orders its own list.
const WIDE_PLACES := {
	1: [Vector2(360, 28)],
	2: [Vector2(754, 210), Vector2(46, 210)],
	3: [Vector2(754, 210), Vector2(360, 28), Vector2(46, 210)],
}
const TALL_PLACES := {
	1: [Vector2(190, 26)],
	2: [Vector2(200, 26), Vector2(70, 26)],
	3: [Vector2(224, 26), Vector2(134, 26), Vector2(44, 26)],
}
# Upright with no pile to draw from (pairs), the three spread over the whole width.
const TALL_SPREAD := [Vector2(316, 26), Vector2(190, 26), Vector2(64, 26)]


## Players from the bottom one (this person's, or the first for spectators), in turn order.
static func order(players: Array, your_seat: Variant) -> Array:
	for i in players.size():
		if players[i]["seat"] == your_seat:
			return players.slice(i) + players.slice(0, i)
	return players


## [{center, upright}] for the seats after the bottom one, in turn order. Upright chips stand at the sides.
static func places(others: int, wide: bool, spread := false) -> Array[Dictionary]:
	var count := clampi(others, 1, 3)
	var points: Array = (WIDE_PLACES if wide else TALL_PLACES)[count]
	if spread and not wide and count == 3:
		points = TALL_SPREAD
	var found: Array[Dictionary] = []
	for i in mini(others, points.size()):
		found.append({"center": points[i], "upright": wide and points[i].y > 100.0})
	return found
