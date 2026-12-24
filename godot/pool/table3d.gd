extends Node
## The pool table in 3D, drawn only when asked (`asked`): the cloth, rails and pockets built in code, the balls as
## spheres and the cue, seen by a camera into its own viewport. It holds no state of the game: pool_table.gd keeps
## its 2D balls, hidden, and this mirrors them. To drop 3D, delete this file, ball3d.gdshader and the calls to it.

const Table := preload("res://pool/geometry.gd")
const Cloth := preload("res://pool/cloth.gd")
const Modes := preload("res://pool/modes.gd")
const Camera := preload("res://pool/camera.gd")
const BALL_SHADER := preload("res://pool/ball3d.gdshader")

const HIGH := 20.0 # the rails above the cloth, in table units
const CUSHION_HIGH := 18.0
const SLOW := 1.0 / 30.0 # a frame longer than this, several in a row, lowers the quality
const SLOW_FRAMES := 8
const LOW_SCALE := 0.75

var camera := Camera.new()
var view_rect := Rect2() # where the picture goes, in design units
var top := false # "vista de cima"
var _viewport := SubViewport.new()
var _camera := Camera3D.new()
var _light := DirectionalLight3D.new()
var _table := MeshInstance3D.new()
var _paint := StandardMaterial3D.new()
var _balls := {} # number -> {body, shadow, material}
var _numbers: Texture2D
var _cue := Node3D.new()
var _sphere := SphereMesh.new()
var _blot := PlaneMesh.new()
var _mode := "?" # what the lines on the cloth were built for
var _pixel_scale := 1.0
var _quality := 1.0
var _slow := 0
var _seen := [] # what was on screen at the last render
var _changed := true


## Whether this load of the game was asked for the 3D table: `?mesa=3d` on the page's address.
static func asked() -> bool:
	if not OS.has_feature("web"):
		return false
	var window := JavaScriptBridge.get_interface("window")
	return window != null and "mesa=3d" in String(window.location.search).trim_prefix("?").split("&")


func setup(numbers: Texture2D) -> void:
	_numbers = numbers
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.55
	world.environment = environment
	_light.light_energy = 0.75
	_light.shadow_enabled = false
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.9
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	for node: Node in [world, _camera, _light, _table, _cue]:
		_viewport.add_child(node)
	_sphere.radius = _world_radius()
	_sphere.height = _world_radius() * 2.0
	_sphere.radial_segments = 24
	_sphere.rings = 14
	_blot.size = Vector2.ONE * _world_radius() * 3.0
	var fade := GradientTexture2D.new()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.0)])
	fade.gradient = gradient
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_texture = fade
	_blot.material = dark
	_build_cue()


func texture() -> Texture2D:
	return _viewport.get_texture()


## Places the camera for this composition: `picture` is the part of the design the render covers and `room` the part
## of it the table must fit. A phone standing looks from behind the head of the table, lying down from its side.
func fit(picture: Rect2, room: Rect2, wide: bool, pixel_scale: float) -> void:
	view_rect = picture
	_pixel_scale = pixel_scale
	camera.fit(room, -PI / 2.0 if wide else 0.0, PI / 2.0 if top else PI / 3.0, HIGH)
	_camera.transform = Transform3D(camera.basis(), camera.eye)
	var near := 1.0
	_camera.set_frustum(near * picture.size.y / camera.focal, camera.image_point(picture.get_center()) * near, near, 100.0)
	# The light stays at the viewer's upper left, as on the 2D balls.
	_light.basis = Basis.looking_at(-(camera.basis() * Vector3(-0.42, 0.55, 0.72)), camera.basis().y)
	_resize()


func _resize() -> void:
	var pixels := Vector2i((view_rect.size * _pixel_scale * _quality).round())
	if pixels.x > 1 and pixels.y > 1 and pixels != _viewport.size:
		_viewport.size = pixels
	_changed = true


# --- the same places as the 2D drawing, on screen ------------------------------

func ball_at(sim: Vector2) -> Vector2:
	return camera.project(_world(Table.sim_to_table(sim), _ball_height()))


func sim_at(at: Vector2) -> Vector2:
	var hit := camera.unproject(at, _world(Vector2.ZERO, _ball_height()).y)
	return (_table_point(hit) - Table.CLOTH.position) / Table.PER_UNIT


