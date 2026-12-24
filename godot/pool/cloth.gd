extends Node2D
## The table, drawn in table units: wood, cushions with the jaws of rules/pool, pockets, lines. The light comes from
## the top left of the drawing: faces towards it are pale, and the top and left cushions cast on the cloth.

const Table := preload("res://pool/geometry.gd")
const Modes := preload("res://pool/modes.gd")

const WOOD := Color("6b4a32")
const WOOD_LIGHT := Color("9a7048")
const WOOD_DARK := Color("46301f")
const CUSHION := Color("3a2761")
const FELT := Color("4b3483")
const GOLD := Color("d4af37")
const LINE := Color(0.957, 0.937, 0.98, 0.35)
const SHADE := Color(0, 0, 0, 0.38)

var mode := ""
var _glow := GradientTexture2D.new() # the lamp over the cloth


func _init() -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 0.96, 1, 0.13), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.22)])
	gradient.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	_glow.gradient = gradient
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.45, 0.42)
	_glow.fill_to = Vector2(1.08, 0.9)
	_glow.width = 128
	_glow.height = 72


func _draw() -> void:
	# The table stands above the floor.
	_box(Rect2(Vector2(10, 18), Table.TABLE), Color(0, 0, 0, 0.28), 44)
	_box(Rect2(Vector2(3, 9), Table.TABLE), Color("170f26"), 42)
	_wood()
	draw_rect(Rect2(38, 38, 924, 480), FELT)
	draw_texture_rect(_glow, Rect2(38, 38, 924, 480), false)
	for cushion: Array in cushions():
		_cushion(cushion[0], cushion[1], cushion[2], cushion[3], cushion[4])
	for k in [1, 2, 3, 5, 6, 7]:
		_diamond(Vector2(56 + 111.0 * k, 19))
		_diamond(Vector2(56 + 111.0 * k, 537))
	for k in [1, 2, 3]:
		_diamond(Vector2(19, 56 + 111.0 * k))
		_diamond(Vector2(981, 56 + 111.0 * k))
	_draw_lines()
	for spot: Vector2 in Table.POCKET_SPOTS:
		_pocket(spot)


## A rounded slab, pale at the top left, with a bevel outside and one down to the cloth.
func _wood() -> void:
	var outline := rounded(Rect2(Vector2.ZERO, Table.TABLE), 40)
	var colours := PackedColorArray()
	for point in outline:
		var t := (point.x / Table.TABLE.x + point.y / Table.TABLE.y) / 2.0
		colours.append(WOOD_LIGHT.lerp(WOOD_DARK, t))
	draw_polygon(outline, colours)
	for i in 5: # grain
		var y := 8.0 + i * 5.5
		draw_line(Vector2(60, y), Vector2(940, y + 2), Color(WOOD, 0.35), 1.0, true)
		draw_line(Vector2(60, Table.TABLE.y - y), Vector2(940, Table.TABLE.y - y - 2), Color(WOOD, 0.35), 1.0, true)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var out := ((a + b) / 2.0 - Table.TABLE / 2.0) / (Table.TABLE / 2.0)
		var facing := clampf(-(out.x + out.y), -1.0, 1.0)
		draw_line(a, b, Color(1, 1, 1, 0.35 * facing) if facing > 0.0 else Color(0, 0, 0, -0.45 * facing), 4.0, true)
	# The lip round the bed: in shadow under the top and left sides, lit under the others.
	draw_line(Vector2(36, 36), Vector2(964, 36), Color(0, 0, 0, 0.55), 5.0, true)
	draw_line(Vector2(36, 36), Vector2(36, 520), Color(0, 0, 0, 0.55), 5.0, true)
	draw_line(Vector2(36, 520), Vector2(964, 520), Color(1, 0.9, 0.75, 0.35), 4.0, true)
	draw_line(Vector2(964, 36), Vector2(964, 520), Color(1, 0.9, 0.75, 0.35), 4.0, true)


