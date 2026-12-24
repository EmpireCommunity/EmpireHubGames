extends Node2D
## The wooden table under the dominoes (shared/wood), past the safe area to the edges of the canvas.

const Wood := preload("res://shared/wood/wood.gd")

var visible_area := Rect2():
	set(value):
		if value != visible_area:
			visible_area = value
			queue_redraw()


func _draw() -> void:
	Wood.table(self, visible_area)
