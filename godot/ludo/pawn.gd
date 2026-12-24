extends Node2D
## One pawn on the board. Drawn once at RADIUS and scaled to the room it has.

const Art := preload("res://ludo/art.gd")

const RADIUS := 50.0

var colour := 0:
	set(value):
		if value != colour:
			colour = value
			queue_redraw()


func _draw() -> void:
	Art.pawn(self, Vector2.ZERO, RADIUS, colour)
