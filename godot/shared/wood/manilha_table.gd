extends "res://shared/wood/card_table.gd"
## A card table with a vira (truco, capote): the 40 cards gathered, shuffled and dealt from the pile, and the paper of
## the manilha, which names the new one only as the vira turns.

const ManilhaPaper := preload("res://shared/wood/manilha_paper.gd")
const DECK := 40

# The composition of the canvas; each has a `heart`, a `hand` and its `hand_card`, a `pile` and a `panel`.
var _metrics: Dictionary = {}
var _shown := {} # what is on the table: the view, mid way through its moments
var _gathered := false # the cards are in the pile and the next hand is not yet dealt
var _untold := false # the next hand is being dealt and its vira has not turned: the manilha is not said yet


func _resize() -> void:
	_untold = false # a deal cut short shows its vira
	super()


func _heart() -> Vector2:
	return _metrics["heart"]


## The manilha as the table may say it: "" from the gathering of a hand until the next vira turns.
func _manilha() -> String:
	return "" if _gathered or _untold else _shown["manilha"]


func _tell_manilha() -> void:
	_untold = false
	_on_table_changed()


## The pile comes to the middle and every card goes back into it, to be shuffled there: the cards of `ids`, the vira
## and the backs the others hold at `spots`.
func _gather_hand(ids: Array, spots: Array) -> void:
	_gathered = true
	_shuffle_in(ids + ["vira"], spots, _metrics["hand_card"] * SHUFFLED, DECK)


## The table before the first deal of a match: `after` with no card on it, the pile whole in the middle and shuffled
## there, with nothing to gather.
func _shuffle_first(after: Dictionary, held: Array) -> void:
	_shown = after.duplicate(true)
	for key: String in held:
		_shown[key] = []
	for player: Dictionary in _shown["players"]:
		player["cards"] = 0
	_gathered = true
	_refresh(false)
	_deck.still(DECK)
	_deck.position = _middle()
	_deck.width = _metrics["hand_card"] * SHUFFLED
	_deck.shuffle(0.0)
	_sounds.play("shuffle.cards")


## A new hand dealt from the pile in the middle, `turns` and then the vira; the table has its cards laid already.
## Returns when the last card lands.
func _deal_from_middle(turns: Array) -> float:
	_deck.still(DECK) # from the middle, where it was shuffled
	_deck.position = _middle()
	_deck.width = _metrics["hand_card"] * SHUFFLED
	turns.append({"id": "vira"})
	var took := _deal(_deck, turns)
	_deck.slide(_pile_at(), _metrics["pile"], took, MOVE)
	_later(took + Wood.TURN_TIME / 2.0, _tell_manilha) # as the vira shows its face
	return took


## The pile at rest, holding `left`, unless it is on its way somewhere.
func _lay_pile(left: int) -> void:
	if _deck.busy():
		return
	_deck.still(DECK if _gathered else left)
	_deck.position = _middle() if _gathered else _pile_at()
	_deck.width = _metrics["hand_card"] * SHUFFLED if _gathered else _metrics["pile"]


## The manilha's paper: at the top left of the canvas, at its bottom where the canvas is wide and low, and across
## the bottom on a phone or a small frame.
func _panel_box() -> Rect2:
	var size: Vector2 = _metrics["panel"]
	var area := _area()
	if _shape() != "wide":
		return Rect2(Vector2(area.get_center().x - size.x / 2.0, area.end.y - size.y - 6.0), size)
	var y := area.end.y - size.y - 8.0 if _low(area) else area.position.y + 8.0
	return Rect2(Vector2(area.position.x + 10.0, y), size)


## The pile: across the canvas from the manilha's paper, at the top, or at the bottom where the paper is there.
func _pile_at() -> Vector2:
	var area := _area()
	var half := CardView.size_of(_metrics["pile"]) / 2.0
	var x := area.end.x - half.x - 10.0
	var wide := _shape() == "wide"
	if wide and _low(area):
		return Vector2(x, area.end.y - half.y - 8.0)
	return Vector2(x, area.position.y + half.y + (26.0 if wide else 14.0))


## The vira lies in the manilha's paper.
func _vira_spot() -> Vector2:
	var box := _panel_box()
	return Vector2(box.position.x + ManilhaPaper.VIRA_ROOM / 2.0 + 1.0, box.get_center().y)
