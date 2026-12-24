extends RefCounted
## The aim while it is being taken, both ways (contracts.md sections 6 and 8): when to send this person's, and the
## other seat's, eased between one message and the next. Pure: the caller gives the time.

const Messages := preload("res://bridge/messages.gd")
const Table := preload("res://pool/geometry.gd")
const Model := preload("res://pool/model.gd")

const SEND_EVERY_MS := 200 # at most 5 a second
const EASE := 14.0 # how fast the shown aim catches up, per second

var _sent := {}
var _sent_ms := -SEND_EVERY_MS
var _target := {} # the other seat's last aim: {angle, power, spin, cue (sim units, or INF)}
var shown := {} # the same, on its way there; empty when nobody else is aiming


## A new update: nothing from before holds.
func reset() -> void:
	_sent = {}
	_target = {}
	shown = {}


## The preview to send now, or {}: only when it changed, and not too soon after the last one.
func to_send(preview: Dictionary, now_ms: int) -> Dictionary:
	if preview == _sent or now_ms - _sent_ms < SEND_EVERY_MS:
		return {}
	_sent = preview
	_sent_ms = now_ms
	return preview


## The payload: thousandths of spin truncated, so that the point never leaves the unit circle. cue may be INF.
static func preview(angle: float, power: float, spin: Vector2, cue: Vector2, called := -1) -> Dictionary:
	var found := {
		"angle": snappedf(wrapf(angle, -PI, PI), 0.001), "power": clampf(snappedf(power, 0.01), 0.0, 1.0),
		"spin": {"x": int(spin.x * 1000.0) / 1000.0, "y": int(spin.y * 1000.0) / 1000.0},
	}
	if cue.is_finite():
		found["cue"] = {"x": roundi(cue.x), "y": roundi(cue.y)}
	if called >= 0:
		found["calledPocket"] = called
	return found


## Somebody new may be watching: the next aim goes out even if it did not change.
func resend() -> void:
	_sent = {}


## The other seat's angle, power and spin, and where they hold the cue ball. False when malformed.
func receive(value: Dictionary) -> bool:
	var spin: Variant = value.get("spin")
	if not Messages.is_number(value.get("angle")) or not Messages.is_number(value.get("power")) \
			or not spin is Dictionary or not Messages.is_number(spin.get("x")) or not Messages.is_number(spin.get("y")):
		return false
	var cue := Vector2.INF
	var spot: Variant = value.get("cue")
	if spot != null:
		if not spot is Dictionary or not Messages.is_number(spot.get("x")) or not Messages.is_number(spot.get("y")):
			return false
		cue = Vector2(spot["x"], spot["y"]).clamp(Vector2.ZERO, Table.SIZE)
	_target = {
		"angle": float(value["angle"]), "power": clampf(value["power"], 0.0, 1.0),
		"spin": Vector2(spin["x"], spin["y"]).limit_length(1.0), "cue": cue,
		"pocket": Model.pocket(value.get("calledPocket")),
	}
	if shown.is_empty():
		shown = _target.duplicate()
	return true


## Moves the shown aim towards the last one received. True while something changed.
func step(delta: float, at_once: bool) -> bool:
	if shown.is_empty() or shown == _target:
		return false
	var part := 1.0 if at_once else 1.0 - exp(-EASE * delta)
	shown["angle"] = lerp_angle(shown["angle"], _target["angle"], part)
	shown["power"] = lerpf(shown["power"], _target["power"], part)
	shown["spin"] = shown["spin"].lerp(_target["spin"], part)
	shown["pocket"] = _target["pocket"]
	var cue: Vector2 = _target["cue"]
	shown["cue"] = shown["cue"].lerp(cue, part) if cue.is_finite() and shown["cue"].is_finite() else cue
	if absf(angle_difference(shown["angle"], _target["angle"])) < 0.001 \
			and absf(shown["power"] - _target["power"]) < 0.005 and shown["spin"].distance_to(_target["spin"]) < 0.01 \
			and (not cue.is_finite() or shown["cue"].distance_to(cue) < 1.0):
		shown = _target.duplicate()
	return true
