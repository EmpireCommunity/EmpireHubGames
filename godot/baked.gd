extends Node2D
## Something that does not move (a table, a board): its painter is drawn into a texture when it changes, and the
## texture is shown as a single quad. Without this, every plank and grain line is drawn again on every frame.

var _view := SubViewport.new()
var _painter: Node2D
var _area := Rect2()


## Takes the painter out of where it is; it keeps drawing itself as before.
func _init(painter: Node2D) -> void:
	_painter = painter
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	painter.draw.connect(func() -> void: _view.render_target_update_mode = SubViewport.UPDATE_ONCE)
	painter.get_parent().remove_child(painter)
	_view.add_child(painter)


## area: what is on screen, in the painter's units. unit: pixels of the canvas per unit.
func fit(area: Rect2, unit: float) -> void:
	_view.size = Vector2i((area.size * unit).ceil()).max(Vector2i(2, 2))
	_view.canvas_transform = Transform2D(0.0, Vector2.ONE * unit, 0.0, -area.position * unit)
	_area = Rect2(area.position, Vector2(_view.size) / unit)
	_painter.queue_redraw()
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_view.get_texture(), _area, false)
