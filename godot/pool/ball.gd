extends Node2D
## One ball. The shader makes it a sphere; rolling turns it, and at rest it turns its number back upright.

const SHADER := preload("res://pool/ball.gdshader")
const REACH := 1.6 # as in the shader

var radius := 0.0
var _turn := Basis.IDENTITY # from the ball to the screen
var _settling: Tween


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("turn", Basis.IDENTITY)


## look: {colour, striped, number}; new_radius in design units.
func setup(look: Dictionary, new_radius: float, numbers: Texture2D) -> void:
	radius = new_radius
	material.set_shader_parameter("colour", look["colour"])
	material.set_shader_parameter("striped", look["striped"])
	material.set_shader_parameter("number", look["number"])
	material.set_shader_parameter("numbers", numbers)
	queue_redraw()


## From the ball to the screen.
func turn() -> Basis:
	return _turn


## Turns the ball as much as rolling over this displacement does.
func roll(moved: Vector2) -> void:
	if radius <= 0.0 or moved.is_zero_approx():
		return
	if _settling:
		_settling.kill()
	var axis := Vector3(-moved.y, moved.x, 0.0).normalized()
	_apply(Basis(axis, moved.length() / radius) * _turn)


## Eases the number back to the top and upright: resting at an angle, a 6 reads as a 9.
func face_up(seconds: float) -> void:
	var from := _turn.get_rotation_quaternion()
	var to := Quaternion.IDENTITY
	if seconds <= 0.0:
		_apply(Basis(to))
		return
	_settling = create_tween()
	_settling.tween_method(func(t: float) -> void: _apply(Basis(from.slerp(to, t))), 0.0, 1.0, seconds)


func _apply(turn: Basis) -> void:
	_turn = turn.orthonormalized()
	material.set_shader_parameter("turn", _turn.transposed())


func _draw() -> void:
	var half := Vector2.ONE * radius * REACH
	draw_polygon(
		PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]),
		PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]),
		PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]))
