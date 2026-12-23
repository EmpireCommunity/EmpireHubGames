extends SubViewport
## The numbers 1 to 15 drawn once with the game's font, in a 4 x 4 grid, for the ball shader to sample.

const CELL := 128


func _init() -> void:
	size = Vector2i(CELL * 4, CELL * 4)
	transparent_bg = true
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ONCE


func setup(font: Font) -> void:
	var sheet := Node2D.new()
	sheet.draw.connect(func() -> void:
		for n in range(1, 16):
			var pixels := 100 if n < 10 else 84
			var width := font.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
			var centre := Vector2(n % 4, n / 4) * CELL + Vector2.ONE * CELL / 2.0
			var start := Vector2(-width / 2.0, (font.get_ascent(pixels) - font.get_descent(pixels)) / 2.0)
			sheet.draw_string(font, centre + start, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color.BLACK))
	add_child(sheet)
