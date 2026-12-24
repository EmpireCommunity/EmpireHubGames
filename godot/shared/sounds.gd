extends Node
## The sounds of the tables (res://sounds, from EmpireAssets; CREDITS.md there). The hub's sfxVolume sets
## how loud they are, and nothing plays at zero.

signal played(sound: String)

## Ordered by priority, so that playing them all in this order drops none.
## Ordered by priority, so that playing them all in this order drops none.
## Ordered by priority, so that playing them all in this order drops none.
const STREAMS := {
	"button": [preload("res://sounds/click_001.ogg")],
	"deal": [preload("res://sounds/card-slide-2.ogg"), preload("res://sounds/card-slide-3.ogg")],
	"draw": [preload("res://sounds/card-slide-2.ogg"), preload("res://sounds/card-slide-3.ogg")],
	"card": [preload("res://sounds/bookPlace1.ogg"), preload("res://sounds/bookPlace2.ogg")],
	"tile": [preload("res://sounds/impactWood_light_000.ogg"), preload("res://sounds/impactWood_light_001.ogg")],
	"piece": [preload("res://sounds/impactGeneric_light_000.ogg"), preload("res://sounds/impactGeneric_light_001.ogg")],
	"ball": [preload("res://sounds/chips-collide-1.ogg"), preload("res://sounds/chips-collide-2.ogg")],
	"rail": [preload("res://sounds/impactSoft_medium_000.ogg")],
	"knock": [preload("res://sounds/impactWood_medium_000.ogg"), preload("res://sounds/impactWood_medium_001.ogg")],
	"dice": [preload("res://sounds/dice-throw-1.ogg"), preload("res://sounds/dice-throw-3.ogg")],
	"strike": [preload("res://sounds/impactWood_light_000.ogg")],
	"pocket": [preload("res://sounds/impactWood_medium_000.ogg")],
	"capture": [preload("res://sounds/impactWood_heavy_000.ogg"), preload("res://sounds/impactWood_heavy_001.ogg")],
	"refused": [preload("res://sounds/error_004.ogg")],
	"tick": [preload("res://sounds/tick_004.ogg")],
	"call": [preload("res://sounds/bookPlace3.ogg")],
	"points": [preload("res://sounds/jingles-pizzicato_06.ogg"), preload("res://sounds/jingles-pizzicato_14.ogg")],
	"round": [preload("res://sounds/jingles-pizzicato_07.ogg")],
	"win": [preload("res://sounds/jingles-pizzicato_00.ogg"), preload("res://sounds/jingles-pizzicato_08.ogg")],
	"loss": [preload("res://sounds/jingles-pizzicato_09.ogg"), preload("res://sounds/jingles-pizzicato_12.ogg")],
	"tie": [preload("res://sounds/jingles-pizzicato_11.ogg")],
}
## dB for each take, which brings the files (they are not edited) to one level per sound.
const GAINS := {
	"button": [-4.5], "deal": [-11.4, -10.6], "draw": [-9.4, -8.6], "card": [-10.8, -11.5],
	"tile": [-7.9, -6.2], "piece": [-9.1, -8.6], "ball": [-2.0, -3.0], "rail": [-14.4], "knock": [-6.5, -6.5],
	"dice": [-1.1, -3.2], "strike": [-3.9], "pocket": [-5.5], "capture": [-8.2, -8.1], "refused": [-8.3],
	"tick": [-8.6], "call": [-8.2], "points": [-8.3, -7.7], "round": [-9.1], "win": [-6.5, -6.4],
	"loss": [-8.1, -8.2], "tie": [-8.2],
}
## Who keeps a voice when all are busy; what is not here is 0.
const PRIORITY := {
	"knock": 1, "dice": 1, "strike": 1, "pocket": 1, "capture": 1, "refused": 2, "tick": 2, "call": 2,
	"points": 2, "round": 2, "win": 3, "loss": 3, "tie": 3,
}
const VOICES := 8

var volume := 1.0:
	set(value):
		volume = value
		if value <= 0.0:
			for voice in _voices:
				voice.stop() # muting does not wait for the end of a clip
var _voices: Array[AudioStreamPlayer] = []
var _ranks: Array[int] = [] # voice -> priority of what it plays
var _starts: Array[int] = [] # voice -> order in which it started
var _started := 0
var _takes := {} # sound -> how often it played, to alternate its variants
var _batch := 0


func _ready() -> void:
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
		_ranks.append(0)
		_starts.append(0)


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
	var rank: int = PRIORITY.get(sound, 0)
	var at := _voice_for(rank)
	if at < 0:
		return
	_ranks[at] = rank
	_started += 1
	_starts[at] = _started
	var takes: int = _takes.get(sound, 0)
	_takes[sound] = takes + 1
	var take: int = takes % STREAMS[sound].size()
	var voice := _voices[at]
	voice.stream = STREAMS[sound][take]
	voice.volume_db = linear_to_db(minf(loudness, 1.0)) + GAINS[sound][take]
	voice.play()
	played.emit(sound)


## A free voice, or the oldest of the least important ones; -1 when all of them matter more.
func _voice_for(rank: int) -> int:
	var found := 0
	for i in _voices.size():
		if not _voices[i].playing:
			return i
		if _ranks[i] < _ranks[found] or (_ranks[i] == _ranks[found] and _starts[i] < _starts[found]):
			found = i
	return found if _ranks[found] <= rank else -1