func table_at(point: Vector2, height := 0.0) -> Vector2:
	return camera.project(_world(point, height))


func table_point_at(at: Vector2) -> Vector2:
	return _table_point(camera.unproject(at, 0.0))


## Design units to a table unit at `point` of the table.
func unit_at(point: Vector2) -> float:
	return table_at(point).distance_to(camera.project(_world(point, 0.0) + camera.basis().x)) / 100.0


func _ball_height() -> float:
	return Table.BALL_RADIUS * Table.PER_UNIT


func _world_radius() -> float:
	return _ball_height() / 100.0


static func _world(point: Vector2, height: float) -> Vector3:
	return Camera.world(point, height)


static func _table_point(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z) * 100.0 + Table.TABLE / 2.0


# --- balls, cue and quality ----------------------------------------------------

## Puts a sphere where each 2D ball node is. `looks` gives a number's colours.
func mirror(balls: Dictionary, mode: String) -> void:
	if mode != _mode:
		_mode = mode
		_build_table()
		_changed = true
	var seen := [mode]
	for n: int in _balls.keys():
		if not balls.has(n):
			_balls[n]["body"].queue_free()
			_balls[n]["shadow"].queue_free()
			_balls.erase(n)
	var flip := Basis.from_scale(Vector3(1, -1, 1))
	for n: int in balls:
		var node: Node2D = balls[n]
		if not _balls.has(n):
			_balls[n] = _new_ball(n, mode)
		var body: MeshInstance3D = _balls[n]["body"]
		var shadow: MeshInstance3D = _balls[n]["shadow"]
		var at := Table.sim_to_table(sim_at(node.position))
		var grow: float = node.scale.x # under 1 while it sinks into a pocket
		body.visible = node.visible
		shadow.visible = node.visible
		body.position = _world(at, _ball_height() * grow)
		body.basis = (camera.basis() * flip * node.turn() * flip).scaled_local(Vector3.ONE * grow)
		shadow.position = _world(at + Vector2(5, 6), 0.6)
		shadow.scale = Vector3.ONE * grow
		body.transparency = 1.0 - node.modulate.a
		shadow.transparency = 1.0 - node.modulate.a
		seen.append_array([n, node.position, node.scale.x, node.modulate.a, node.visible, node.turn()])
	seen.append_array([_cue.visible, _cue.transform])
	if seen != _seen:
		_seen = seen
		_changed = true


func _new_ball(n: int, mode: String) -> Dictionary:
	var look: Dictionary = Modes.look(mode, n)
	var material := ShaderMaterial.new()
	material.shader = BALL_SHADER
	for key: String in ["colour", "striped", "number"]:
		material.set_shader_parameter(key, look[key])
	material.set_shader_parameter("numbers", _numbers)
	var body := MeshInstance3D.new()
	body.mesh = _sphere
	body.material_override = material
	var shadow := MeshInstance3D.new()
	shadow.mesh = _blot
	_viewport.add_child(shadow)
	_viewport.add_child(body)
	return {"body": body, "shadow": shadow}


## The tip `gap` table units short of the ball at `sim`, pointing along `angle`, the butt a little raised.
func set_cue(sim: Vector2, angle: float, gap: float) -> void:
	var back := -Vector3(cos(angle), 0.0, sin(angle))
	var along := (back + Vector3.UP * 0.09).normalized()
	var centre := _world(Table.sim_to_table(sim), _ball_height())
	_cue.transform = Transform3D(Basis.looking_at(-along, Vector3.UP), centre + back * (_ball_height() + gap) / 100.0)
	_cue.visible = true


func hide_cue() -> void:
	_cue.visible = false


