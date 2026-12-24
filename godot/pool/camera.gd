extends RefCounted
## Where the 3D table's camera stands and how a point of the world falls on the design, both ways. World units are
## hundredths of a table unit, with the table's centre at the origin, x along its length and y up. Pure.

const Table := preload("res://pool/geometry.gd")
const FAR := 30.0 # from the table's centre: a narrow field, so that the far end stays close to the near one in size

var eye := Vector3.ZERO
var focal := 1.0 # design units per unit of the image plane
var _right := Vector3.RIGHT
var _up := Vector3.UP
var _forward := Vector3.FORWARD
var _middle := Vector2.ZERO # of the table on the image plane
var _centre := Vector2.ZERO # where that falls on the design


static func world(point: Vector2, height: float) -> Vector3:
	var at := (point - Table.TABLE / 2.0) / 100.0
	return Vector3(at.x, height / 100.0, at.y)


## Looks at the table from `heading` (the direction the viewer faces, in the plane) at `elevation` above it, so that
## the table, `high` table units of rail included, fills `room` of the design.
func fit(room: Rect2, heading: float, elevation: float, high: float) -> void:
	var flat := Vector3(cos(heading), 0.0, sin(heading))
	eye = (-flat * cos(elevation) + Vector3.UP * sin(elevation)) * FAR
	_forward = -eye.normalized()
	_right = flat.cross(Vector3.UP).normalized()
	_up = _right.cross(_forward)
	var low := Vector2.ONE * INF
	var top := -low
	for x: float in [0.0, Table.TABLE.x]:
		for z: float in [0.0, Table.TABLE.y]:
			for y: float in [0.0, high]:
				var on := _image(world(Vector2(x, z), y))
				low = low.min(on)
				top = top.max(on)
	_middle = (low + top) / 2.0
	_centre = room.get_center()
	focal = minf(room.size.x / (top.x - low.x), room.size.y / (top.y - low.y))


func basis() -> Basis:
	return Basis(_right, _up, -_forward)


func _image(at: Vector3) -> Vector2:
	var from := at - eye
	var deep := from.dot(_forward)
	return Vector2(from.dot(_right), from.dot(_up)) / deep


## The point of the image plane under a design point; y up.
func image_point(at: Vector2) -> Vector2:
	return Vector2(at.x - _centre.x, _centre.y - at.y) / focal + _middle


func project(at: Vector3) -> Vector2:
	var on := (_image(at) - _middle) * focal
	return _centre + Vector2(on.x, -on.y)


## Where the ray through a design point meets the height `y`.
func unproject(at: Vector2, y: float) -> Vector3:
	var on := image_point(at)
	var ray := _forward + _right * on.x + _up * on.y
	return eye + ray * ((y - eye.y) / ray.y)
