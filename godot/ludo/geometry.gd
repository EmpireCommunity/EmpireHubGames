extends RefCounted
## The ludo board as a 15 x 15 grid (games.md section 4). Pure.
## Colours 0 to 3 go clockwise; their yards are top left, top right, bottom right and bottom left before any turn.

const SIZE := 15
const TRACK_CELLS := 52
const HOME := 51 # first position in the home column
const CENTRE := 56
const SAFE := [0, 8, 13, 21, 26, 34, 39, 47]
# Colour 0's quarter of the track, clockwise from its start cell; the other three are this one turned.
const QUARTER := [
	Vector2i(1, 6), Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 5), Vector2i(6, 4),
	Vector2i(6, 3), Vector2i(6, 2), Vector2i(6, 1), Vector2i(6, 0), Vector2i(7, 0), Vector2i(8, 0),
]


## A cell turned clockwise by quarter turns about the middle of the board.
static func turned(cell: Vector2i, turns: int) -> Vector2i:
	for i in posmod(turns, 4):
		cell = Vector2i(SIZE - 1 - cell.y, cell.x)
	return cell


## The same for a point in grid units.
static func turned_point(point: Vector2, turns: int) -> Vector2:
	for i in posmod(turns, 4):
		point = Vector2(SIZE - point.y, point.x)
	return point


## The grid cell of a track cell, 0 to 51.
static func track(index: int) -> Vector2i:
	return turned(QUARTER[index % 13], index / 13)


## The track cell of a position 0 to 50 of a colour.
static func track_index(colour: int, pos: int) -> int:
	return (13 * colour + pos) % TRACK_CELLS


## The grid cell of a position 0 to 55 of a colour, on the track or in its home column.
static func cell(colour: int, pos: int) -> Vector2i:
	if pos < HOME:
		return track(track_index(colour, pos))
	return turned(Vector2i(pos - HOME + 1, 7), colour)


## The top left cell of a colour's yard, six cells a side.
static func yard(colour: int) -> Vector2i:
	return [Vector2i(0, 0), Vector2i(9, 0), Vector2i(9, 9), Vector2i(0, 9)][posmod(colour, 4)]


## Quarter turns that bring a colour's yard to the bottom left.
static func turns_for(colour: int) -> int:
	return posmod(3 - colour, 4)
