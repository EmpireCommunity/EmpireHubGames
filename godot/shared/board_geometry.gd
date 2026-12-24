extends RefCounted
## Squares (0 to 63, a1 = 0, row * 8 + column) on screen. Flipped turns the board half a turn, for black. Pure.


## Column and row on screen, from the top left.
static func cell(square: int, flipped: bool) -> Vector2i:
	var shown := 63 - square if flipped else square
	return Vector2i(shown % 8, 7 - shown / 8)


static func center(square: int, flipped: bool, origin: Vector2, size: float) -> Vector2:
	return origin + (Vector2(cell(square, flipped)) + Vector2(0.5, 0.5)) * size


## The square under a point, or -1 off the board.
static func square_at(point: Vector2, flipped: bool, origin: Vector2, size: float) -> int:
	var at := (point - origin) / size
	if at.x < 0.0 or at.y < 0.0 or at.x >= 8.0 or at.y >= 8.0:
		return -1
	var shown := (7 - int(at.y)) * 8 + int(at.x)
	return 63 - shown if flipped else shown
