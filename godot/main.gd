extends Node
## Scene loader: one scene per game, switched by the hub's "load".

const SCENES := {
	"capote": preload("res://capote/capote.tscn"),
	"domino": preload("res://domino/domino.tscn"),
	"checkers": preload("res://checkers/checkers.tscn"),
	"chess": preload("res://chess/chess.tscn"),
	"discard": preload("res://discard/discard.tscn"),
	"ludo": preload("res://ludo/ludo.tscn"),
	"pool": preload("res://pool/pool.tscn"),
	"truco": preload("res://truco/truco.tscn"),
}

@onready var _bridge: Node = $Bridge

var _game: Node
var _table := {}
var _settings := {}


func _ready() -> void:
	_bridge.received.connect(_on_message)
	_bridge.start()


func _on_message(message: Dictionary) -> void:
	match message["type"]:
		"load":
			_load(message["gameId"])
		"table":
			_table = message
			if _game:
				_game.apply_table(message)
		"settings":
			_settings = message
			if _game:
				_game.apply_settings(message)
		"update":
			if _game:
				_game.before_update(message)
				_game.apply_update(message)
		"rejected":
			if _game:
				_game.apply_rejected(message)
		"preview":
			if _game:
				_game.apply_preview(message)
		"result":
			if _game:
				_game.apply_result(message)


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
	if not SCENES.has(game_id):
		_bridge.send_error("unknown game: " + game_id.left(64))
		return
	_game = SCENES[game_id].instantiate()
	_game.intent.connect(_bridge.send_intent)
	_game.animated.connect(_bridge.send_animated)
	_game.preview.connect(_bridge.send_preview)
	_game.failed.connect(_bridge.send_error)
	add_child(_game)
	if not _settings.is_empty():
		_game.apply_settings(_settings)
	if not _table.is_empty():
		_game.apply_table(_table)
