extends RefCounted


class TestTable extends "res://shared/game_table.gd":
	var layouts := 0

	func _design_size() -> Vector2:
		return Vector2(800, 800)

	func _resize() -> void:
		layouts += 1
		super()


static func run(root: Window, check: Callable) -> void:
	var table := TestTable.new()
	root.add_child(table)
	var initial_layouts := table.layouts
	root.size_changed.emit()
	check.call(table.layouts == initial_layouts + 1, "an attached table responds to a resize")

	table._effects.play("capture", Vector2.ZERO, {"delay": 1.0})
	root.remove_child(table)
	root.size_changed.emit()
	check.call(table.layouts == initial_layouts + 1 and table._effects._shown.size() == 1,
			"a detached table and its effects ignore a resize")
	table.free()
