extends Node
## The sounds of the tables (res://sounds, from EmpireAssets; CREDITS.md there). The hub's sfxVolume sets
## how loud they are, and nothing plays at zero.

signal played(sound: String)

const STREAMS := {
	"tile": [preload("res://sounds/impactWood_light_000.ogg"), preload("res://sounds/impactWood_light_001.ogg")],
	"draw": [preload("res://sounds/card-slide-1.ogg")],
	"knock": [preload("res://sounds/impactWood_medium_000.ogg")],
	"capture": [preload("res://sounds/chips-collide-1.ogg"), preload("res://sounds/chips-collide-2.ogg")],
	"dice": [preload("res://sounds/die-throw-1.ogg"), preload("res://sounds/die-throw-2.ogg")],
	"points": [preload("res://sounds/chips-stack-1.ogg")],
	"strike": [preload("res://sounds/impactWood_light_000.ogg")],
	"ball": [
		preload("res://sounds/chips-collide-1.ogg"), preload("res://sounds/chips-collide-2.ogg"),
		preload("res://sounds/chips-collide-3.ogg"),
	],
	"rail": [preload("res://sounds/impactSoft_medium_000.ogg")],
	"pocket": [preload("res://sounds/impactWood_medium_000.ogg")],
}
const VOICES := 8

var volume := 1.0:
	set(value):
		volume = value
		if value <= 0.0:
			for voice in _voices:
				voice.stop() # muting does not wait for the end of a clip
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _takes := {} # sound -> how often it played, to alternate its variants
var _batch := 0


func _ready() -> void:
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)


## A voice still playing would keep its stream past the end of the program.
func _exit_tree() -> void:
	for voice in _voices:
		voice.stop()


## strength (0..1] scales the volume of this one play.
func play(sound: String, delay := 0.0, strength := 1.0) -> void:
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(_due.bind(_batch, sound, strength))
	else:
		_due(_batch, sound, strength)


## Drops what was scheduled and has not played yet.
func hush() -> void:
	_batch += 1


func _due(batch: int, sound: String, strength: float) -> void:
	var loudness := volume * strength
	if batch != _batch or loudness <= 0.0 or _voices.is_empty():
		return
	var takes: int = _takes.get(sound, 0)
	_takes[sound] = takes + 1
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = STREAMS[sound][takes % STREAMS[sound].size()]
	voice.volume_db = linear_to_db(minf(loudness, 1.0))
	voice.play()
	played.emit(sound)
