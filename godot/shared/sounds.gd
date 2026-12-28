extends Node
## The sounds of the tables (res://sounds, from EmpireAssets; CREDITS.md there). The hub's sfxVolume sets
## how loud they are, and nothing plays at zero.

signal played(sound: String)

## Every take of every sound, with the dB that brings its file (never edited) to one level.
## A key with several takes plays them at random, never the same one twice in a row; a third number on a
## take makes it come out that many times as often. "name.soft", "name.mid"
## and "name.hard" answer to the strength of the play, "name.kind" to the variant the table passes (a kind of
## move, a direction), "name.kind.hard" to both; what has no takes of its own falls back towards "name".
## Ordered by priority, so that playing them all in this order drops none.
const STREAMS := {
	"button": [[preload("res://sounds/click_001.ogg"), -4.5]],
	"deal": [[preload("res://sounds/card-slide-2.ogg"), -11.4], [preload("res://sounds/card-slide-3.ogg"), -10.6]],
	"deal.domino": [
		[preload("res://sounds/own/deal_3.ogg"), -1.8],
		[preload("res://sounds/own/deal_4.ogg"), -5.3],
		[preload("res://sounds/own/deal_5.ogg"), -4.2],
		[preload("res://sounds/own/deal_7.ogg"), -5.7],
	],
	"shuffle": [
		[preload("res://sounds/own/shuffle_4.ogg"), -5.8],
		[preload("res://sounds/own/shuffle_5.ogg"), -8.4],
	],
	"draw": [[preload("res://sounds/card-slide-2.ogg"), -9.4], [preload("res://sounds/card-slide-3.ogg"), -8.6]],
	"draw.domino": [[preload("res://sounds/own/draw_1.ogg"), 0.0], [preload("res://sounds/own/draw_2.ogg"), 0.0]],
	"card": [[preload("res://sounds/bookPlace1.ogg"), -10.8], [preload("res://sounds/bookPlace2.ogg"), -11.5]],
	"tile": [
		[preload("res://sounds/own/tile_1.ogg"), -4.3],
		[preload("res://sounds/own/tile_2.ogg"), 0.0],
		[preload("res://sounds/own/tile_3.ogg"), 0.0, 8],
	],
	"double": [
		[preload("res://sounds/own/double_1.ogg"), 0.0],
		[preload("res://sounds/own/double_2.ogg"), 0.0],
		[preload("res://sounds/own/double_3.ogg"), -1.8],
	],
	"piece": [
		[preload("res://sounds/impactGeneric_light_000.ogg"), -9.1],
		[preload("res://sounds/impactGeneric_light_001.ogg"), -8.6],
	],
	"man_move": [
		[preload("res://sounds/own/man_move_1.ogg"), -5.2],
		[preload("res://sounds/own/man_move_2.ogg"), -6.8],
		[preload("res://sounds/own/man_move_3.ogg"), -7.6],
	],
	"ball": [
		[preload("res://sounds/own/ball_soft_5.ogg"), 0.0],
		[preload("res://sounds/own/ball_soft_7.ogg"), 0.0],
	],
	"ball.hard": [
		[preload("res://sounds/own/ball_hard_4.ogg"), -2.6],
	],
	"rail": [[preload("res://sounds/own/rail_2.ogg"), -6.7], [preload("res://sounds/own/rail_3.ogg"), -5.4]],
	"knock": [
		[preload("res://sounds/impactWood_medium_000.ogg"), -6.5],
		[preload("res://sounds/impactWood_medium_001.ogg"), -6.5],
	],
	"knock.domino": [[preload("res://sounds/own/pass_5.ogg"), 0.0]],
	"dice": [[preload("res://sounds/dice-throw-1.ogg"), -1.1], [preload("res://sounds/dice-throw-3.ogg"), -3.2]],
	"strike": [
		[preload("res://sounds/own/cue_soft_4.ogg"), -9.7],
		[preload("res://sounds/own/cue_soft_5.ogg"), -6.6],
	],
	"strike.hard": [
		[preload("res://sounds/own/cue_hard_1.ogg"), 0.0],
		[preload("res://sounds/own/cue_hard_2.ogg"), 0.0],
	],
	"pocket": [
		[preload("res://sounds/own/pocket_2.ogg"), -3.2],
		[preload("res://sounds/own/pocket_4.ogg"), -0.5],
		[preload("res://sounds/own/pocket_8.ogg"), 0.0],
	],
	"pocket_roll": [
		[preload("res://sounds/own/pocket_roll_1.ogg"), -4.4],
		[preload("res://sounds/own/pocket_roll_2.ogg"), -5.1],
		[preload("res://sounds/own/pocket_roll_3.ogg"), -10.7],
	],
	"capture": [
		[preload("res://sounds/impactWood_heavy_000.ogg"), -8.2],
		[preload("res://sounds/impactWood_heavy_001.ogg"), -8.1],
	],
	"man_take": [
		[preload("res://sounds/own/man_take_1.ogg"), -3.4],
		[preload("res://sounds/own/man_take_2.ogg"), -3.3],
		[preload("res://sounds/own/man_take_3.ogg"), -4.2],
	],
	"man_chain": [
		[preload("res://sounds/own/man_chain_1.ogg"), -2.1],
		[preload("res://sounds/own/man_chain_2.ogg"), -4.7],
		[preload("res://sounds/own/man_chain_3.ogg"), -2.1],
	],
	"refused": [[preload("res://sounds/error_004.ogg"), -8.3]],
	"tick": [[preload("res://sounds/tick_004.ogg"), -8.6]],
	"call": [[preload("res://sounds/bookPlace3.ogg"), -8.2]],
	"crown": [
		[preload("res://sounds/own/crown_1.ogg"), 0.0],
		[preload("res://sounds/own/crown_2.ogg"), 0.0],
		[preload("res://sounds/own/crown_3.ogg"), 0.0],
	],
	"break": [
		[preload("res://sounds/own/break_1.ogg"), -1.7],
		[preload("res://sounds/own/break_2.ogg"), 0.0],
		[preload("res://sounds/own/break_3.ogg"), 0.0],
	],
	"points": [
		[preload("res://sounds/jingles-pizzicato_06.ogg"), -8.3],
		[preload("res://sounds/jingles-pizzicato_14.ogg"), -7.7],
	],
	"round": [[preload("res://sounds/jingles-pizzicato_07.ogg"), -9.1]],
	"win": [
		[preload("res://sounds/jingles-pizzicato_00.ogg"), -6.5],
		[preload("res://sounds/jingles-pizzicato_08.ogg"), -6.4],
	],
	"loss": [
		[preload("res://sounds/jingles-pizzicato_09.ogg"), -8.1],
		[preload("res://sounds/jingles-pizzicato_12.ogg"), -8.2],
	],
	"tie": [[preload("res://sounds/jingles-pizzicato_11.ogg"), -8.2]],
}
const SOFT_BELOW := 0.35
const HARD_FROM := 0.5
## Long ones that are not laid over themselves: a second one while the first still sounds is dropped.
const ALONE := ["pocket_roll"]
## Who keeps a voice when all are busy; what is not here is 0.
const PRIORITY := {
	"knock": 1, "dice": 1, "strike": 1, "pocket": 1, "pocket_roll": 1, "capture": 1,
	"man_take": 1, "man_chain": 1, "refused": 2, "tick": 2, "call": 2,
	"crown": 2, "break": 2, "points": 2, "round": 2, "win": 3, "loss": 3, "tie": 3,
}
const VOICES := 8

