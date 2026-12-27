extends Node
## The sounds of the tables (res://sounds, from EmpireAssets; CREDITS.md there). The hub's sfxVolume sets
## how loud they are, and nothing plays at zero.

signal played(sound: String)

## Every take of every sound, with the dB that brings its file (never edited) to one level.
## A key with several takes plays them at random, never the same one twice in a row. "name.soft", "name.mid"
## and "name.hard" answer to the strength of the play, "name.kind" to the variant the table passes (a kind of
## move, a direction), "name.kind.hard" to both; what has no takes of its own falls back towards "name".
## Ordered by priority, so that playing them all in this order drops none.
const STREAMS := {
	"button": [[preload("res://sounds/click_001.ogg"), -4.5]],
	"deal": [[preload("res://sounds/card-slide-2.ogg"), -11.4], [preload("res://sounds/card-slide-3.ogg"), -10.6]],
	"draw": [[preload("res://sounds/card-slide-2.ogg"), -9.4], [preload("res://sounds/card-slide-3.ogg"), -8.6]],
	"card": [[preload("res://sounds/bookPlace1.ogg"), -10.8], [preload("res://sounds/bookPlace2.ogg"), -11.5]],
	"tile": [[preload("res://sounds/impactWood_light_000.ogg"), -7.9], [preload("res://sounds/impactWood_light_001.ogg"), -6.2]],
	"piece": [[preload("res://sounds/impactGeneric_light_000.ogg"), -9.1], [preload("res://sounds/impactGeneric_light_001.ogg"), -8.6]],
	"ball": [[preload("res://sounds/chips-collide-1.ogg"), -2.0], [preload("res://sounds/chips-collide-2.ogg"), -3.0]],
	"rail": [[preload("res://sounds/impactSoft_medium_000.ogg"), -14.4]],
	"knock": [[preload("res://sounds/impactWood_medium_000.ogg"), -6.5], [preload("res://sounds/impactWood_medium_001.ogg"), -6.5]],
	"dice": [[preload("res://sounds/dice-throw-1.ogg"), -1.1], [preload("res://sounds/dice-throw-3.ogg"), -3.2]],
	"strike": [[preload("res://sounds/impactWood_light_000.ogg"), -3.9]],
	"pocket": [[preload("res://sounds/impactWood_medium_000.ogg"), -5.5]],
	"capture": [[preload("res://sounds/impactWood_heavy_000.ogg"), -8.2], [preload("res://sounds/impactWood_heavy_001.ogg"), -8.1]],
	"refused": [[preload("res://sounds/error_004.ogg"), -8.3]],
	"tick": [[preload("res://sounds/tick_004.ogg"), -8.6]],
	"call": [[preload("res://sounds/bookPlace3.ogg"), -8.2]],
	"points": [[preload("res://sounds/jingles-pizzicato_06.ogg"), -8.3], [preload("res://sounds/jingles-pizzicato_14.ogg"), -7.7]],
	"round": [[preload("res://sounds/jingles-pizzicato_07.ogg"), -9.1]],
	"win": [[preload("res://sounds/jingles-pizzicato_00.ogg"), -6.5], [preload("res://sounds/jingles-pizzicato_08.ogg"), -6.4]],
	"loss": [[preload("res://sounds/jingles-pizzicato_09.ogg"), -8.1], [preload("res://sounds/jingles-pizzicato_12.ogg"), -8.2]],
	"tie": [[preload("res://sounds/jingles-pizzicato_11.ogg"), -8.2]],
}
const SOFT_BELOW := 0.45
const HARD_FROM := 0.7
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
var rng := RandomNumberGenerator.new() # the sounds' own, so tests can seed it
var _last := {} # key -> take it played last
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


## strength (0..1] scales the volume of this one play; variant names a kind of move or a direction.
func play(sound: String, delay := 0.0, strength := 1.0, variant := "") -> void:
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(_due.bind(_batch, sound, strength, variant))
	else:
		_due(_batch, sound, strength, variant)


## Drops what was scheduled and has not played yet.
func hush() -> void:
	_batch += 1


func _due(batch: int, sound: String, strength: float, variant: String) -> void:
	var loudness := volume * strength
	if batch != _batch or loudness <= 0.0 or _voices.is_empty():
		return
	var rank: int = PRIORITY.get(sound.get_slice(".", 0), 0)
	var at := _voice_for(rank)
	if at < 0:
		return
	_ranks[at] = rank
	_started += 1
	_starts[at] = _started
	var key := key_for(STREAMS, sound, strength, variant)
	var take := next_take(rng, STREAMS[key].size(), _last.get(key, -1))
	_last[key] = take
	var voice := _voices[at]
	voice.stream = STREAMS[key][take][0]
	voice.volume_db = linear_to_db(minf(loudness, 1.0)) + STREAMS[key][take][1]
	voice.play()
	played.emit(sound)


static func key_for(table: Dictionary, sound: String, strength: float, variant := "") -> String:
	var band := ".soft" if strength < SOFT_BELOW else ".hard" if strength >= HARD_FROM else ".mid"
	if variant:
		var named := sound + "." + variant
		if table.has(named + band):
			return named + band
		if table.has(named):
			return named
	return sound + band if table.has(sound + band) else sound


## Any take but the one played last (-1: none yet).
static func next_take(random: RandomNumberGenerator, count: int, last: int) -> int:
	if last < 0 or count < 2:
		return random.randi_range(0, count - 1)
	return (last + random.randi_range(1, count - 1)) % count


## A free voice, or the oldest of the least important ones; -1 when all of them matter more.
func _voice_for(rank: int) -> int:
	var found := 0
	for i in _voices.size():
		if not _voices[i].playing:
			return i
		if _ranks[i] < _ranks[found] or (_ranks[i] == _ranks[found] and _starts[i] < _starts[found]):
			found = i
	return found if _ranks[found] <= rank else -1
