extends Node2D
## The table, drawn in table units: wood, cushions with the jaws of rules/pool, pockets, lines.

const Table := preload("res://pool/geometry.gd")
const Modes := preload("res://pool/modes.gd")

const WOOD := Color("6b4a32")
const FILLET := Color("8a6242")
const CUSHION := Color("3a2761")
const FELT := Color("4b3483")
const GOLD := Color("d4af37")
const LINE := Color(0.957, 0.937, 0.98, 0.35)

var mode := ""


func _draw() -> void:
	_box(Rect2(Vector2(0, 8), Table.TABLE), Color("120c1e"), 40)
	_box(Rect2(Vector2.ZERO, Table.TABLE), WOOD, 40)
	_box(Rect2(5, 5, 990, 546), Color.TRANSPARENT, 36, FILLET, 4)
	_box(Rect2(38, 38, 924, 480), FELT, 10)
	_draw_cushions()
	for k in [1, 2, 3, 5, 6, 7]:
		_diamond(Vector2(56 + 111.0 * k, 19))
		_diamond(Vector2(56 + 111.0 * k, 537))
	for k in [1, 2, 3]:
		_diamond(Vector2(19, 56 + 111.0 * k))
		_diamond(Vector2(981, 56 + 111.0 * k))
	_draw_lines()
	for spot: Vector2 in Table.POCKET_SPOTS:
		draw_circle(spot, 30, Color("3e2a1c"), true, -1.0, true)
		draw_circle(spot, 25, Color("0d0a14"), true, -1.0, true)


## Each cushion runs from jaw to jaw on the edge of the cloth; its back is cut towards the pocket.
func _draw_cushions() -> void:
	var cloth := Table.CLOTH
	var corner := Table.CORNER_JAW * Table.PER_UNIT
	var left := Table.sim_to_table(Vector2(Table.SIDE_JAWS.x, 0)).x
	var right := Table.sim_to_table(Vector2(Table.SIDE_JAWS.y, 0)).x
	for edge in [[cloth.position.y, 38.0], [cloth.end.y, 518.0]]:
		var nose: float = edge[0]
		var back: float = edge[1]
		_cushion(Vector2(cloth.position.x + corner, nose), Vector2(left, nose), Vector2(left + 8, back),
				Vector2(cloth.position.x + corner - 14, back))
		_cushion(Vector2(right, nose), Vector2(cloth.end.x - corner, nose), Vector2(cloth.end.x - corner + 14, back),
				Vector2(right - 8, back))
	for edge in [[cloth.position.x, 38.0], [cloth.end.x, 962.0]]:
		var nose: float = edge[0]
		var back: float = edge[1]
		_cushion(Vector2(nose, cloth.position.y + corner), Vector2(nose, cloth.end.y - corner),
				Vector2(back, cloth.end.y - corner + 14), Vector2(back, cloth.position.y + corner - 14))


func _cushion(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([a, b, c, d]), CUSHION)
	draw_line(a, b, CUSHION.lightened(0.12), 1.5, true)


## The head string, or the D of regra brasileira.
func _draw_lines() -> void:
	if mode == Modes.BRASILEIRA:
		var centre := Table.sim_to_table(Table.D_CENTRE)
		var radius := Table.D_RADIUS * Table.PER_UNIT
		draw_line(Vector2(centre.x, Table.CLOTH.position.y), Vector2(centre.x, Table.CLOTH.end.y), LINE, 2.0, true)
		draw_arc(centre, radius, PI / 2.0, PI * 1.5, 32, LINE, 2.0, true)
	else:
		var x := Table.sim_to_table(Vector2(Table.HEAD_STRING, 0)).x
		draw_line(Vector2(x, Table.CLOTH.position.y), Vector2(x, Table.CLOTH.end.y), LINE, 2.0, true)


func _diamond(at: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -8), at + Vector2(5, 0), at + Vector2(0, 8), at + Vector2(-5, 0)]), GOLD)


func _box(rect: Rect2, fill: Color, corner: int, border := Color.TRANSPARENT, width := 0) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.draw_center = fill.a > 0.0
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(corner)
	box.corner_detail = 12
	draw_style_box(box, rect)