static func rounded(rect: Rect2, corner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var centres := [rect.end - Vector2(corner, corner), Vector2(rect.position.x + corner, rect.end.y - corner),
			rect.position + Vector2(corner, corner), Vector2(rect.end.x - corner, rect.position.y + corner)]
	for quarter in 4:
		for step in 9:
			points.append(centres[quarter] + Vector2.from_angle((quarter + step / 8.0) * PI / 2.0) * corner)
	return points


## Each cushion runs from jaw to jaw on the edge of the cloth; its back is cut towards the pocket. One entry each:
## the nose a-b, the back c-d and the direction into the cloth.
static func cushions() -> Array:
	var cloth := Table.CLOTH
	var corner := Table.CORNER_JAW * Table.PER_UNIT
	var left := Table.sim_to_table(Vector2(Table.SIDE_JAWS.x, 0)).x
	var right := Table.sim_to_table(Vector2(Table.SIDE_JAWS.y, 0)).x
	var all: Array = []
	for edge in [[cloth.position.y, 38.0, Vector2(0, 1)], [cloth.end.y, 518.0, Vector2(0, -1)]]:
		var nose: float = edge[0]
		var back: float = edge[1]
		all.append([Vector2(cloth.position.x + corner, nose), Vector2(left, nose), Vector2(left + 8, back),
				Vector2(cloth.position.x + corner - 14, back), edge[2]])
		all.append([Vector2(right, nose), Vector2(cloth.end.x - corner, nose), Vector2(cloth.end.x - corner + 14, back),
				Vector2(right - 8, back), edge[2]])
	for edge in [[cloth.position.x, 38.0, Vector2(1, 0)], [cloth.end.x, 962.0, Vector2(-1, 0)]]:
		var nose: float = edge[0]
		var back: float = edge[1]
		all.append([Vector2(nose, cloth.position.y + corner), Vector2(nose, cloth.end.y - corner),
				Vector2(back, cloth.end.y - corner + 14), Vector2(back, cloth.position.y + corner - 14), edge[2]])
	return all


## a-b is the nose, c-d the back; towards points into the cloth.
func _cushion(a: Vector2, b: Vector2, c: Vector2, d: Vector2, towards: Vector2) -> void:
	var casts := towards.x + towards.y > 0.0
	if casts:
		var reach := towards * 16.0
		draw_polygon(PackedVector2Array([a, b, b + reach + Vector2(6, 6), a + reach + Vector2(6, 6)]),
				PackedColorArray([SHADE, SHADE, Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	# The rubber rises from the rail to the nose: its face is dark where it turns from the light.
	var top := CUSHION.lightened(0.04)
	var face := CUSHION.lightened(0.26) if not casts else CUSHION.lightened(0.14)
	draw_polygon(PackedVector2Array([a, b, c, d]), PackedColorArray([face, face, top.darkened(0.25), top.darkened(0.25)]))
	draw_line(a, b, Color(1, 0.95, 1, 0.55 if not casts else 0.3), 2.0, true)


## A leather collar round a hole: the far wall catches the light, the near one is in shadow.
func _pocket(spot: Vector2) -> void:
	draw_circle(spot, 32, Color("24170f"), true, -1.0, true)
	draw_circle(spot, 30, Color("5a3d28"), true, -1.0, true)
	draw_arc(spot, 28.5, PI, PI * 1.5, 24, Color(1, 0.88, 0.7, 0.45), 2.5, true)
	draw_arc(spot, 28.5, 0.0, PI * 0.5, 24, Color(0, 0, 0, 0.4), 2.5, true)
	draw_circle(spot, 25, Color("191222"), true, -1.0, true)
	draw_arc(spot, 22.5, -PI * 0.1, PI * 0.6, 24, Color(0.55, 0.45, 0.62, 0.45), 3.0, true)
	draw_circle(spot + Vector2(-2.5, -2.5), 20, Color("0a0711"), true, -1.0, true)
	draw_circle(spot + Vector2(-4, -4), 13, Color("040308"), true, -1.0, true)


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
	var points := PackedVector2Array([at + Vector2(0, -8), at + Vector2(5, 0), at + Vector2(0, 8), at + Vector2(-5, 0)])
	draw_colored_polygon(Transform2D(0.0, Vector2(1.0, 2.0)) * points, Color(0, 0, 0, 0.35))
	draw_colored_polygon(points, GOLD)
	draw_line(points[3], points[0], Color(1, 0.96, 0.75, 0.9), 1.0, true)


func _box(rect: Rect2, fill: Color, corner: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(corner)
	box.corner_detail = 12
	draw_style_box(box, rect)
