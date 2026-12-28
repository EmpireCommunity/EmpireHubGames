extends RefCounted
## Pure layout of the chain: it grows both ways from an anchor tile and folds back before the area edge.
## Right arm turns down, left arm is its point reflection (turns up).

const SHORT := 40.0
const LONG := 80.0
const GAP := 1.0
const ROW := 3.0 * SHORT
const SCALES: Array[float] = [1.0, 0.9, 0.8, 0.7, 0.6, 0.5] # the last is a long chain's, as small as one gets
const PLACEHOLDER := [0, 1] # any non-double: the shape of an open end


## chain: [[a, b]] left to right. Returns {tiles: [{center, axis, width}], left, right, scale},
## where axis points from value a to value b and left/right are the drop targets (Rect2).
static func layout(chain: Array, anchor: int, area: Rect2, base_width: float) -> Dictionary:
	if chain.is_empty():
		var size := Vector2(2.0, 1.0) * base_width
		var target := Rect2(area.get_center() - size / 2.0, size)
		return {"tiles": [], "left": target, "right": target, "scale": 1.0}
	var anchors: Array[int] = [clampi(anchor, 0, chain.size() - 1), chain.size() / 2]
	var best := {}
	for scale in SCALES:
		for candidate in anchors:
			best = _place(chain, candidate, area, base_width * scale / SHORT)
			best["scale"] = scale
			if best["fits"]:
				return best
	# Does not happen with 28 tiles in the areas this scene uses; shrink further rather than overflow.
	var factor := SCALES[-1]
	while not best["fits"] and factor > 0.2:
		factor -= 0.05
		best = _place(chain, anchors[1], area, base_width * factor / SHORT)
		best["scale"] = factor
	return best


static func rect_of(center: Vector2, axis: Vector2, width: float) -> Rect2:
	var size := Vector2(2.0 * width, width) if absf(axis.x) > 0.5 else Vector2(width, 2.0 * width)
	return Rect2(center - size / 2.0, size)


static func _place(chain: Array, anchor: int, area: Rect2, unit: float) -> Dictionary:
	var half := area.size / unit / 2.0
	var anchor_double: bool = chain[anchor][0] == chain[anchor][1]
	var anchor_axis := Vector2.DOWN if anchor_double else Vector2.RIGHT
	var start := SHORT / 2.0 if anchor_double else LONG / 2.0

	var right_arm := chain.slice(anchor + 1)
	right_arm.append(PLACEHOLDER)
	var left_arm := chain.slice(0, anchor)
	left_arm.reverse()
	left_arm.append(PLACEHOLDER)

	var placed: Array = []
	placed.resize(chain.size())
	placed[anchor] = {"center": Vector2.ZERO, "axis": anchor_axis}
	var right := _arm(right_arm, start, half.x)
	var left := _arm(left_arm, start, half.x)
	for i in right.size() - 1:
		placed[anchor + 1 + i] = right[i]
	for i in left.size() - 1:
		# Point reflection moves the centre; the a-to-b axis stays, because the left arm reads b first.
		placed[anchor - 1 - i] = {"center": -left[i]["center"], "axis": left[i]["axis"]}

	var targets: Array[Dictionary] = [
		{"center": -left[-1]["center"], "axis": left[-1]["axis"]},
		right[-1],
	]
	var bounds := Rect2(-half, half * 2.0).grow(0.01)
	var fits := true
	for piece: Dictionary in placed + targets:
		if not bounds.encloses(rect_of(piece["center"], piece["axis"], SHORT)):
			fits = false

	var origin := area.get_center()
	for piece: Dictionary in placed:
		piece["center"] = origin + piece["center"] * unit
		piece["width"] = SHORT * unit
	var rects: Array[Rect2] = []
	for target in targets:
		rects.append(rect_of(origin + target["center"] * unit, target["axis"], SHORT * unit))
	return {"tiles": placed, "left": rects[0], "right": rects[1], "fits": fits}


## One arm in its own coordinates: starts heading +x from the anchor edge and turns towards +y.
static func _arm(tiles: Array, start: float, half_width: float) -> Array:
	var limit := half_width - SHORT - GAP # room for the corner column
	var placed: Array = []
	var cursor := Vector2(start, 0.0)
	var direction := 1.0
	var cornering := false
	var column := 0.0
	var bottom := 0.0
	for tile: Array in tiles:
		var is_double: bool = tile[0] == tile[1]
		if not cornering:
			var length := SHORT if is_double else LONG
			if direction * (cursor.x + direction * (GAP + length)) <= limit:
				var axis := Vector2.DOWN if is_double else Vector2(direction, 0.0)
				placed.append({"center": cursor + Vector2(direction * (GAP + length / 2.0), 0.0), "axis": axis})
				cursor.x += direction * (GAP + length)
				continue
			cornering = true
			column = cursor.x + direction * (GAP + SHORT / 2.0)
			bottom = cursor.y - SHORT / 2.0 - GAP
		var top := bottom + GAP
		bottom = top + LONG
		placed.append({"center": Vector2(column, top + LONG / 2.0), "axis": Vector2.DOWN})
		var row := bottom - SHORT / 2.0
		if row - cursor.y >= ROW:
			cornering = false
			direction = -direction
			cursor = Vector2(column + direction * SHORT / 2.0, row)
	return placed
