extends RefCounted
## Table numbers copied from rules/pool (README, "Mesa") and where the table and controls sit in each composition
## (ux.md, prototype/mesa-sinuca.html). "sim" units are the server's 2000 x 1000; "table" units are the drawing's
## 1000 x 556, with an 888 x 444 cloth; "design" units are those of the composition. Pure.

const SIZE := Vector2(2000, 1000)
const BALL_RADIUS := 38.0
const HEAD_STRING := 500.0
const CORNER_JAW := 116.673 # corner mouth 165 / sqrt(2)
const SIDE_JAWS := Vector2(912.5, 1087.5)
const D_CENTRE := Vector2(400, 500) # regra brasileira: the cue ball is played from the D
const D_RADIUS := 170.0
## Where each calledPocket is, 0 to 5.
const POCKETS: Array[Vector2] = [
	Vector2(0, 0), Vector2(1000, 0), Vector2(2000, 0), Vector2(0, 1000), Vector2(1000, 1000), Vector2(2000, 1000),
]

## Where each pocket is drawn, in table units, in the order of POCKETS.
const POCKET_SPOTS: Array[Vector2] = [
	Vector2(50, 50), Vector2(500, 40), Vector2(950, 50), Vector2(50, 506), Vector2(500, 516), Vector2(950, 506),
]

const TABLE := Vector2(1000, 556)
const CLOTH := Rect2(56, 56, 888, 444)
const PER_UNIT := 0.444 # table units in one sim unit

const WIDE := {
	"size": Vector2(800, 548), "table_at": Vector2(40, 8), "table_angle": 0.0, "table_scale": 0.72,
	"spin": Vector2(80, 440), "spin_radius": 30.0, "left": Rect2(142, 411, 58, 58), "right": Rect2(208, 411, 58, 58),
	"bar": Rect2(290, 411, 450, 58),
	# The pocketed balls, one place per row: side by side under the controls, or one row across.
	"trays": [Rect2(4, 504, 392, 42), Rect2(404, 504, 392, 42)], "tray": Rect2(4, 504, 792, 42),
	# Bola 9 and Regra brasileira: a player at each end and every ball between them.
	"versus": [Rect2(4, 504, 188, 42), Rect2(608, 504, 188, 42)], "sequence": Rect2(198, 504, 404, 42),
}
const TALL := {
	"size": Vector2(380, 610), "table_at": Vector2(272, 6), "table_angle": PI / 2.0, "table_scale": 0.488,
	"spin": Vector2(326, 44), "spin_radius": 31.0, "left": Rect2(280, 112, 44, 44), "right": Rect2(330, 112, 44, 44),
	"bar": Rect2(304, 176, 44, 270),
	"trays": [Rect2(4, 528, 372, 40), Rect2(4, 570, 372, 40)], "tray": Rect2(4, 528, 372, 40),
	"versus": [Rect2(4, 528, 184, 40), Rect2(192, 528, 184, 40)], "sequence": Rect2(4, 570, 372, 40),
}


static func metrics(wide: bool) -> Dictionary:
	return WIDE if wide else TALL


static func table_to_design(wide: bool) -> Transform2D:
	var m := metrics(wide)
	return Transform2D(m["table_angle"], Vector2.ONE * m["table_scale"], 0.0, m["table_at"])


static func sim_to_table(at: Vector2) -> Vector2:
	return CLOTH.position + at * PER_UNIT


static func sim_to_design(wide: bool) -> Transform2D:
	return table_to_design(wide) * Transform2D(0.0, Vector2.ONE * PER_UNIT, 0.0, CLOTH.position)


## A ball's radius on screen, in design units.
static func ball_radius(wide: bool) -> float:
	return BALL_RADIUS * PER_UNIT * float(metrics(wide)["table_scale"])
