extends Node2D
## The table, drawn in table units: wood, cushions with the jaws of rules/pool, pockets, lines. The light comes from
## the top left of the drawing: faces towards it are pale, and the top and left cushions cast on the cloth.

const Table := preload("res://pool/geometry.gd")
const Modes := preload("res://pool/modes.gd")

const LINEN := preload("res://pool/cloth.webp")
const WALNUT := preload("res://shared/wood/walnut.webp")
const REPEAT := 256.0 # table units one tile of the linen or the walnut covers
const RAIL := Color(0.85, 0.85, 0.85)
const CUSHION := Color(0.82, 0.82, 0.82) # over the linen
const DOT := Color("f1e6cf")
const POCKET := Color("1a1210")
const LIP := Color("3a2618")
const LINE := Color(0.957, 0.937, 0.9, 0.4)
const SHADE := Color(0, 0, 0, 0.34)

var mode := ""
var turn := 0.0 # how the table is turned on screen: the light stays upper left


func _draw() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	# The table stands above the floor, its shadow to the right and down of the screen.
	var away := Vector2(8, 14).rotated(-turn)
	_box(Rect2(away, Table.TABLE), Color(0, 0, 0, 0.3), 44)
	_wood()
	_textured(PackedVector2Array([Vector2(38, 38), Vector2(962, 38), Vector2(962, 518), Vector2(38, 518)]), LINEN,
			Color.WHITE)
	_draw_cushions()
	for k in [1, 2, 3, 5, 6, 7]:
		_dot(Vector2(56 + 111.0 * k, 19))
		_dot(Vector2(56 + 111.0 * k, 537))
	for k in [1, 2, 3]:
		_dot(Vector2(19, 56 + 111.0 * k))
		_dot(Vector2(981, 56 + 111.0 * k))
	_draw_lines()
	for spot: Vector2 in Table.POCKET_SPOTS:
		_pocket(spot)


## A polygon of a seamless picture, one repeat every REPEAT units; `across` turns the grain to run up and down.
func _textured(points: PackedVector2Array, picture: Texture2D, tint: Color, across := false) -> void:
	var uvs := PackedVector2Array()
	for point in points:
		uvs.append((Vector2(point.y, point.x) if across else point) / REPEAT)
	draw_colored_polygon(points, tint, uvs, picture)


## The walnut rail, the grain along each side, mitred at the corners, with a line of light and one of shade.
func _wood() -> void:
	var outline := _rounded(Rect2(Vector2.ZERO, Table.TABLE), 40)
	_textured(outline, WALNUT, RAIL)
	for side: float in [0.0, 1.0]:
		var x0 := side * (Table.TABLE.x - 38.0)
		_textured(PackedVector2Array([Vector2(x0, 38), Vector2(x0 + 38, 38), Vector2(x0 + 38, 518), Vector2(x0, 518)]),
				WALNUT, RAIL, true)
	var light := Vector2(-1, -1).rotated(-turn)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var out := ((a + b) / 2.0 - Table.TABLE / 2.0) / (Table.TABLE / 2.0)
		var facing := clampf(out.dot(light), -1.0, 1.0)
		draw_line(a, b, Color(1, 0.92, 0.8, 0.45 * facing) if facing > 0.0 else Color(0, 0, 0, -0.4 * facing), 4.0, true)
	draw_rect(Rect2(36, 36, 928, 484), Color(0, 0, 0, 0.35), false, 4.0) # the bed sits under the rail


static func _rounded(rect: Rect2, corner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var centres := [rect.end - Vector2(corner, corner), Vector2(rect.position.x + corner, rect.end.y - corner),
			rect.position + Vector2(corner, corner), Vector2(rect.end.x - corner, rect.position.y + corner)]
	for quarter in 4:
		for step in 9:
			points.append(centres[quarter] + Vector2.from_angle((quarter + step / 8.0) * PI / 2.0) * corner)
	return points


## Each cushion runs from jaw to jaw on the edge of the cloth; its back is cut towards the pocket.
func _draw_cushions() -> void:
	var cloth := Table.CLOTH
	var corner := Table.CORNER_JAW * Table.PER_UNIT
	var left := Table.sim_to_table(Vector2(Table.SIDE_JAWS.x, 0)).x
	var right := Table.sim_to_table(Vector2(Table.SIDE_JAWS.y, 0)).x
	for edge in [[cloth.position.y, 38.0, Vector2(0, 1)], [cloth.end.y, 518.0, Vector2(0, -1)]]:
		var nose: float = edge[0]
		var back: float = edge[1]
		_cushion(Vector2(cloth.position.x + corner, nose), Vector2(left, nose), Vector2(left + 8, back),
				Vector2(cloth.position.x + corner - 14, back), edge[2])
		_cushion(Vector2(right, nose), Vector2(cloth.end.x - corner, nose), Vector2(cloth.end.x - corner + 14, back),
				Vector2(right - 8, back), edge[2])
	for edge in [[cloth.position.x, 38.0, Vector2(1, 0)], [cloth.end.x, 962.0, Vector2(-1, 0)]]:
		var nose: float = edge[0]
		var back: float = edge[1]
		_cushion(Vector2(nose, cloth.position.y + corner), Vector2(nose, cloth.end.y - corner),
				Vector2(back, cloth.end.y - corner + 14), Vector2(back, cloth.position.y + corner - 14), edge[2])


## a-b is the nose, c-d the back; towards points into the cloth.
func _cushion(a: Vector2, b: Vector2, c: Vector2, d: Vector2, towards: Vector2) -> void:
	var casts := towards.x + towards.y > 0.0
	if casts:
		var reach := towards * 16.0
		draw_polygon(PackedVector2Array([a, b, b + reach + Vector2(6, 6), a + reach + Vector2(6, 6)]),
				PackedColorArray([SHADE, SHADE, Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	# The rubber rises from the rail to the nose: its face is dark where it turns from the light.
	_textured(PackedVector2Array([a, b, c, d]), LINEN, CUSHION)
	draw_line(a, b, Color(1, 0.97, 0.92, 0.5 if not casts else 0.25), 2.0, true)


## A hole with a dark leather lip, the light on the edge that faces the window: lower right of the screen.
func _pocket(spot: Vector2) -> void:
	draw_circle(spot, 31, LIP, true, -1.0, true)
	var lit := PI / 4.0 - turn
	draw_arc(spot, 29.0, lit - 0.9, lit + 0.9, 24, Color(1, 0.86, 0.66, 0.4), 2.5, true)
	draw_circle(spot, 25, POCKET, true, -1.0, true)
	draw_circle(spot - Vector2(3, 3).rotated(-turn), 17, Color(0, 0, 0, 0.55), true, -1.0, true)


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


## A plain ivory dot set in the rail.
func _dot(at: Vector2) -> void:
	draw_circle(at + Vector2(1, 1.5).rotated(-turn), 5.0, Color(0, 0, 0, 0.3), true, -1.0, true)
	draw_circle(at, 4.6, DOT, true, -1.0, true)


func _box(rect: Rect2, fill: Color, corner: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(corner)
	box.corner_detail = 12
	draw_style_box(box, rect)