func _build_cue() -> void:
	# Lengths in table units, as the 2D cue: it widens from 5 at the tip to 13 at the butt.
	for part: Array in [[0.0, 7.0, Color("5ec8e5")], [7.0, 20.0, Color("f4effa")], [20.0, 320.0, Color("d9a05b")],
			[320.0, 332.0, Color("d4af37")], [332.0, 500.0, Color("5b3e96")]]:
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = (2.5 + 4.0 * part[0] / 500.0) / 100.0
		mesh.top_radius = (2.5 + 4.0 * part[1] / 500.0) / 100.0
		mesh.height = (part[1] - part[0]) / 100.0
		mesh.radial_segments = 10
		mesh.rings = 0
		var material := StandardMaterial3D.new()
		material.albedo_color = part[2]
		material.roughness = 0.45
		var rod := MeshInstance3D.new()
		rod.mesh = mesh
		rod.material_override = material
		# A cylinder stands along y; the cue lies along +z, tip first.
		rod.rotation.x = PI / 2.0
		rod.position.z = (part[0] + part[1]) / 200.0
		_cue.add_child(rod)
	_cue.visible = false


func _process(delta: float) -> void:
	if not _changed:
		_slow = 0
		return
	_changed = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_slow = _slow + 1 if delta > SLOW else 0
	if _slow >= SLOW_FRAMES and _quality > LOW_SCALE:
		_quality = LOW_SCALE
		_viewport.msaa_3d = Viewport.MSAA_DISABLED
		_resize()


# --- the table -----------------------------------------------------------------

func _build_table() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bed := Rect2(38, 38, 924, 480) # the felt, cushions included
	_quad(st, [bed.position, Vector2(bed.end.x, bed.position.y), bed.end, Vector2(bed.position.x, bed.end.y)], 0.0,
			Cloth.FELT)
	# The wooden frame: a ring from the rounded outline to the bed.
	var outline := Cloth.rounded(Rect2(Vector2.ZERO, Table.TABLE), 40)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var inner_a := a.clamp(bed.position, bed.end)
		var inner_b := b.clamp(bed.position, bed.end)
		var tint := Cloth.WOOD_LIGHT.lerp(Cloth.WOOD_DARK, (a.x / Table.TABLE.x + a.y / Table.TABLE.y) / 2.0)
		_quad(st, [a, b, inner_b, inner_a], HIGH, tint)
		_wall(st, a, b, -30.0, HIGH, tint.darkened(0.3))
	# The frame's inner face, open where the pockets are.
	for run: Array in [[Vector2(78, 38), Vector2(470, 38)], [Vector2(530, 38), Vector2(922, 38)],
			[Vector2(962, 78), Vector2(962, 478)], [Vector2(922, 518), Vector2(530, 518)],
			[Vector2(470, 518), Vector2(78, 518)], [Vector2(38, 478), Vector2(38, 78)]]:
		_wall(st, run[0], run[1], 0.0, HIGH, Cloth.WOOD_DARK)
	for cushion: Array in Cloth.cushions():
		var nose_a: Vector2 = cushion[0]
		var nose_b: Vector2 = cushion[1]
		var face := Cloth.CUSHION.lightened(0.2)
		st.set_color(face)
		_triangle(st, [_world(nose_a, CUSHION_HIGH), _world(nose_b, CUSHION_HIGH), _world(cushion[2], HIGH)])
		_triangle(st, [_world(nose_a, CUSHION_HIGH), _world(cushion[2], HIGH), _world(cushion[3], HIGH)])
		_wall(st, nose_a, nose_b, 0.0, CUSHION_HIGH, Cloth.CUSHION.lightened(0.05))
		_wall(st, nose_b, cushion[2], 0.0, CUSHION_HIGH, Cloth.CUSHION)
		_wall(st, cushion[3], nose_a, 0.0, CUSHION_HIGH, Cloth.CUSHION)
	for spot: Vector2 in Table.POCKET_SPOTS:
		for layer: Array in [[30.0, Color("5a3d28"), 0.3], [24.0, Color("0a0711"), 0.6]]:
			var hole := _circle(spot, layer[0])
			var over_bed := PackedVector2Array(
					[bed.position, Vector2(bed.end.x, bed.position.y), bed.end, Vector2(bed.position.x, bed.end.y)])
			# The whole hole lies on the cloth, running under the wood; the part over the wood is drawn again on top.
			_fill(st, hole, layer[2], layer[1])
			for piece: PackedVector2Array in Geometry2D.clip_polygons(hole, over_bed):
				_fill(st, piece, HIGH + layer[2], layer[1])
				# The hole goes down to the cloth: its sides are dark.
				for i in piece.size():
					var a := piece[i]
					var b := piece[(i + 1) % piece.size()]
					# Not along the edge of the bed: that side is open to the cloth.
					var open := (absf(a.x - b.x) < 0.1 and (absf(a.x - bed.position.x) < 0.1 or absf(a.x - bed.end.x) < 0.1)) \
							or (absf(a.y - b.y) < 0.1 and (absf(a.y - bed.position.y) < 0.1 or absf(a.y - bed.end.y) < 0.1))
					if not open:
						_wall(st, a, b, 0.0, HIGH, Color("0a0711"))
	for k in [1, 2, 3, 5, 6, 7]:
		_diamond(st, Vector2(56 + 111.0 * k, 19))
		_diamond(st, Vector2(56 + 111.0 * k, 537))
	for k in [1, 2, 3]:
		_diamond(st, Vector2(19, 56 + 111.0 * k))
		_diamond(st, Vector2(981, 56 + 111.0 * k))
	_build_lines(st)
	_table.mesh = st.commit()
	_table.material_override = _paint
	for n: int in _balls:
		_balls[n]["body"].queue_free()
		_balls[n]["shadow"].queue_free()
	_balls.clear() # the colours of a number follow the mode


