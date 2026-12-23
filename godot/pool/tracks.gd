extends RefCounted
## Where a ball of the server's track is at a given time: straight lines between the keys. Pure.


## keys: [ms, x, y] in time order. Before the first key it is still there; after the last one it stays.
static func sample(keys: PackedVector3Array, ms: float) -> Vector2:
	var low := 0
	var high := keys.size() - 1
	while low < high:
		var middle := (low + high + 1) >> 1
		if keys[middle].x <= ms:
			low = middle
		else:
			high = middle - 1
	var from := keys[low]
	var at := Vector2(from.y, from.z)
	if ms <= from.x or low == keys.size() - 1:
		return at
	var to := keys[low + 1]
	return at.lerp(Vector2(to.y, to.z), (ms - from.x) / (to.x - from.x))


## The direction and speed (sim units a second) a ball leaves with, or a zero vector if it never moves.
static func departure(keys: PackedVector3Array) -> Vector2:
	for i in range(1, keys.size()):
		var moved := Vector2(keys[i].y - keys[0].y, keys[i].z - keys[0].z)
		var seconds := (keys[i].x - keys[0].x) / 1000.0
		if seconds > 0.0 and not moved.is_zero_approx():
			return moved / seconds
	return Vector2.ZERO
