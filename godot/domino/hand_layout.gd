extends RefCounted
## Pure layout of the viewer's hand (ux.md, "Mão").

const WIDE := {"width": 58.0, "step": 82.0, "one_row": 13, "reduced": 58.0, "comfortable": 13, "two_rows": 46.0}
const TALL := {"width": 56.0, "step": 72.0, "one_row": 8, "reduced": 44.0, "comfortable": 5, "two_rows": 44.0}


## Returns {slots: [centre of each tile], width, top}. baseline is the centre of a resting single row.
static func layout(count: int, wide: bool, center_x: float, max_width: float, baseline: float) -> Dictionary:
	var spec: Dictionary = WIDE if wide else TALL
	var rows: int = 1 if count <= spec["one_row"] else 2
	var per_row := ceili(count / float(rows))
	var width: float = spec["width"] if count <= spec["comfortable"] else spec["reduced"]
	if rows == 2:
		width = minf(spec["two_rows"], max_width / per_row - 2.0)
	var step := width + 2.0
	if per_row > 1:
		var roomy: float = spec["step"] if count <= spec["comfortable"] else width + 2.0
		step = minf(roomy, (max_width - width) / (per_row - 1))
	var bottom: float = baseline + spec["width"]
	var slots: Array[Vector2] = []
	for i in count:
		var row := i / maxi(per_row, 1)
		var in_row := mini(per_row, count - row * per_row)
		var x := center_x + (i - row * per_row - (in_row - 1) / 2.0) * step
		var y := baseline if rows == 1 else bottom - width - (rows - 1 - row) * (2.0 * width + 8.0)
		slots.append(Vector2(x, y))
	var top: float = baseline - width if rows == 1 else bottom - rows * 2.0 * width - (rows - 1) * 8.0
	return {"slots": slots, "width": width, "top": top}


## The boneyard of Compra, every tile of it there to be counted: two columns lying at the side of a wide table, one
## row standing over a tall one. Returns [{position, width, rotation}] inside `area`.
static func pile(count: int, wide: bool, area: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in count:
		var at := area.position + (Vector2(24 + (i % 2) * 44, 16 + (i / 2) * 24) if wide
				else Vector2(115 + i * 18, area.size.y / 2.0))
		out.append({"position": at, "width": 20.0 if wide else 14.0, "rotation": PI / 2.0 if wide else 0.0})
	return out