## The head string, or the D of regra brasileira.
func _build_lines(st: SurfaceTool) -> void:
	var line := Color("8d79bd")
	var x := Table.sim_to_table(Vector2(Table.HEAD_STRING, 0)).x
	if _mode == Modes.BRASILEIRA:
		var centre := Table.sim_to_table(Table.D_CENTRE)
		var radius := Table.D_RADIUS * Table.PER_UNIT
		x = centre.x
		for i in 24:
			var from := centre + Vector2.from_angle(PI / 2.0 + PI * i / 24.0) * radius
			var to := centre + Vector2.from_angle(PI / 2.0 + PI * (i + 1) / 24.0) * radius
			var side := (to - from).orthogonal().normalized() * 1.5
			_quad(st, [from - side, to - side, to + side, from + side], 0.4, line)
	_quad(st, [Vector2(x - 1.5, Table.CLOTH.position.y), Vector2(x + 1.5, Table.CLOTH.position.y),
			Vector2(x + 1.5, Table.CLOTH.end.y), Vector2(x - 1.5, Table.CLOTH.end.y)], 0.4, line)


static func _circle(at: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 24:
		points.append(at + Vector2.from_angle(TAU * i / 24.0) * radius)
	return points


static func _triangle(st: SurfaceTool, points: Array) -> void:
	var normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	if normal.y < 0.0:
		normal = -normal
	st.set_normal(normal)
	for point: Vector3 in points:
		st.add_vertex(point)


func _quad(st: SurfaceTool, points: Array, height: float, colour: Color) -> void:
	st.set_color(colour)
	_triangle(st, [_world(points[0], height), _world(points[1], height), _world(points[2], height)])
	_triangle(st, [_world(points[0], height), _world(points[2], height), _world(points[3], height)])


## A vertical face under the edge from a to b, facing away from the inside of a clockwise outline.
func _wall(st: SurfaceTool, a: Vector2, b: Vector2, low: float, high: float, colour: Color) -> void:
	if a.is_equal_approx(b):
		return
	var out := (b - a).orthogonal().normalized()
	st.set_color(colour)
	st.set_normal(Vector3(out.x, 0.0, out.y))
	for point: Vector3 in [_world(a, low), _world(b, low), _world(b, high), _world(a, low), _world(b, high),
			_world(a, high)]:
		st.add_vertex(point)


func _fill(st: SurfaceTool, polygon: PackedVector2Array, height: float, colour: Color) -> void:
	st.set_color(colour)
	var indices := Geometry2D.triangulate_polygon(polygon)
	for i in range(0, indices.size(), 3):
		_triangle(st, [_world(polygon[indices[i]], height), _world(polygon[indices[i + 1]], height),
				_world(polygon[indices[i + 2]], height)])


func _diamond(st: SurfaceTool, at: Vector2) -> void:
	_quad(st, [at + Vector2(0, -8), at + Vector2(5, 0), at + Vector2(0, 8), at + Vector2(-5, 0)], HIGH + 0.5, Cloth.GOLD)
