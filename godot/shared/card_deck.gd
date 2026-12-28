extends Node2D
## The pile of a card table: backs stacked as high as what is left in it, shuffled where it lies and dealt from its
## top. It decides nothing: the table says how many are left and how many leave (shared/wood/card_table.gd, `_deal`).

const CardView := preload("res://shared/card_view.gd")

const SHUFFLE := 0.9 # two riffles, long enough to be seen
const FLIGHT := 0.3 # one dealt card, from the pile to its place
const GAP := 0.1 # the most between two cards of a deal
const SPAN := 0.85 # from the first card to the last, however many are dealt: the server holds 5 s after a hand
const PER_LAYER := 3 # cards to one edge seen on the side of the stack
const STEP := Vector2(-0.7, -1.1) # one edge to the next: up and left, the window is upper left

var art: Node # cards.gd of the table
var per_layer := PER_LAYER # a bigger deck packs more to an edge, or its stack stands too high
var width := 56.0:
	set(value):
		width = value
		queue_redraw()
var left := 0: # cards in it
	set(value):
		left = value
		queue_redraw()
var _split := 0.0: # 0 squared; through a riffle on the way to 1
	set(value):
		_split = value
		queue_redraw()
var _tweens: Array[Tween] = []


func _init(card_art: Node) -> void:
	art = card_art


## Between two cards of a deal of so many.
static func gap(cards: int) -> float:
	return minf(GAP, SPAN / maxf(cards - 1, 1.0))


## From the first card leaving to the last one landing.
static func deal_time(cards: int) -> float:
	return gap(cards) * (cards - 1) + FLIGHT


## The seat of each card of a deal, one at a time around the table, `per` to each, from `first` (or from the start).
static func turns(seats: Array, first: int, per: int) -> Array:
	var at := maxi(0, seats.find(first))
	var order := seats.slice(at) + seats.slice(0, at)
	var out := []
	for i in per:
		out.append_array(order)
	return out


## Where its top card lies, which is where a dealt card comes from; `cards` to ask of a pile not yet that high.
func top(cards := -1) -> Vector2:
	return position + STEP * _layers(left if cards < 0 else cards)


func busy() -> bool:
	return _tweens.any(func(tween: Tween) -> bool: return tween.is_running())


## Squared, with so many cards, nothing of it on the way.
func still(cards: int) -> void:
	for tween in _tweens:
		tween.kill()
	_tweens.clear()
	_split = 0.0
	scale = Vector2.ONE
	left = cards


## `after` seconds from now it holds so many: the cards gathered have arrived.
func fill(cards: int, after: float) -> void:
	_tween(after).tween_callback(func() -> void: left = cards)


## It goes, with what is in it, to lie at `to` with cards this wide: to the middle to be shuffled and dealt, and back.
## The way there is scaled: a width of its own on every frame would bake a new back for each.
func slide(to: Vector2, card_width: float, after: float, time: float) -> void:
	var tween := _tween(after)
	tween.tween_property(self, "position", to, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(self, "scale", Vector2.ONE * card_width / width, time)
	tween.tween_callback(func() -> void:
		width = card_width
		scale = Vector2.ONE)


## Cut in two, riffled and squared, twice, `after` seconds from now.
func shuffle(after: float) -> void:
	var tween := _tween(after)
	for riffle in 2:
		tween.tween_property(self, "_split", 1.0, SHUFFLE / 2.0).from(0.0)
	tween.tween_callback(func() -> void: _split = 0.0)


## So many cards leave it, one every `every` seconds, the first `after` seconds from now.
func leave(cards: int, after: float, every: float) -> void:
	var tween := _tween(after)
	for i in cards:
		tween.tween_callback(func() -> void: left -= 1)
		tween.tween_interval(every)


func _tween(after: float) -> Tween:
	var tween := create_tween()
	tween.tween_interval(maxf(after, 0.001))
	_tweens.append(tween)
	return tween


func _layers(cards: int) -> int:
	return ceili(cards / float(per_layer))


func _draw() -> void:
	if left <= 0:
		return
	var size := CardView.size_of(width)
	var back: Dictionary = art.face("", width)
	if _split > 0.0:
		_draw_riffle(back["texture"], size)
		return
	art.shadow(self, Rect2(-size / 2.0, size), 0.4, 0.0)
	for i in _layers(left):
		draw_texture_rect(back["texture"], Rect2(STEP * i - size / 2.0, size), false)
	art.smooth(self, Rect2(STEP * _layers(left) - size / 2.0, size), Color.WHITE)


## The two halves draw apart, their cards fall into the middle turn about, and the pile is squared.
func _draw_riffle(back: Texture2D, size: Vector2) -> void:
	var apart := smoothstep(0.0, 0.25, _split) * (1.0 - smoothstep(0.82, 1.0, _split))
	var away := Vector2(width * 0.72 * apart, 0.0)
	for side: float in [-1.0, 1.0]:
		_lay(back, size, away * side, side * 0.16 * apart)
	for i in 10: # five from each half, lower ones first
		var fallen := smoothstep(0.25 + i * 0.055, 0.35 + i * 0.055, _split)
		if fallen <= 0.0:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var from := away * side + Vector2(0.0, -10.0)
		_lay(back, size, from.lerp(Vector2(0.0, -1.3 * i), fallen), side * 0.16 * (1.0 - fallen))


func _lay(back: Texture2D, size: Vector2, at: Vector2, angle: float) -> void:
	draw_set_transform(at, angle)
	art.shadow(self, Rect2(-size / 2.0, size), 0.2, angle, Transform2D(angle, at))
	draw_texture_rect(back, Rect2(-size / 2.0, size), false)
	art.smooth(self, Rect2(-size / 2.0, size), Color.WHITE)
	draw_set_transform(Vector2.ZERO)
