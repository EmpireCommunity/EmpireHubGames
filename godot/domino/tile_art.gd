extends Node
## The slabs of the tiles, each drawn once per face, turn and resting size into a texture. A tile is then a quad
## and its shadow, not some forty draw calls.

const Tile := preload("res://domino/tile_view.gd")

var black := false # the chosen set: false is today's, true the black one ("4")
var _unit := 1.0
var _made := {} # face, turn and width -> SubViewport


## The set this person chose by its number; an unknown one is today's. True when it changed.
func use(chosen: String) -> bool:
	var next := chosen == "4"
	if next == black:
		return false
	black = next
	return true


## unit: pixels of the canvas per table unit. True when the textures had to be dropped.
func fit(unit: float) -> bool:
	if is_equal_approx(unit, _unit):
		return false
	_unit = unit
	for view: SubViewport in _made.values():
		view.queue_free()
	_made.clear()
	return true


## Drops the faces no tile shows any more. shown: the keys the tiles on the table last drew. A freed texture must
## not be on screen, so it is what was drawn that counts, not what is about to be. Backs are few and stay.
func keep(shown: Dictionary) -> void:
	for key: String in _made.keys():
		if not shown.has(key) and not key.begins_with("[] "):
			_made[key].queue_free()
			_made.erase(key)


## {texture, size, key}: the slab of this face for a tile that rests this wide (table units), its size in units of
## Tile.BASE and the name it is kept under.
func slab(values: Array, turn: float, width: float) -> Dictionary:
	var quarter := posmod(roundi(turn / (PI / 2.0)), 4)
	var key := "%s %d %.1f" % [values, quarter, width]
	if black and not values.is_empty(): # backs are the same in every set
		key += " black"
	var pixels := width * _unit / Tile.BASE
	if not _made.has(key):
		_made[key] = _bake(values.duplicate(), quarter * PI / 2.0, pixels, black)
	var view: SubViewport = _made[key]
	return {"texture": view.get_texture(), "size": Vector2(view.size) / pixels, "key": key}


func _bake(values: Array, turn: float, pixels: float, dark: bool) -> SubViewport:
	var view := SubViewport.new()
	view.disable_3d = true
	view.transparent_bg = true
	view.size = Vector2i((Tile.CELL * pixels).ceil())
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var paper := Node2D.new()
	paper.position = Vector2(view.size) / 2.0
	paper.scale = Vector2.ONE * pixels
	paper.draw.connect(func() -> void: Tile.draw_slab(paper, values, turn, dark))
	view.add_child(paper)
	add_child(view)
	return view
