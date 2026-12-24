extends Node2D
## The magnifier: a circle that shows the same canvas, enlarged around one point. Its own visibility layer keeps it
## out of what it shows.

const EDGE := Color("f4effa")

var _viewport := SubViewport.new()
var _camera := Camera2D.new()
var _radius := 0.0


func _ready() -> void:
	_viewport.disable_3d = true
	_viewport.canvas_cull_mask = 1
	_viewport.world_2d = get_viewport().find_world_2d()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# A camera that processes asks for a new frame every time: only while the lens is open.
	_camera.process_mode = Node.PROCESS_MODE_DISABLED
	_viewport.add_child(_camera)
	add_child(_viewport)
	visible = false


## centre and radius in design units; contact is the point to enlarge, in canvas pixels.
func open(centre: Vector2, radius: float, unit: float, contact: Vector2, zoom: float) -> void:
	position = centre
	_radius = radius
	var side := maxi(2, roundi(radius * 2.0 * unit))
	_viewport.size = Vector2i(side, side)
	_camera.position = contact
	_camera.zoom = Vector2.ONE * zoom
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_camera.process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_camera.process_mode = Node.PROCESS_MODE_DISABLED


func _draw() -> void:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var around := Vector2.from_angle(TAU * i / 48.0)
		points.append(around * _radius)
		uvs.append(around * 0.5 + Vector2(0.5, 0.5))
	draw_colored_polygon(points, Color.WHITE, uvs, _viewport.get_texture())
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, EDGE, 2.0, true)
