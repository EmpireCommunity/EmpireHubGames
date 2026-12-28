extends Node
## Scene loader: one scene per game, switched by the hub's "load".

# Paths, not preloads: a table's scripts and pictures come into memory when it opens, not with the first screen. The
# export packs them all the same ("all_resources").
const SCENES := {
	"capote": "res://capote/capote.tscn",
	"domino": "res://domino/domino.tscn",
	"checkers": "res://checkers/checkers.tscn",
	"chess": "res://chess/chess.tscn",
	"discard": "res://discard/discard.tscn",
	"ludo": "res://ludo/ludo.tscn",
	"pool": "res://pool/pool.tscn",
	"truco": "res://truco/truco.tscn",
}

const Effects := preload("res://shared/effects.gd")
const LIGHT_RATIO := 1.5 # pixels of the canvas for each one of the page, at most, in the light quality

@onready var _bridge: Node = $Bridge

var _game: Node
var _full_ratio := 0.0 # the screen's own pixel ratio while the light quality holds a lower one
var _table := {}
var _settings := {}
var _sign := Label.new() # on screen while a table comes into memory, which holds the frame
var _held: Array[Dictionary] = [] # what arrived for the table that is still opening
var _opening := 0 # counts the loads: an older one that wakes up late does nothing
var _waiting := false
var _sound_fetch: Node # shared/sound_fetch.gd, once there is a table


func _ready() -> void:
	_sign.text = "Preparando a mesa"
	_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sign.hide()
	add_child(_sign)
	_bridge.received.connect(_on_message)
	_bridge.start()


func _on_message(message: Dictionary) -> void:
	# The table and the settings are kept as they are; what only the table can take waits for it, in order.
	if _waiting and message["type"] in ["update", "rejected", "preview", "result"]:
		_held.append(message)
		return
	match message["type"]:
		"load":
			_load(message["gameId"])
		"table":
			_table = message
			if _game:
				_game.take(message)
				_fetch_sounds()
		"settings":
			_settings = message
			_set_quality(message["light"])
			if _game:
				_game.apply_settings(message)
			_fetch_sounds()
		"update", "result": # the table lets a move on screen end before the next one
			if _game:
				_game.take(message)
		"rejected":
			if _game:
				_game.apply_rejected(message)
		"preview":
			if _game:
				_game.apply_preview(message)


## The light quality, for a weak phone: fewer pixels to fill, and no lamp or flying diamonds in the effects. The engine
## reads the page's devicePixelRatio on every frame, so the canvas follows at once.
func _set_quality(light: bool) -> void:
	Effects.light = light
	if not OS.has_feature("web"):
		return
	var page := JavaScriptBridge.get_interface("window")
	if light and _full_ratio == 0.0 and page.devicePixelRatio > LIGHT_RATIO:
		_full_ratio = page.devicePixelRatio
		page.devicePixelRatio = LIGHT_RATIO
	elif not light and _full_ratio > 0.0:
		page.devicePixelRatio = _full_ratio
		_full_ratio = 0.0


func _load(game_id: String) -> void:
	if _game:
		# A deferred "animated" of the old table must not reach the hub as if it were the new one's.
		_game.intent.disconnect(_bridge.send_intent)
		_game.animated.disconnect(_bridge.send_animated)
		_game.preview.disconnect(_bridge.send_preview)
		_game.failed.disconnect(_bridge.send_error)
		remove_child(_game)
		_game.queue_free()
		_game = null
		if _sound_fetch:
			_sound_fetch.table_removed()
	_opening += 1
	_held.clear()
	_waiting = false
	_sign.hide()
	if not SCENES.has(game_id):
		_bridge.send_error("unknown game: " + game_id.left(64))
		return
	# A table not yet in memory holds the frame while it loads (no threads on the web): say so first.
	if not ResourceLoader.has_cached(SCENES[game_id]):
		var turn := _opening
		_waiting = true
		_show_sign()
		# Two frames: the sign is drawn in the first, and the page has shown it by the second.
		await get_tree().process_frame
		await get_tree().process_frame
		if turn != _opening:
			return
		_waiting = false
		_sign.hide()
	var scene: PackedScene = load(SCENES[game_id])
	if scene == null:
		_bridge.send_error("table did not load: " + game_id)
		return
	_game = scene.instantiate()
	_game.intent.connect(_bridge.send_intent)
	_game.animated.connect(_bridge.send_animated)
	_game.preview.connect(_bridge.send_preview)
	_game.failed.connect(_bridge.send_error)
	add_child(_game)
	if not _settings.is_empty():
		_game.apply_settings(_settings)
	if not _table.is_empty():
		_game.apply_table(_table)
	var held := _held.duplicate()
	_held.clear()
	for message: Dictionary in held:
		_on_message(message)
	_fetch_sounds()


## The takes left out of the pack come once a table has something to draw, and only while there is volume.
func _fetch_sounds() -> void:
	var volume: float = _settings.get("sfxVolume", 0.0)
	if _sound_fetch: # it hears the volume with or without a table: one may be opening
		_sound_fetch.volume = volume
	if _game == null or _table.is_empty():
		return
	if _sound_fetch == null:
		# load, not preload: it brings the sounds into memory, which the first screen does without.
		_sound_fetch = load("res://shared/sound_fetch.gd").new()
		add_child(_sound_fetch)
		_sound_fetch.volume = volume
	_sound_fetch.table_drawn()


func _show_sign() -> void:
	var size := get_viewport().get_visible_rect().size
	_sign.size = size
	_sign.add_theme_font_size_override("font_size", roundi(20.0 * DisplayServer.screen_get_scale()))
	_sign.show()
