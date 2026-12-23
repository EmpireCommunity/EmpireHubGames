extends RefCounted
## Where each seat goes around the table (ux.md section 5): yours at the bottom, then the playing order goes
## right, top, left. With four that puts the partner across. Pure.

const WIDE_PLACES := {
	1: [Vector2(360, 22)],
	2: [Vector2(770, 210), Vector2(30, 210)],
	3: [Vector2(770, 210), Vector2(360, 22), Vector2(30, 210)],
}
const TALL_PLACES := {
	1: [Vector2(190, 26)],
	2: [Vector2(200, 26), Vector2(70, 26)],
	3: [Vector2(214, 26), Vector2(128, 26), Vector2(42, 26)],
}
# Duplas chips carry a name, so they are larger and sit further from the edges.
const WIDE_PAIRS := [Vector2(754, 210), Vector2(360, 28), Vector2(46, 210)]
const TALL_PAIRS := [Vector2(224, 26), Vector2(134, 26), Vector2(44, 26)]


## Players from the bottom one (this person's, or the first for spectators), in turn order.
static func order(players: Array, your_seat: Variant) -> Array:
	for i in players.size():
		if players[i]["seat"] == your_seat:
			return players.slice(i) + players.slice(0, i)
	return players


## [{center, upright}] for the seats after the bottom one, in turn order. Upright chips stand at the sides.
static func places(others: int, wide: bool, pairs: bool) -> Array[Dictionary]:
	var count := clampi(others, 1, 3)
	var points: Array = (WIDE_PLACES if wide else TALL_PLACES)[count]
	if pairs and count == 3:
		points = WIDE_PAIRS if wide else TALL_PAIRS
	var found: Array[Dictionary] = []
	for i in mini(others, points.size()):
		found.append({"center": points[i], "upright": wide and points[i].y > 100.0})
	return found
