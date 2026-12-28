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
	],
	"shuffle.cards": [ # the two riffles of a card table's pile, 0.9 s (card_deck.gd)
		[preload("res://sounds/own/shuffle_cards_1.ogg"), -4.8],
		[preload("res://sounds/own/shuffle_cards_2.ogg"), -5.2],
		[preload("res://sounds/own/shuffle_cards_3.ogg"), -5.3],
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
	],
	"capture": [
		[preload("res://sounds/impactWood_heavy_000.ogg"), -8.2],
		[preload("res://sounds/impactWood_heavy_001.ogg"), -8.1],
	],
	"man_take": [
		[preload("res://sounds/own/man_take_1.ogg"), -3.4],
	],
	"man_chain": [
		[preload("res://sounds/own/man_chain_1.ogg"), -2.1],
	],
	"refused": [[preload("res://sounds/error_004.ogg"), -8.3]],
	"tick": [[preload("res://sounds/tick_004.ogg"), -8.6]],
	"call": [[preload("res://sounds/bookPlace3.ogg"), -8.2]],
	"crown": [
		[preload("res://sounds/own/crown_1.ogg"), 0.0],
	],
	"break": [
		[preload("res://sounds/own/break_1.ogg"), -1.7],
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
## The takes kept outside the pack, in sounds-extra/ (tools/sounds.sh extra): [file, sha256, bytes, dB] and, when it
## has one, a weight. sound_fetch.gd brings them once a table is up; until then, and if one is refused, its key plays
## what it has, or nothing. The CI reads this table too (tools/godot/sounds-extra.ts).
const EXTRA := {
	"shuffle": [
		["shuffle_5-0e2ba343bd65e9f0.ogg", "0e2ba343bd65e9f028f5b197787c4bc6fc44bf8982b873b26f08dc89b84b3112", 13286, -8.4],
	],
	"double": [
		["double_2-bcc7c7a6fe3dfb98.ogg", "bcc7c7a6fe3dfb98fb18ac0ada944ea12207969b64fc5e91f7f9ad1d0a1aa65d", 5608, 0.0],
		["double_3-689d33a40aedd66f.ogg", "689d33a40aedd66fb0547abb42b2bd641ccb1dca00108709ca67852b9ccf3cb4", 5504, -1.8],
	],
	"pocket_roll": [
		["pocket_roll_2-1de5b122833b0219.ogg", "1de5b122833b0219ddcbf8c5c4a6668bc8babdaca088ce13db566f2780520807", 10268, -5.1],
		["pocket_roll_3-bfb741ccb0d2bd94.ogg", "bfb741ccb0d2bd94d91e8d469b35fd2e09e9988abc7b021fb2d799658ba5c554", 6624, -10.7],
	],
	"man_take": [
		["man_take_2-45e5ad8e8ae34405.ogg", "45e5ad8e8ae344051ee9192b76bee023d7fad81d784cd3e0a7b484883b416ee1", 5007, -3.3],
		["man_take_3-a7ea8967a125f26f.ogg", "a7ea8967a125f26f51310bfe16bcd46ce2633bf4d75f65f0afbae0cd58e35ac7", 5314, -4.2],
	],
	"man_chain": [
		["man_chain_2-bca1dc8294d1f310.ogg", "bca1dc8294d1f310f63d9c2d12eaa060d4406f05933720b28cd07dc57ac612f4", 5184, -4.7],
		["man_chain_3-7aacce2b7e73ee2a.ogg", "7aacce2b7e73ee2a71761653e76c7ad864f0a42a4077c5e3a8d3d66c32ea6379", 5138, -2.1],
	],
	"crown": [
		["crown_2-7bf780531d6519e4.ogg", "7bf780531d6519e4edec74231ecbb11fecfd1af5b787c90cc26d7e1140f8bd5c", 7287, 0.0],
		["crown_3-43b7eea92f20f10b.ogg", "43b7eea92f20f10bdb4c77e64dfe05538d20a6cdcfbf6fab2461a32e8776125e", 7956, 0.0],
	],
	"break": [
		["break_2-1450c9ae8078a0a1.ogg", "1450c9ae8078a0a1768f93c644efb1e48f6cd8039671ce10bb0b5f26c2273730", 9172, 0.0],
		["break_3-6b2635cf15196161.ogg", "6b2635cf15196161d695ac86f76203ff9c5843188479ac81a2e1c196ff5753a2", 8934, 0.0],
	],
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

## The takes there are now, for every table: those of the pack and those that have come since.
static var live: Dictionary = STREAMS.duplicate(true)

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
	var key := key_for(live, sound, strength, variant)
	if not live.has(key): # a new moment whose file has not come: silence
		return
	if sound in ALONE and _sounding(key):
		return
	var rank: int = PRIORITY.get(sound.get_slice(".", 0), 0)
	var at := _voice_for(rank)
	if at < 0:
		return
	_ranks[at] = rank
	_started += 1
	_starts[at] = _started
	var take := next_take(rng, live[key], _last.get(key, -1))
	_last[key] = take
	var voice := _voices[at]
	voice.stream = live[key][take][0]
	voice.volume_db = linear_to_db(minf(loudness, 1.0)) + live[key][take][1]
	voice.play()
	played.emit(sound)


## entry: one of EXTRA, with the stream its file gave.
static func add_take(key: String, entry: Array, stream: AudioStream) -> void:
	var take: Array = [stream, entry[3]]
	take.append_array(entry.slice(4))
	if not live.has(key):
		live[key] = []
	live[key].append(take)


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
		return voice.playing and live[key].any(func(take: Array) -> bool: return take[0] == voice.stream))


## A free voice, or the oldest of the least important ones; -1 when all of them matter more.
func _voice_for(rank: int) -> int:
	var found := 0
	for i in _voices.size():
		if not _voices[i].playing:
			return i
		if _ranks[i] < _ranks[found] or (_ranks[i] == _ranks[found] and _starts[i] < _starts[found]):
			found = i
	return found if _ranks[found] <= rank else -1
