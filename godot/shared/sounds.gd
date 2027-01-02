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
	"knock.domino": [
		[preload("res://sounds/own/pass_mesa_2.ogg"), 0.0],
		[preload("res://sounds/own/pass_pedra_3.ogg"), 0.0],
	],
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
		["shuffle_6-8590632c76d2f341.ogg", "8590632c76d2f34194cb8b50dd8ae9704b4a63d536ef1febd31fc0c08c07f32a", 12611, -5.6],
		["shuffle_7-af3f50cef5f10e30.ogg", "af3f50cef5f10e3001eee28b4ac86d01f0672b973422e135acb4337957e107c9", 12594, -5.6],
		["shuffle_8-bd20b8677f477ddf.ogg", "bd20b8677f477ddffb5c6b24ead2308bfa4054867bb32d0fd2c28e0d4c64b1a7", 12433, -5.5],
		["shuffle_9-753ea2b1f94c91ae.ogg", "753ea2b1f94c91ae6e76aca0ac28243cee11ddf2f98fa36f5f1d20240880fc1d", 12482, -2.0],
		["shuffle_10-5bebea957b6cff95.ogg", "5bebea957b6cff95fe8ddd62f81fe5e65e932efddb53139ca4352e9530af6374", 12574, -5.6],
		["shuffle_11-728b1857d0f61d0b.ogg", "728b1857d0f61d0bec1c1f9891c74fa3bdb17ce73c231f826ca25af5c346a320", 12262, -2.5],
		["shuffle_12-d79249b6780c23ad.ogg", "d79249b6780c23addf1dd1e0b286cd2067d782e82568d9dbb71c674dff82ef6c", 13083, -5.5],
		["shuffle_13-b30cefa9ecefe0fb.ogg", "b30cefa9ecefe0fb001d7f6e4b3209c7dd40255980e9d860d1c2fecf69feaa09", 13027, -5.5],
		["shuffle_14-a24a3c3626c64277.ogg", "a24a3c3626c64277e57791706bcb4e3530e66fe17481bd813d1cb172f1596599", 12920, -5.5],
		["shuffle_15-34a5872ad5d5e52b.ogg", "34a5872ad5d5e52ba1aaf77c7a83f036e388e3e8396d9887ef3a9ad588324999", 12692, -5.6],
		["shuffle_16-8374c5ac42f9811f.ogg", "8374c5ac42f9811f02393e94cd62f42c8f9c4e49293c386b1323d5aeea32a209", 13558, -5.6],
		["shuffle_17-7e043937bd691845.ogg", "7e043937bd691845f0176acb139db35250862c812ba62b503bdcc3cd984c88a5", 12567, -5.6],
	],
	"double": [
		["double_2-bcc7c7a6fe3dfb98.ogg", "bcc7c7a6fe3dfb98fb18ac0ada944ea12207969b64fc5e91f7f9ad1d0a1aa65d", 5608, 0.0],
		["double_3-689d33a40aedd66f.ogg", "689d33a40aedd66fb0547abb42b2bd641ccb1dca00108709ca67852b9ccf3cb4", 5504, -1.8],
		["double_4-7c2005b6bdbedf00.ogg", "7c2005b6bdbedf009b5f3c130caadc36d4a9a386067ba6895268bac31a2a8130", 5686, 0.0],
		["double_5-514e48117cb2ed6a.ogg", "514e48117cb2ed6a24a4b3c7ebe62afca0588b6df3a3f67d9569f2ce8e0e9525", 5526, -0.1],
		["double_6-4d6ca2795f44f861.ogg", "4d6ca2795f44f861671ffe7753421d82d354ab5e93c38f4798f57456dace0636", 5587, 0.0],
		["double_7-f9225665b5b74432.ogg", "f9225665b5b744329fe97b3395fc7e3263a5a39f90ec9442202af4ab345335c6", 5570, 0.0],
		["double_8-8ec3b2836853aedb.ogg", "8ec3b2836853aedbd9ae5b4e22381c98bac0fc368956314fc84699d4accb8da7", 5676, 0.0],
		["double_9-e2d91b3e1cfbad6a.ogg", "e2d91b3e1cfbad6ab9dea9b54dd0756e4477fada173723437fefb240e7d5ddd1", 5714, 0.0],
		["double_10-5e177da6b4099ea3.ogg", "5e177da6b4099ea338664157256227db1c7987507772ad06f73d4f8e849a815e", 6034, 0.0],
		["double_11-80cf8c00c159ed2d.ogg", "80cf8c00c159ed2d4ed4ec5391ec604863c06d9f02851e0368bd16ea84441fc7", 5875, 0.0],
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
	"knock.domino": [
		["pass_mesa_1-16d8d3d6c9ec01ef.ogg", "16d8d3d6c9ec01ef6d21d6c4519b016f9df55f211822b47feb9ab3c218553e2d", 8546, 0.0],
		["pass_mesa_3-e1743ea6f606224a.ogg", "e1743ea6f606224a651cff0fba456a1f7fa2d8bc52b82fd4d9510c439c7227f7", 8875, 0.0],
		["pass_mesa_4-b256bf4978cce4dc.ogg", "b256bf4978cce4dcddf3371bca891166c78e174a6bd71fc327098697a81304f1", 8626, 0.0],
		["pass_mesa_5-192f4f48ab978b0c.ogg", "192f4f48ab978b0cb780da01a1c1970222903062e639e1638b26986b539c67fd", 9038, 0.0],
		["pass_pedra_1-55b40602c9ee3e3f.ogg", "55b40602c9ee3e3f43aef299e801a151f6acab11abbb332c92c06ac5ebe7c628", 8479, 0.0],
		["pass_pedra_2-f60a706517351d47.ogg", "f60a706517351d474b634fff6d07f0cc6fda3709b6e11814a836a04e560f5c29", 8678, 0.0],
		["pass_pedra_4-2df6d12850b048d4.ogg", "2df6d12850b048d4d988190e083e2ae92c46821771c19f9a97eba7964045ca52", 8799, 0.0],
	],
	"tile": [
		["tile_4-fe8d5665dd74d1f8.ogg", "fe8d5665dd74d1f897f16e54325d33baaa268e4783da94f8e9207e7c8295e6b3", 5176, 0.0],
		["tile_5-dc3224459a034896.ogg", "dc3224459a03489632779bc2ba93e36fc701254aa78b78d4de3800113933aa7a", 4803, 0.0],
		["tile_6-c6332dff17cd98fa.ogg", "c6332dff17cd98fad0b47f54c453735157f913614092d1cb7dd74f6e414b388f", 5115, 0.0],
		["tile_7-ef8deb07eb6bcc3d.ogg", "ef8deb07eb6bcc3d338ec4651ba7885bc7c79d84a7cfca970465efc2eba45eb9", 5294, 0.0],
		["tile_8-85ac4e2e29e442bd.ogg", "85ac4e2e29e442bde13a35b5841a84b37515cc2d572428122d646b13dc2c1b4b", 5051, 0.0],
		["tile_9-fc61d9db7a9c8124.ogg", "fc61d9db7a9c8124ebc1b7703a94cacf3df2bd0425f46a7bc32073cbf504dda7", 4985, 0.0],
		["tile_10-e534a46f7fdfe17d.ogg", "e534a46f7fdfe17d00acbd6f6148d4ae53e6da146858e85a7a9f4149cc2b368d", 5155, 0.0],
		["tile_11-c5e3568dd886966b.ogg", "c5e3568dd886966bcc9a552e8cef9d073cbf7d243621b694087256d946a860ed", 5235, 0.0],
		["tile_12-0e95ab9f6e2f0f64.ogg", "0e95ab9f6e2f0f6449ffa14f8e7aeff7c3c137d0da94321b6e81a02c1817d299", 5218, 0.0],
		["tile_13-01066fbec1415c95.ogg", "01066fbec1415c95842fe4efe857e3709caa85233120735d265a569e6365cd3d", 5322, 0.0],
		["tile_14-b864e201fadc500e.ogg", "b864e201fadc500e9f2811ab9b7d04b746d886a92d9c4ec65452f927e78db6dc", 4993, 0.0],
	],
	"deal.domino": [
		["deal_8-99c19160613a9643.ogg", "99c19160613a9643ad269befc521aefef92a9bce943a057d021e424de65d394f", 5373, -1.3],
		["deal_9-dd4a01b1b0cbcbfc.ogg", "dd4a01b1b0cbcbfca54ee34fa850df58fe405ad60235c646b13966cc06770448", 5261, -4.1],
		["deal_10-289063104633153b.ogg", "289063104633153beb9f967c30c1cfc5f79438dd9adc586b6325009a4b7bdfc6", 5346, -4.0],
		["deal_11-640eb72b697e09a9.ogg", "640eb72b697e09a91cfc61db5e86cc861cd85b0b14090b51ca3b6fd4b9a398a0", 5219, -3.2],
		["deal_12-7b539a3e943bed8c.ogg", "7b539a3e943bed8c711eb66bc71147d425d4ca93ed6152b9fe6e0a0397d95bc1", 5317, -4.1],
		["deal_13-271da9c8c1f59bfb.ogg", "271da9c8c1f59bfba6820b44f7c45275487544a584c0e3984b1c63e496f8964e", 5302, -4.2],
		["deal_14-2265427ef035c107.ogg", "2265427ef035c1079024f0dbc67167720996953d5a2e2761bf2c25ecf30de474", 5284, -4.1],
		["deal_15-5e0693e73f9f3f06.ogg", "5e0693e73f9f3f0626931698f90fe739cba641e82aae414b4f6632ba379a2d99", 5297, -4.1],
		["deal_16-37186c55d13f5c65.ogg", "37186c55d13f5c653dceae5b39af98bbb4f9cef54aae4f06d3fe2666b1ed9382", 5243, -3.5],
		["deal_17-f72d0c08e36e9898.ogg", "f72d0c08e36e98982668ec65013b055a8feb9c4ec2097e955cdb4eb646606268", 5278, -3.9],
	],
	"draw.domino": [
		["draw_3-2b4335db74c6c49e.ogg", "2b4335db74c6c49e423abf0f5fb29fd43d0010c999cc9e0a297e1050424d4519", 5086, 0.0],
		["draw_4-69f9c43135513ef0.ogg", "69f9c43135513ef0fb7dac9ed86013ee9e9418ffca7566fd72ca8b48fa8102e3", 5123, 0.0],
		["draw_5-f15a40ee30baa482.ogg", "f15a40ee30baa482701c0f622ced5227d85199e77fb3623eea06460cb826236f", 5231, 0.0],
		["draw_6-4576a5663781038b.ogg", "4576a5663781038bad980cb079074dfdbbf0d5ed1be5c0ccb7e16e82c8ec2cd0", 5268, 0.0],
		["draw_7-a1dc35cf5db352fb.ogg", "a1dc35cf5db352fba7613410a7de586063d26752ccda57b4fcdb8f02a4214d19", 5130, 0.0],
		["draw_8-cff8838de1dd68af.ogg", "cff8838de1dd68afebd09f0cf6e94f1be7729d2cd5abe3462b99301c63b4a242", 4994, 0.0],
		["draw_9-b275c89abe9efba7.ogg", "b275c89abe9efba7693e022ab6e5bf62c5b67c428eb91e3f6c676e881b4abd56", 5072, 0.0],
		["draw_10-93f849f36455245b.ogg", "93f849f36455245b100f6815d8d1c0778707ebb48fda3ff3d2e99d3c5d6fa1ef", 5022, 0.0],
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
