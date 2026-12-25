extends RefCounted
## Turns touches into intents, and draws nothing: the guide to the ghost ball, fine adjustment, power, spin,
## ball in hand. It is a guide only; the server simulates and decides. Everything is in sim units. Pure.

const Table := preload("res://pool/geometry.gd")

const FINE_STEP := PI / 720.0 # 0.25 degrees
const CANCEL_BELOW := 0.02
const LIFT_MS := 80
const PATH := 270.27 # how far the guide follows the target ball: 120 units of the drawing


## Where the cue ball would first touch: {point, target: ball number or -1, path_end: where the guide to the target's
## path stops, or the point itself}.
static func ghost(balls: Dictionary, angle: float) -> Dictionary:
	var from: Vector2 = balls[0]
	var along := Vector2.from_angle(angle)
	var reach := _to_edge(from, along, Table.BALL_RADIUS) # the cushions first
	var target := -1
	for n: int in balls:
		if n == 0:
			continue
		var to: Vector2 = balls[n] - from
		var closest := to.dot(along)
		var miss := to.length_squared() - closest * closest
		var touch := 4.0 * Table.BALL_RADIUS * Table.BALL_RADIUS
		if closest <= 0.0 or miss > touch:
			continue
		var distance := maxf(0.0, closest - sqrt(touch - miss))
		if distance < reach:
			reach = distance
			target = n
	var point := from + along * reach
	var path_end := point
	if target >= 0:
		var away := point.direction_to(balls[target])
		path_end = balls[target] + away * minf(PATH, _to_edge(balls[target], away, 0.0))
	return {"point": point, "target": target, "path_end": path_end}


## How far a point travels before it is `inset` from an edge of the cloth.
static func _to_edge(from: Vector2, along: Vector2, inset: float) -> float:
	var reach := INF
	for axis in 2:
		if along[axis] != 0.0:
			var wall: float = Table.SIZE[axis] - inset if along[axis] > 0.0 else inset
			reach = minf(reach, maxf(0.0, (wall - from[axis]) / along[axis]))
	return reach


## The angle that looks at the nearest of the balls the server says may be touched first.
static func first_aim(balls: Dictionary, targets: Array) -> float:
	var from: Vector2 = balls[0]
	var best := INF
	var angle := 0.0
	for n: int in targets:
		if balls.has(n) and n != 0 and from.distance_squared_to(balls[n]) < best:
			best = from.distance_squared_to(balls[n])
			angle = from.angle_to_point(balls[n])
	return angle


static func fine(angle: float, steps: int) -> float:
	return wrapf(angle + steps * FINE_STEP, -PI, PI)


## Power from how far along the bar the finger is, 0 to 1; near zero means cancel.
static func power(at: float, zero: float, full: float) -> float:
	var value := clampf((at - zero) / (full - zero), 0.0, 1.0)
	return 0.0 if value < CANCEL_BELOW else value


## What was meant when the finger lifted: it rolls a little on the way up. history holds [ms, value] of the drag; the
## value of LIFT_MS before `now` stands if the latest is within `roll` of it, else the finger was still on its way.
## Zero power is a cancel and is never undone. Values are angles, or power from 0 to 1.
static func settled(history: Array, now: int, roll: float) -> float:
	var latest: float = history.back()[1]
	if latest == 0.0:
		return latest
	for i in range(history.size() - 1, -1, -1):
		if now - history[i][0] >= LIFT_MS:
			var rested: float = history[i][1] # 0.0 is where a pull starts, not a place it rested
			return rested if rested != 0.0 and absf(angle_difference(rested, latest)) <= roll else latest
	return latest


## The point of the cue ball under the finger: x to the right, y up (follow), inside the unit circle.
static func spin(offset: Vector2, radius: float) -> Vector2:
	return Vector2(offset.x, -offset.y).limit_length(radius) / radius


## The shot intent. pocket is -1 when none is called.
static func shot(angle: float, strength: float, english: Vector2, pocket: int) -> Dictionary:
	# Thousandths, truncated as integers, so that the point never leaves the unit circle by rounding.
	var x := int(english.x * 1000.0)
	var y := int(english.y * 1000.0)
	while x * x + y * y > 1000000:
		if absi(x) > absi(y):
			x -= signi(x)
		else:
			y -= signi(y)
	var intent := {
		"type": "shot",
		"angle": snappedf(wrapf(angle, -PI, PI), 0.00001),
		"power": clampf(snappedf(strength, 0.001), 0.001, 1.0),
		"spin": {"x": x / 1000.0, "y": y / 1000.0},
	}
	if pocket >= 0:
		intent["calledPocket"] = pocket
	return intent


static func place(at: Vector2) -> Dictionary:
	return {"type": "place", "x": roundi(at.x), "y": roundi(at.y)}


## Whether to draw the spot as free. The server has the last word.
static func spot_is_free(at: Vector2, balls: Dictionary, hand: String) -> bool:
	var spot := at.round()
	if spot != spot.clamp(Vector2.ONE * Table.BALL_RADIUS, Table.SIZE - Vector2.ONE * Table.BALL_RADIUS):
		return false
	if hand == "kitchen" and spot.x >= Table.HEAD_STRING:
		return false
	if hand == "d" and (spot.x > Table.D_CENTRE.x or spot.distance_to(Table.D_CENTRE) > Table.D_RADIUS):
		return false
	for n: int in balls:
		if n != 0 and spot.distance_to(balls[n]) < 2.0 * Table.BALL_RADIUS + 1.0:
			return false
	return true