var volume := 1.0:
	set(value):
		volume = value
		if value <= 0.0:
			for voice in _voices:
				voice.stop() # muting does not wait for the end of a clip
var rng := RandomNumberGenerator.new() # the sounds' own, so tests can seed it
var _voices: Array[AudioStreamPlayer] = []
var _ranks: Array[int] = [] # voice -> priority of what it plays
var _starts: Array[int] = [] # voice -> order in which it started
var _started := 0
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
	var key := key_for(STREAMS, sound, strength, variant)
	if sound in ALONE and _sounding(key):
		return
	var rank: int = PRIORITY.get(sound.get_slice(".", 0), 0)
	var at := _voice_for(rank)
	if at < 0:
		return
	_ranks[at] = rank
	_started += 1
	_starts[at] = _started
	var take := next_take(rng, STREAMS[key], _last.get(key, -1))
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


## Any take but the one played last (-1: none yet), each as often as its weight says (1 when it has none).
static func next_take(random: RandomNumberGenerator, takes: Array, last: int) -> int:
	var odds := PackedFloat32Array()
	for take: Array in takes:
		odds.append(take[2] if take.size() > 2 else 1.0)
	if last >= 0 and takes.size() > 1:
		odds[last] = 0.0
	return random.rand_weighted(odds)


func _sounding(key: String) -> bool:
	return _voices.any(func(voice: AudioStreamPlayer) -> bool:
		return voice.playing and STREAMS[key].any(func(take: Array) -> bool: return take[0] == voice.stream))


## A free voice, or the oldest of the least important ones; -1 when all of them matter more.
func _voice_for(rank: int) -> int:
	var found := 0
	for i in _voices.size():
		if not _voices[i].playing:
			return i
		if _ranks[i] < _ranks[found] or (_ranks[i] == _ranks[found] and _starts[i] < _starts[found]):
			found = i
	return found if _ranks[found] <= rank else -1
