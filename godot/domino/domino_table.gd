extends "res://shared/game_table.gd"
## The dominoes table. It decides no rule: it draws view, events and secret, and offers only the legal intents.

const Model := preload("res://domino/model.gd")
const ChainLayout := preload("res://domino/chain_layout.gd")
const HandLayout := preload("res://domino/hand_layout.gd")
const Tiles := preload("res://domino/palette.gd")
const TileView := preload("res://domino/tile_view.gd")
const Seats := preload("res://domino/seats.gd")
const Duplas := preload("res://domino/duplas.gd")
const Deal := preload("res://domino/deal.gd")
const TileArt := preload("res://domino/tile_art.gd")
const Baked := preload("res://baked.gd")
const Wood := preload("res://shared/wood/wood.gd")
const Ending := preload("res://shared/wood/ending.gd")

# Safe areas (ux.md): wide when the canvas is at least as wide as it is tall.
const WIDE := {
	"size": Vector2(800, 510), "chain": Rect2(12, 12, 776, 340), "tile": 48.0, "hand_x": 400.0,
	"hand_width": 780.0, "baseline": 388.0, "target": 58.0, "boneyard": Rect2(696, 8, 96, 208),
}
const TALL := {
	"size": Vector2(380, 500), "chain": Rect2(8, 8, 364, 344), "tile": 38.0, "hand_x": 190.0,
	"hand_width": 368.0, "baseline": 376.0, "target": 44.0, "boneyard": Rect2(8, 0, 364, 46),
}
const PILE_COLUMN := 92.0 # each side of a wide chain, while the boneyard stands at one of them
const PILE_ROW := 44.0 # over a tall chain
const LIFT := 22.0
# How high a tile of the hand is held above the table (TileView.lift).
const RAISED := 0.3
const CHOSEN := 0.65
const DRAG_START := 8.0
const MOVE := 0.22
const PASS_HOLD := 0.6
const REVEAL_HOLD := 1.1
const FINAL_STAY := 1.5 # the last hands on their own before "animated": they alone explain the result (2.8 s in all)
const CLOSE_HOLD := 0.5 # the finished chain stays this long before the next hand takes the table
const REVEAL_STAY := 6.0 # a Duplas hand's result, over the next hand, unless tapped before
const REVEAL_READ := 1.75 # the hands left over are looked at this long before they are gathered for the next one
const TALL_MOST := 640.0 # a tall canvas is used up to here: more room for the chain
const WIDE_MOST := 1150.0 # and a wide one up to here
const REFUSAL := "Essa peça não encaixa"
const UNFIT := Color("e4dfd6") # over a tile that fits neither end: ivory still
const WAITING := Color("f1eee8") # over the hand while another seat plays
const SHEET := 44.0 # the paper at the foot: whose turn, and the way out
# The keyboard's targets that are not a tile of the hand, whose key is never negative.
const KEY_LEFT_END := -1
const KEY_RIGHT_END := -2
const KEY_PILE := -3
const KEY_PASS := -4
const KEY_REVEAL := -5

@onready var _board: Node2D = $Board
@onready var _underlay: Node2D = $Underlay
@onready var _tiles_root: Node2D = $Tiles
@onready var _overlay: Node2D = $Overlay

var _metrics: Dictionary = WIDE
var _view := {}
var _hand: Array = [] # tiles of this seat
var _spectating := true # no secret: hands stay face down

var _order: Array[int] = [] # hand keys, as the person arranged them
var _anchor := -1
var _last_play := -1
var _reveal := {}
var _reveal_shown := false
var _reveal_id := 0 # which hand's result the timers belong to
var _reveal_closes := false # the next hand is underneath, so the result goes away by itself
var _sent := "" # the kind of intent that waits for the server
var _closing := false # the finished hand of pairs is on screen, the next not yet dealt
var _pending_key := -1
var _parked: Variant = null # where a dragged tile waits for the server
var _selected := -1
var _press := {}

var _nodes := {} # id -> TileView: tile key, -1 - i for a face-down hand tile, -100 - i for one of the boneyard
var _reveal_nodes: Array[Node2D] = []
var _targets := {} # end -> Rect2
var _hits := {} # hand key -> Rect2
var _goals := {} # id -> where each tile rests
var _hand_top := 0.0
var _motion: Tween
var _note := "" # why the last tap did nothing
var _pill := Node2D.new()
var _words := Node2D.new() # the sentence about the keys, over the table and the keyboard's mark
var _ending := Ending.new() # how the match ends on the wood
var _said: Array = ["", false]
var _art := TileArt.new()
var _table_art: Node2D # the wooden table, drawn once
var _deal_move := Deal.new(_art) # the shuffle and the deal of a new hand
var _dealing := false # nothing is offered until the hands are whole
var _deal_length := 0.0


func _ready() -> void:
	_table_art = Baked.new(_board)
	add_child(_table_art)
	move_child(_table_art, 0)
	add_child(_art)
	_underlay.draw.connect(_draw_underlay)
	_overlay.draw.connect(_draw_overlay)
	_pill.draw.connect(_draw_pill)

	_deal_move.z_index = 4
	_deal_move.finished.connect(func() -> void: # what may be played is lifted once the hands are whole
		_dealing = false
		_refresh(true))
	add_child(_deal_move)
	add_child(_pill) # over the tiles of a result too
	add_child(_ending)
	_words.z_index = 20
	_words.draw.connect(func() -> void:
		_draw_notice(_words, Vector2(_metrics["size"].x / 2.0, _hand_top - LIFT - 36.0))) # clear of a lifted tile and its mark
	add_child(_words)
	super()
	_bold.base_font = Wood.FACE # the wood's one type, over the base table's
	_bold.variation_embolden = 0.0


func _design_size() -> Vector2:
	_metrics = wide(get_viewport_rect().size) if _wide else tall(get_viewport_rect().size)
	return _metrics["size"]


## The wide composition, as wide as the canvas allows: the hand stays in the middle and the chain gets the rest.
static func wide(canvas: Vector2) -> Dictionary:
	var width := clampf(WIDE["size"].y * canvas.x / maxf(canvas.y, 1.0), WIDE["size"].x, WIDE_MOST)
	var more: float = width - WIDE["size"].x
	var metrics := WIDE.duplicate()
	metrics["size"] = Vector2(width, WIDE["size"].y)
	metrics["chain"] = WIDE["chain"].grow_side(SIDE_RIGHT, more)
	metrics["boneyard"] = Rect2(WIDE["boneyard"].position + Vector2(more, 0), WIDE["boneyard"].size)
	metrics["hand_x"] = width / 2.0
	return metrics


## The tall composition, as high as the canvas allows: the hand stays at the foot and the chain gets the rest.
static func tall(canvas: Vector2) -> Dictionary:
	var height := clampf(TALL["size"].x * canvas.y / maxf(canvas.x, 1.0), TALL["size"].y, TALL_MOST)
	var more: float = height - TALL["size"].y
	var metrics := TALL.duplicate()
	metrics["size"] = Vector2(TALL["size"].x, height)
	metrics["chain"] = TALL["chain"].grow_side(SIDE_BOTTOM, more)
	metrics["baseline"] = TALL["baseline"] + more
	return metrics


func _set_visible_area(area: Rect2) -> void:
	_board.visible_area = area
	_table_art.fit(area, scale.x)
	if _art.fit(scale.x):
		for node: Node2D in _nodes.values():
			node.queue_redraw()


## A table message alone never lays the table out again: that would cut a flight, the deal or a drag.
func _on_table_changed() -> void:
	for key: int in _hits:
		if _nodes.has(key):
			_shade(_nodes[key], _shade_of(key))
	_underlay.queue_redraw()
	_overlay.queue_redraw()


## How bright a tile of this person's hand is: what fits neither end, and all of it while another seat plays.
func _shade_of(key: int) -> Color:
	if (_offers("play") or _sent == "play") and key != _pending_key and _plays_of(key).is_empty():
		return UNFIT
	var waits: bool = _result.is_empty() and not _turn_seats.is_empty() and _your_seat != null \
			and not _turn_seats.has(int(_your_seat))
	return WAITING if waits else Color.WHITE


static func _shade(node: Node2D, shade: Color) -> void:
	node.modulate = shade


func _cancel_input() -> void:
	_press = {}
	_selected = -1
	_note = ""
	_parked = null # measured in the layout that may be going away


func _accepts_input() -> bool:
	return not _view.is_empty()


func apply_result(message: Dictionary) -> void:
	super(message)
	_underlay.queue_redraw()
	_overlay.queue_redraw()


func apply_update(message: Dictionary) -> void:
	var view := Model.view(message["view"])
	var secret := {}
	if message["secret"] != null:
		secret = Model.secret(message["secret"])
	if view.is_empty() or (message["secret"] != null and secret.is_empty()):
		failed.emit("malformed domino update")
		return
	var events := Model.events(message["events"])
	var moving: bool = message["animate"] and not _reduced
	var ending := {}
	var closing := {} # the play that ended the hand
	for event in events:
		if event["type"] == "round_end":
			ending = event
		elif event["type"] == "play":
			closing = event
	# Duplas deals the next hand in the same update that ends one.
	var dealt: bool = not _view.is_empty() and view["round"] != _view["round"]

	_seq = message["seq"]
	_forget_result(_seq)
	_ending.stop()
	_settle_round += 1
	if not ending.is_empty():
		_reveal = ending
		_reveal_id += 1
		_reveal_shown = false
		# A match that goes on arrives with the next hand dealt; a finished one keeps its last chain.
		_reveal_closes = not view["teams"].is_empty() and view["chain"].is_empty()
	elif not _reveal_closes:
		# Nothing of a finished match may cover what comes next: a rematch does not reload the scene.
		_close_reveal(_reveal_id)

	var deals: bool = message["animate"] and not _reduced and _is_new_hand(view)
	# The finished chain is seen before the result, in every mode; reduced motion takes the movement, not the wait.
	var wait := 0.0
	var over: bool = not ending.is_empty() and not _reveal_closes
	if message["animate"] and not ending.is_empty():
		# A match that ends plays its effect over the chain first, then opens the result (DESIGN.md).
		wait = MOVE + (Ending.LIFE["win"] if over else CLOSE_HOLD)
	# In motion the hands left over are seen first, and then gathered; without it they lie over the next hand.
	var read: float = REVEAL_READ if wait > 0.0 and dealt and deals else 0.0
	if wait > 0.0 and dealt:
		_show_closing(closing)
		get_tree().create_timer(wait + read).timeout.connect(
				_deal.bind(_settle_round, view, secret, events, false, message["animate"]))
	else:
		_deal(_settle_round, view, secret, events, moving, message["animate"])

	if not ending.is_empty():
		if wait > 0.0:
			get_tree().create_timer(wait).timeout.connect(_show_reveal.bind(_reveal_id, moving, message["animate"]))
		else:
			_show_reveal(_reveal_id)

	if message["animate"]:
		_sound_events(events, MOVE if moving else 0.0, wait, dealt)
	var hold := MOVE if moving else 0.0
	if message["animate"]:
		if events.any(func(event: Dictionary) -> bool: return event["type"] == "pass"):
			hold = PASS_HOLD
		if moving:
			hold = maxf(hold, MOVE * _draws(events))
		if not ending.is_empty():
			hold = MOVE + FINAL_STAY if over else wait + REVEAL_HOLD
	if deals: # one still to come has the closed chain to gather
		hold = wait + read + Deal.length(Deal.turns(_counts(view["players"])).size(), true) \
				if wait > 0.0 and dealt else _deal_length
	_settle_after(hold, _seq)
	if over and message["animate"]:
		_rest_at = Time.get_ticks_msec() + int(MOVE * 1000.0) # the end effect starts here, not after the hold


## A new round, or a rematch: the chain that was there is gone. Also the table's first sight of a match.
func _is_new_hand(view: Dictionary) -> bool:
	if _view.is_empty():
		return view["chain"].is_empty()
	return view["round"] != _view["round"] or (view["chain"].is_empty() and not _view["chain"].is_empty())


## A tile is heard when it lands, a hand that the match goes past when its result opens. The end of a match is
## the shared layer's to tell.
func _sound_events(events: Array[Dictionary], landing: float, opening: float, goes_on: bool) -> void:
	var draws := 0
	for event in events:
		match event["type"]:
			"play":
				var double: bool = event["tile"][0] == event["tile"][1]
				_sounds.play("double" if double else "tile", landing)
			"draw":
				_sounds.play("draw", MOVE * mini(draws, 3), 1.0, "domino")
				draws += 1
			"pass":
				_sounds.play("knock", 0.0, 1.0, "domino")
			"round_end":
				if goes_on and event["points"] <= 0: # points are heard with their "+N"
					_sounds.play("round", opening)


static func _draws(events: Array[Dictionary]) -> int:
	return mini(events.filter(func(event: Dictionary) -> bool: return event["type"] == "draw").size(), 4)


## The table as the hand ended: what was showing, plus the closing tile, with nothing left to do.
func _show_closing(closing: Dictionary) -> void:
	_closing = true
	_legal = []
	_pending = false
	_pending_key = -1
	_parked = null
	_selected = -1
	_press = {}
	var events: Array[Dictionary] = []
	if not closing.is_empty():
		var key := Model.key(closing["tile"])
		_view = _view.duplicate(true)
		_view["chain"] = Duplas.closed_chain(_view["chain"], closing["tile"], closing["end"])
		for player: Dictionary in _view["players"]:
			if player["seat"] == closing["seat"]:
				player["tiles"] -= 1
		_hand = _hand.filter(func(tile: Array) -> bool: return Model.key(tile) != key)
		_order.erase(key)
		_last_play = key
		events.append(closing)
	_refresh(not _reduced, events)


## Puts an update on the table. Skipped if a newer one arrived while the last hand was still showing.
func _deal(round_id: int, view: Dictionary, secret: Dictionary, events: Array[Dictionary], moving: bool,
		live: bool) -> void:
	if round_id != _settle_round:
		return
	_deal_move.stop()
	_dealing = false
	var new_hand: bool = not _view.is_empty() and _is_new_hand(view)
	var deals: bool = live and not _reduced and _is_new_hand(view)
	if live and _reduced and _is_new_hand(view):
		_sounds.play("shuffle")
		_sounds.play("deal", 0.0, 1.0, "domino")
	var from: Array = [] # where the tiles of the last hand lie, to be gathered
	if deals:
		for node: Node2D in _nodes.values():
			from.append({"position": node.position, "rotation": node.rotation})
		if not from.is_empty():
			var others: Array = _seating().slice(1)
			while from.size() < Deal.TILES and not others.is_empty():
				from.append({"position": _seat_spot(others[from.size() % others.size()]["seat"]), "rotation": 0.0})
		_close_reveal(_reveal_id)
	_closing = false
	_note = ""
	if new_hand:
		_clear_table() # nothing of the last hand carries over, and nothing flies from its plays
	_view = view
	_spectating = secret.is_empty()
	_hand = secret.get("hand", [])
	_legal = secret.get("legal", []) if _result.is_empty() else [] # a forfeit while the last hand showed
	_pending = false
	_pending_key = -1
	_parked = null
	_sent = ""
	_selected = -1
	_press = {}

	var chain_keys: Array = _view["chain"].map(Model.key)
	for event in events:
		if event["type"] == "play":
			_last_play = Model.key(event["tile"])
	if not chain_keys.has(_last_play):
		_last_play = -1
	if not chain_keys.has(_anchor):
		_anchor = chain_keys[chain_keys.size() / 2] if not chain_keys.is_empty() else -1
	var held: Array = _hand.map(Model.key)
	_order = _order.filter(func(key: int) -> bool: return held.has(key))
	for key: int in held:
		if not _order.has(key):
			_order.append(key)

	var none: Array[Dictionary] = []
	moving = moving and not _reduced # turned on while the last hand showed
	_dealing = deals
	_refresh(moving and not deals, events if moving and not new_hand else none)
	_drop_unused_art()
	if deals:
		_start_deal(from)


## Each seat still in play and how many tiles it holds, this person's first and then in turn order.
func _counts(players: Array) -> Array:
	return Seats.order(players, _match_seat).filter(func(player: Dictionary) -> bool: return not player["out"]) \
			.map(func(player: Dictionary) -> Array: return [player["seat"], player["tiles"]])


## The 28 tiles stirred in the middle and dealt: to your hand, off to the others' plates, and what is left to the pile.
func _start_deal(from: Array) -> void:
	var width := 26.0 if _wide else 22.0
	var mine: Array = _order.duplicate()
	var backs := 0
	var deals := []
	for seat: int in Deal.turns(_counts(_view["players"])):
		var id: int
		var own: bool = _match_seat != null and seat == _match_seat
		if own and not _spectating and not mine.is_empty():
			id = mine.pop_front()
		elif own and _spectating:
			id = -1 - backs
			backs += 1
		if own and _goals.has(id):
			deals.append(_goals[id].merged({"node": _nodes[id], "fade": false}))
		else:
			deals.append({"to": _seat_spot(seat), "rotation": 0.0, "width": width, "node": null, "fade": true})
	for entry: Dictionary in deals:
		if not entry.has("to"):
			entry["to"] = entry["position"]
	var rest := []
	for id: int in _goals:
		if id <= -100:
			rest.append(_goals[id].merged({"to": _goals[id]["position"], "node": _nodes[id], "fade": false}))
	while deals.size() + rest.size() < Deal.TILES: # with no boneyard the leftovers are set aside, out of the game
		rest.append({"to": _metrics["boneyard"].get_center(), "rotation": 0.0, "width": width, "node": null, "fade": true})
	var gathered := not from.is_empty()
	_deal_length = _deal_move.play(deals, rest, from, _metrics["chain"].get_center(), width)
	var shuffled := Deal.GATHER if gathered else 0.0
	_sounds.play("shuffle", shuffled)
	for i in range(0, deals.size(), 4):
		_sounds.play("deal", shuffled + Deal.SHUFFLE + Deal.gap(deals.size()) * i, 1.0, "domino")


## Without this a long evening keeps a texture for every face, turn and size ever shown. A tile that is about to
## change size keeps its old texture until it has drawn the new one, and loses it at the next update.
## The pieces this person chose; they change at once, in the middle of a match too.
func apply_settings(message: Dictionary) -> void:
	super(message)
	if _reduced and _deal_move.running(): # turned on in the middle: the hands are simply there
		_refresh(false)
	if _art.use(message.get("pieces", {}).get("domino", "")):
		propagate_call("queue_redraw") # each tile asks for its face again


func _drop_unused_art() -> void:
	var shown := {}
	for node: Node2D in _nodes.values() + _reveal_nodes:
		shown[node.art_key] = true
	_art.keep(shown)


func _clear_table() -> void:
	for id: int in _nodes:
		_nodes[id].queue_free()
	_nodes.clear()
	_order.clear()
	_anchor = -1
	_last_play = -1
	_keyboard.dismiss() # a tile of the next hand may have the key the mark was on


func _on_rejected() -> void:
	var key := _pending_key
	_sounds.play("refused")
	_pending_key = -1
	_parked = null
	_sent = ""
	_refresh(not _reduced)
	if not _reduced and _goals.has(key):
		_shake(_nodes[key], _goals[key]["position"], MOVE)


func _show_reveal(id: int, moving := false, live := false) -> void:
	if id != _reveal_id or _reveal.is_empty():
		return
	_reveal_shown = true
	if _ending._moment != "":
		# Lays the tiles where they rest before the paper takes them: a pose must never become the resting place.
		_refresh(false)
	else: # a hand the match goes past: the next one may be flying in, which laying the table would stop
		_clear_reveal()
		_build_reveal()
	_overlay.queue_redraw()
	if moving and _reveal_closes: # the last one stands whole at once, ahead of the hub's window
		_pop_reveal()
	if live and _reveal_closes:
		_score_points()
	if _reveal_closes:
		get_tree().create_timer(REVEAL_STAY).timeout.connect(_close_reveal.bind(id))


## The tiles left in each hand turn up one after the other.
func _pop_reveal() -> void:
	for i in _reveal_nodes.size():
		var node := _reveal_nodes[i]
		var rest: Vector2 = node.scale
		node.scale = Vector2.ZERO
		var tween := _feedback_tween(node)
		tween.tween_interval(minf(0.03 * i, 0.5))
		tween.tween_property(node, "scale", rest, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## What the hand gave is heard at the pair's score.
func _score_points() -> void:
	if _pairs() and int(_reveal["points"]) > 0:
		_sounds.play("points")


func _close_reveal(id: int) -> void:
	if id != _reveal_id:
		return
	_reveal = {}
	_clear_reveal()
	_overlay.queue_redraw()
	_key_follow()


# --- layout -----------------------------------------------------------------

func _can_act() -> bool:
	return super() and not _dealing


func _offers(type: String) -> bool:
	return _can_act() and _legal.any(func(entry: Dictionary) -> bool: return entry["type"] == type)


func _plays_of(key: int) -> Array:
	if not _can_act():
		return []
	return _legal.filter(func(entry: Dictionary) -> bool:
		return entry["type"] == "play" and Model.key(entry["tile"]) == key)


func _pairs() -> bool:
	return not _view.get("teams", []).is_empty()


func _seating() -> Array:
	return Seats.order(_view.get("players", []), _match_seat)


## Where a seat's tiles come from and go to: your hand, or off the canvas towards its plate, which the hub draws.
func _seat_spot(seat: int) -> Vector2:
	var order: Array = _seating().map(func(player: Dictionary) -> int: return player["seat"])
	var at := order.find(seat)
	if at == 0 and _match_seat != null:
		return Vector2(_metrics["hand_x"], _metrics["baseline"])
	var area: Rect2 = _board.visible_area if _board.visible_area.has_area() else Rect2(Vector2.ZERO, _metrics["size"])
	return Seats.spot(at - 1, order.size() - 1, area, not _wide)


func _refresh(animate: bool, events: Array[Dictionary] = []) -> void:
	if not is_node_ready():
		return
	_targets = {}
	_hits = {}
	_goals = {}
	_clear_reveal()
	if _deal_move.running(): # laying the table again cuts the deal: the hands are whole
		_deal_move.stop()
		_dealing = false
	if _view.is_empty():
		return
	_metrics = (wide(get_viewport_rect().size) if _wide else tall(get_viewport_rect().size)).duplicate()
	if _view["mode"] == "draw" and _view["boneyard"] > 0: # room for the boneyard, while there is one
		_metrics["chain"] = _metrics["chain"].grow_individual(-PILE_COLUMN, 0, -PILE_COLUMN, 0) if _wide \
				else _metrics["chain"].grow_side(SIDE_TOP, -PILE_ROW)
	var goals := {} # id -> {position, width, rotation, values, ring, dim}
	var seating := _seating()

	var hand_keys: Array = _order.duplicate()
	var backs := 0
	# Seated with the secret still on its way: the hand face down. Who only watches sees the counts on the plates.
	if _spectating and _match_seat != null and not seating.is_empty() and not seating[0]["out"]:
		backs = seating[0]["tiles"]
	var count := hand_keys.size() if not _spectating else backs
	var hand := HandLayout.layout(count, _wide, _metrics["hand_x"], _metrics["hand_width"], _metrics["baseline"])
	_hand_top = hand["top"]
	var faces := {}
	for tile: Array in _hand:
		faces[Model.key(tile)] = tile
	for i in count:
		var slot: Vector2 = hand["slots"][i]
		var width: float = hand["width"]
		if _spectating:
			goals[-1 - i] = _goal(slot, width, 0.0, [], Color.TRANSPARENT)
			continue
		var key: int = hand_keys[i]
		var lift := _lift_of(key)
		var waiting := key == _pending_key
		var playable := waiting or not _plays_of(key).is_empty()
		var goal := _goal(slot - Vector2(0, lift), width, 0.0, faces[key],
				Tiles.CHOICE if key == _selected else Color.TRANSPARENT)
		if playable:
			goal["raise"] = CHOSEN if key == _selected else RAISED
		if key == _pending_key and _parked != null:
			goal["position"] = _parked["position"]
			goal["rotation"] = _parked["rotation"]
			goal["width"] = _parked["width"]
		goal["shade"] = _shade_of(key)
		goals[key] = goal
		var reach := maxf(width, minf(_metrics["target"], width + 2.0))
		_hits[key] = Rect2(slot.x - reach / 2.0, slot.y - width - lift, reach, 2.0 * width + lift)

	var chain: Array = _view["chain"]
	var area: Rect2 = _metrics["chain"]
	area.size.y = minf(area.size.y, _hand_top - LIFT - 10.0 - area.position.y)
	var anchor := 0
	for i in chain.size():
		if Model.key(chain[i]) == _anchor:
			anchor = i
	var layout := ChainLayout.layout(chain, anchor, area, _metrics["tile"])
	_targets = {"left": layout["left"], "right": layout["right"]}
	for i in chain.size():
		var piece: Dictionary = layout["tiles"][i]
		var key := Model.key(chain[i])
		goals[key] = _goal(piece["center"], piece["width"], piece["axis"].angle() - PI / 2.0, chain[i],
				Tiles.LAST if key == _last_play else Color.TRANSPARENT)

	if _view["mode"] == "draw":
		var pile := HandLayout.pile(_view["boneyard"], _wide, _metrics["boneyard"])
		for i in pile.size():
			goals[-100 - i] = _goal(pile[i]["position"], pile[i]["width"], pile[i]["rotation"], [], Color.TRANSPARENT)

	_goals = goals
	_move_tiles(goals, events, animate)
	_build_reveal()
	_underlay.queue_redraw()
	_overlay.queue_redraw()
	_words.queue_redraw()
	_ending.place(_end_at())
	_key_follow()


func _lift_of(key: int) -> float:
	if key == _selected or key == _pending_key:
		return LIFT + 8.0
	return LIFT if not _plays_of(key).is_empty() else 0.0


static func _goal(at: Vector2, width: float, angle: float, values: Array, ring: Color) -> Dictionary:
	return {"position": at, "width": width, "rotation": angle, "values": values, "ring": ring,
			"shade": Color.WHITE, "raise": 0.0}


func _move_tiles(goals: Dictionary, events: Array[Dictionary], animate: bool) -> void:
	_stop_feedback()
	if _motion:
		_motion.kill()
		_motion = null
	for id: int in _nodes.keys():
		if not goals.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)

	var deck := Vector2.ZERO # where the tile drawn last lay
	if _view["mode"] == "draw":
		deck = HandLayout.pile(_view["boneyard"] + 1, _wide, _metrics["boneyard"])[-1]["position"]
	var sources := {} # tile key -> seat that played it
	var flown := 0
	for event in events:
		if event["type"] == "play":
			sources[Model.key(event["tile"])] = event["seat"]
		elif event["type"] == "draw" and not (_match_seat != null and event["seat"] == _match_seat):
			_fly_back(deck, _seat_spot(event["seat"]), MOVE * mini(flown, 3))
			flown += 1

	for id: int in goals:
		var goal: Dictionary = goals[id]
		var node: Node2D = _nodes.get(id)
		var fresh := node == null
		if fresh:
			node = TileView.new(_art)
			_tiles_root.add_child(node)
			_nodes[id] = node
		node.visible = true # a deal cut short leaves no tile hidden
		node.set_values(goal["values"])
		node.rest_width = goal["width"]
		node.ring = goal["ring"]
		_shade(node, goal["shade"])
		node.z_index = 0
		var size := TileView.scale_for(goal["width"])
		# The nearest equivalent angle, so that a tile never spins the long way round.
		var angle: float = node.rotation + angle_difference(node.rotation, goal["rotation"])
		var drawn := false
		if fresh and animate:
			var from: Variant = null
			if sources.has(id):
				from = _seat_spot(sources[id])
			elif _hits.has(id) and events.any(func(event: Dictionary) -> bool: return event["type"] == "draw"):
				from = deck
				drawn = true
			if from != null:
				node.position = from
				node.rotation = 0.0
				node.scale = size * 0.5
				fresh = false
				angle = goal["rotation"]
		var flies: bool = sources.has(id) or drawn
		if fresh or not animate:
			node.position = goal["position"]
			node.rotation = goal["rotation"]
			node.scale = size
			node.lift = goal["raise"]
		elif not (node.position.is_equal_approx(goal["position"]) and node.scale.is_equal_approx(size)
				and is_equal_approx(node.rotation, angle) and is_equal_approx(node.lift, goal["raise"])):
			if not _motion:
				_motion = create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_motion.tween_property(node, "position", goal["position"], MOVE)
			_motion.tween_property(node, "rotation", angle, MOVE)
			_motion.tween_property(node, "scale", size, MOVE)
			if flies:
				_motion.tween_method(node.hop.bind(node.lift, goal["raise"]), 0.0, 1.0, MOVE) \
						.set_trans(Tween.TRANS_LINEAR)
			else:
				_motion.tween_property(node, "lift", goal["raise"], MOVE)
	_stack(goals)


## Lower tiles are drawn over the side of the ones above them.
func _stack(goals: Dictionary) -> void:
	var order: Array = goals.keys()
	var place := func(id: int) -> Vector2:
		var at: Vector2 = goals[id]["position"]
		return Vector2(at.y, at.x).round()
	order.sort_custom(func(a: int, b: int) -> bool: return place.call(a) < place.call(b))
	for id: int in order:
		_tiles_root.move_child(_nodes[id], -1)


## A face-down tile going from the boneyard to another seat.
func _fly_back(from: Vector2, to: Vector2, wait: float) -> void:
	var node := TileView.new(_art)
	node.position = from
	node.rest_width = 24.0
	node.scale = TileView.scale_for(24.0)
	_overlay.add_child(node)
	var tween := node.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if wait > 0.0:
		node.hide()
		tween.tween_interval(wait)
		tween.tween_callback(node.show)
	tween.tween_property(node, "position", to, MOVE)
	tween.parallel().tween_method(node.hop.bind(0.0, 0.0), 0.0, 1.0, MOVE).set_trans(Tween.TRANS_LINEAR)
	tween.tween_callback(node.queue_free)


func _clear_reveal() -> void:
	for node in _reveal_nodes:
		node.queue_free()
	_reveal_nodes.clear()


## The hands in the order they are listed: by team in Duplas, this person's first.
func _reveal_hands() -> Array:
	var hands: Array = _reveal["hands"]
	if not _pairs():
		return hands
	var listed: Array = []
	for team: Dictionary in _ordered_teams():
		for seat: int in team["seats"]:
			listed.append_array(hands.filter(func(hand: Dictionary) -> bool: return hand["seat"] == seat))
	return listed


## The title, and in Duplas the points line under it and the hint to close below the hands.
func _reveal_head() -> float:
	return 8.0 if _over() else 66.0


## The match is over: the thrown paper says how, so the sheet of hands under it says only hands and points.
func _over() -> bool:
	return not _result.is_empty()


## Where the paper of the end lies: over the chain, and above the sheet of hands once it is there.
func _end_at() -> Vector2:
	if _reveal_shown and not _reveal.is_empty():
		var panel := _reveal_panel()
		return Vector2(panel.get_center().x - 20.0, maxf(panel.position.y - 46.0, 44.0)) # the winning tile stays in sight
	return _metrics["chain"].get_center()


func _row_step() -> float:
	return 36.0 if _pairs() else 52.0


func _reveal_panel() -> Rect2:
	var area: Rect2 = _metrics["chain"]
	var width := minf(560.0 if _wide else 364.0, area.size.x)
	var height: float = _reveal_head() + _row_step() * _reveal["hands"].size() + 24.0
	var at := area.get_center() - Vector2(width, height) / 2.0 + Vector2(0, 40.0 if _over() else 0.0)
	if _reveal_closes: # the sentence of the next hand stays clear under it
		at.y = minf(at.y, _hand_top - LIFT - 8.0 - height)
	return Rect2(at, Vector2(width, height))


func _reveal_row(panel: Rect2, index: int) -> Rect2:
	return Rect2(panel.position.x + 6, panel.position.y + _reveal_head() + _row_step() * index,
			panel.size.x - 12, _row_step() - 4.0)


## The names' column in the list of hands: what the longest hand leaves, so that no name is cut beside empty room.
func _name_column(panel: Rect2) -> float:
	var most := 1
	for hand: Dictionary in _reveal["hands"]:
		most = maxi(most, hand["tiles"].size())
	return clampf(_reveal_row(panel, 0).size.x - _pips_width() - most * 22.0 - 10.0, 124.0 if _wide else 84.0, 220.0)


## Width of the column with the pips left in a hand ("pts" would read as points won).
func _pips_width() -> float:
	return _text_width("88 na mão", 17.5) + 16.0


func _build_reveal() -> void:
	if _reveal.is_empty() or not _reveal_shown:
		return
	var panel := _reveal_panel()
	var names := _name_column(panel)
	var hands := _reveal_hands()
	for i in hands.size():
		var row := _reveal_row(panel, i)
		var held: Array = hands[i]["tiles"]
		var room := row.size.x - names - _pips_width()
		var step := minf(24.0, room / maxi(held.size(), 1))
		for j in held.size():
			var node := TileView.new(_art)
			node.set_values(held[j])
			node.position = Vector2(row.position.x + names + step * (j + 0.5), row.get_center().y)
			node.rest_width = minf(step - 2.0, 20.0 if not _pairs() else 15.0)
			node.scale = TileView.scale_for(node.rest_width)
			_overlay.add_child(node)
			_reveal_nodes.append(node)


# --- what the table says ----------------------------------------------------

func _winners() -> Array:
	return _result.get("seats", []).filter(func(entry: Dictionary) -> bool: return entry["outcome"] == "win") \
			.map(func(entry: Dictionary) -> int: return int(entry["seat"]))


## How the match ended, from the hub's result; "" while it goes.
func _end_line(size: float, width: float) -> String:
	if _result.is_empty():
		return ""
	var seats := _winners()
	if not _pairs():
		var outcome := ""
		for entry: Dictionary in _result.get("seats", []):
			if _match_seat != null and int(entry["seat"]) == _match_seat:
				outcome = entry["outcome"]
		return super._end_words(outcome)
	if seats.is_empty():
		return "Empate"
	if _match_seat != null:
		return "Sua dupla venceu!" if seats.has(int(_match_seat)) else "A outra dupla venceu"
	var each := (width - _text_width(" e  venceram", size)) / seats.size()
	return "%s venceram" % " e ".join(seats.map(func(seat: int) -> String: return _name_fit(seat, size, each)))


## The end is heard and seen on the wood (shared/wood/ending.gd), once the last tile rests; no shared light.
func _play_end() -> void:
	var delay := 0.0 if _replayed else maxf(0.0, (_rest_at - Time.get_ticks_msec()) / 1000.0)
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(_throw_end.bind(_settle_round))
	else:
		_throw_end(_settle_round)


## A new shape: the end is laid again for it, at rest and silent, so that the paper is never wider than the table.
func _resize() -> void:
	var ended: bool = _ending._moment != ""
	_ending.stop()
	super()
	if ended:
		_throw_end(_settle_round, true)


## again: the end was already seen and heard; show only how it lies.
func _throw_end(round_id: int, again := false) -> void:
	if round_id != _settle_round or _result.is_empty():
		return
	var outcome := ""
	for entry: Dictionary in _result.get("seats", []):
		if _match_seat != null and int(entry["seat"]) == _match_seat:
			outcome = entry["outcome"]
	var moment := "win" if _winner_seat() >= 0 else "tie"
	if outcome != "":
		moment = {"win": "win", "loss": "loss"}.get(outcome, "tie")
	var piece: Node2D = _nodes.get(_last_play)
	var options := {"small": ENDED.get(_result.get("reason", ""), ""), "room": _metrics["size"].x - 40.0,
			"motion": not _reduced and not _replayed and not again}
	if piece:
		options["piece"] = piece
		options["others"] = _beside(piece)
		options["reach"] = Vector2.ONE * piece.rest_width
	if not _replayed and not again:
		options["sound"] = _sounds.play
	_ending.play(moment, _end_words(outcome), _end_at(), options)
	_overlay.queue_redraw()


## The tiles of the chain nearest the deciding one: they give way to its blow.
func _beside(piece: Node2D) -> Array:
	var chain: Array = _view["chain"].map(func(tile: Array) -> Node2D: return _nodes.get(Model.key(tile))) \
			.filter(func(node: Node2D) -> bool: return node != null and node != piece)
	chain.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.position.distance_squared_to(piece.position) < b.position.distance_squared_to(piece.position))
	return chain.slice(0, 4)


func _end_pause() -> float:
	return Ending.LIFE["win"] - 1.1 # the paper rests a little after the shared effect's length


## For the end effect of game_table.gd: pairs have their own words.
func _end_words(outcome: String) -> String:
	if not _pairs():
		return super(outcome)
	return _end_line(END_SIZE, get_viewport_rect().size.x / scale.x - 60.0)


## The tile that closed the match hops with the win.
func _end_piece() -> Node2D:
	return _nodes.get(_last_play)


## [sentence, whether it is this person's turn].
func _status() -> Array:
	if _view.is_empty() or _closing or _ending._moment != "": # the paper of the end says it
		return ["", false]
	if _reveal_shown and not _reveal.is_empty() and not _reveal_closes:
		return ["", false] # the panel stands there
	if not _result.is_empty():
		if not _reveal.is_empty(): # the effect says it now, the panel's title next
			return ["", false]
		var why: String = ENDED.get(_result.get("reason", ""), "")
		var line := _end_line(19.0, _metrics["size"].x - (180.0 if why != "" else 20.0))
		return ["%s: %s" % [why, line] if why != "" else line, false]
	# Whose turn it is stands on the hub's plates: the table speaks only when it asks something of this person.
	if _your_seat == null or not _turn_seats.has(int(_your_seat)):
		return ["", false]
	if _note != "":
		return [_note, true]
	if _offers("draw") or _sent == "draw":
		return ["Compre do monte", true]
	if _offers("pass") or _sent == "pass":
		return ["Sem jogada: passe", true]
	return ["", false]


## Redraws the sentence on its paper.
func _say() -> void:
	_said = _status()
	_pill.position = _sheet_rect().get_center()
	_pill.queue_redraw()


## The paper at your side (as truco's): what is asked of you, and the block to pass with.
func _draw_pill() -> void:
	var text: String = _said[0]
	var passing: bool = _offers("pass") or _sent == "pass"
	if text.is_empty() and not passing:
		return
	var box := Rect2(-_sheet_rect().size / 2.0, _sheet_rect().size)
	var won := not _result.is_empty() and _winners().has(int(_match_seat) if _match_seat != null else -1)
	Wood.slip(_pill, box)
	var room := box.size.x - 24.0 - (116.0 if passing else 0.0)
	var size := 22.0
	while size > 15.0 and _text_width(text, size) > room:
		size -= 1.0
	_text(_pill, Vector2(box.position.x + 14.0, 0), text, size, Tiles.CHOICE if _said[1] or won else Tiles.INK, -1)
	if passing:
		var pass_at := _pass_rect()
		var face := Wood.block(_pill, Rect2(pass_at.position - _pill.position, pass_at.size), "violet", _sent == "pass")
		_text(_pill, face.get_center(), "Passar", 18.0, Wood.ON_BLOCK)


func _sheet_rect() -> Rect2:
	var design: Vector2 = _metrics["size"]
	var width := 440.0 if _wide else design.x - 12.0
	return Rect2((design.x - width) / 2.0, design.y - SHEET - 6.0, width, SHEET)


# --- drawing ----------------------------------------------------------------

## A slip of paper on the wood; what is chosen, whose turn it is or who won has a violet edge too.
func _slip(canvas: CanvasItem, rect: Rect2, marked := false) -> void:
	Wood.slip(canvas, rect)
	if marked:
		canvas.draw_rect(rect.grow(1.0), Tiles.CHOICE, false, 3.0)


func _dashed(canvas: CanvasItem, rect: Rect2, fill_alpha := 0.18) -> void:
	canvas.draw_rect(rect, Color(Tiles.TILE_FACE, fill_alpha))
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		canvas.draw_dashed_line(corners[i], corners[(i + 1) % 4], Tiles.CHOICE, 3.0, 9.0, true, true)


func _draw_underlay() -> void:
	if _view.is_empty():
		return
	# Not counted before it is dealt.
	if _view["mode"] == "draw" and _view["boneyard"] > 0 and not _dealing:
		var spot: Rect2 = _metrics["boneyard"]
		var words := "Monte: %d" % _view["boneyard"]
		var size := 17.0 if _wide else 15.0
		var half := Vector2(_text_width(words, size) / 2.0 + 7.0, size * 0.8)
		var label := Vector2(spot.get_center().x, spot.end.y - 16.0) if _wide \
				else Vector2(spot.position.x + 50.0, spot.get_center().y)
		_slip(_underlay, Rect2(label - half, half * 2.0))
		_text(_underlay, label, words, size, Tiles.INK)
		if _offers("draw") or _sent == "draw":
			_underlay.draw_rect(spot.grow(-1), Tiles.CHOICE, false, 4.0)
	if _offers("play"):
		var dragged: int = _press["key"] if _press.get("dragging", false) else _selected
		for end: String in _targets:
			var usable := _legal.any(func(entry: Dictionary) -> bool:
				return entry["type"] == "play" and entry["end"] == end \
						and (dragged < 0 or Model.key(entry["tile"]) == dragged))
			if usable:
				_dashed(_underlay, _targets[end])


func _pass_rect() -> Rect2:
	var sheet := _sheet_rect()
	return Rect2(sheet.end.x - 112.0, sheet.position.y + 3.0, 106.0, sheet.size.y - 2.0)


func _draw_overlay() -> void:
	if _view.is_empty():
		return
	_say.call_deferred() # every change of the table redraws this layer
	if not _reveal.is_empty() and _reveal_shown:
		_draw_reveal()


func _ordered_teams() -> Array:
	var seating := _seating()
	return Duplas.teams_in_order(_view["teams"], -1 if seating.is_empty() else seating[0]["seat"])


## "Você + Bia", each name shortened to fit half of the width.
func _team_name(seats: Array, size: float, width: float) -> String:
	var each := (width - _text_width(" + ", size)) / maxi(seats.size(), 1)
	return " + ".join(seats.map(func(seat: int) -> String: return _name_fit(seat, size, each)))


func _draw_reveal() -> void:
	var panel := _reveal_panel()
	var middle := panel.get_center().x
	Wood.slip(_overlay, panel)
	var winners: Array = _reveal["winners"]
	var who := "" if winners.is_empty() else _name_fit(winners[0], 18.0, 180.0)
	var title: String = Duplas.headline(_reveal["reason"], _reveal["knock"], who)
	var under := ""
	if _pairs():
		var team := ""
		for entry: Dictionary in _ordered_teams():
			if not winners.is_empty() and entry["seats"].has(winners[0]):
				team = _team_name(entry["seats"], 17.0, 270.0)
		under = Duplas.award(_reveal["points"], team)
	elif _reveal["reason"] == "blocked":
		under = "Empate" if winners.size() != 1 else ("Você venceu" if who == "Você" else "%s venceu" % who)
	if not _over():
		_text(_overlay, Vector2(middle, panel.position.y + 21), title, 19.0, Tiles.INK)
		_text(_overlay, Vector2(middle, panel.position.y + 46), under, 17.0, Tiles.SOFT)
	_text(_overlay, Vector2(middle, panel.end.y - 12), "Toque para fechar", 13.0, Tiles.SOFT)
	var hands := _reveal_hands()
	for i in hands.size():
		var hand: Dictionary = hands[i]
		var row := _reveal_row(panel, i)
		if _reveal["winners"].has(hand["seat"]):
			_overlay.draw_rect(row, Color(Tiles.CHOICE, 0.1))
			_overlay.draw_rect(row, Tiles.CHOICE, false, 2.0)
		var size := 16.0 if _pairs() else 17.5
		var shown := _name_fit(hand["seat"], size, _name_column(panel) - 12.0)
		_text(_overlay, Vector2(row.position.x + 8, row.get_center().y), shown, size, Tiles.INK, -1)
		var pips: String = "%d na mão" % hand["pips"]
		_text(_overlay, Vector2(row.end.x - 8, row.get_center().y), pips, size, Tiles.INK, 1)


## Names are user input: drawn as plain text, on one line, shortened to the width.
func _name_fit(seat: int, size: float, width: float) -> String:
	if _is_you(seat):
		return "Você"
	var shown: String = _names.get(seat, "Cadeira %d" % (seat + 1))
	shown = shown.replace("\n", " ")
	var whole := shown.length() <= 32
	shown = shown.left(32)
	if whole and _text_width(shown, size) <= width:
		return shown
	while shown.length() > 1 and _text_width(shown + "…", size) > width:
		shown = shown.left(shown.length() - 1)
	return shown + "…"


# --- input ------------------------------------------------------------------

func _press_at(at: Vector2) -> void:
	if _note != "":
		_note = ""
		_overlay.queue_redraw()
	if not _press.is_empty():
		_press = {}
		_refresh(false)
	# The result covers the chain: a tap puts it away, in every mode.
	if _reveal_shown and not _reveal.is_empty() and _reveal_panel().has_point(at):
		_close_reveal(_reveal_id)
		return
	if _holding():
		_too_early(at)
		return
	if _dealing:
		return
	for key: int in _hits:
		if _hits[key].has_point(at):
			if key != _pending_key:
				_press = {"key": key, "start": at, "dragging": false}
			return
	if _offers("draw") and _metrics["boneyard"].has_point(at):
		_send({"type": "draw"}, -1)
	elif _offers("pass") and _pass_rect().has_point(at):
		_send({"type": "pass"}, -1)
	elif _selected >= 0:
		var play := _play_at(_selected, at)
		if not play.is_empty():
			_send(play, _selected)


## A tap while a step waits behind the move on screen: heard, and the tile under it shakes, never silence.
func _too_early(at: Vector2) -> void:
	if _match_seat == null: # who only watches taps at nothing
		return
	_sounds.play("refused")
	if _reduced or (_motion and _motion.is_running()):
		return
	for key: int in _hits:
		if _hits[key].has_point(at) and _nodes.has(key):
			_shake(_nodes[key], _nodes[key].position, 0.0)


func _drag_to(at: Vector2) -> void:
	if _press.is_empty():
		return
	var key: int = _press["key"]
	if not _press["dragging"]:
		if at.distance_to(_press["start"]) < DRAG_START:
			return
		_press["dragging"] = true
		if _motion:
			_motion.kill()
			_motion = null
		_underlay.queue_redraw()
	if _nodes.has(key):
		_nodes[key].position = at
		_nodes[key].z_index = 5
		_nodes[key].lift = 1.0


func _release_at(at: Vector2, canceled: bool) -> void:
	if _press.is_empty():
		return
	var key: int = _press["key"]
	var dragged: bool = _press["dragging"]
	_press = {}
	if canceled:
		_refresh(not _reduced)
	elif dragged:
		var play := _play_at(key, at)
		if not play.is_empty():
			var target: Rect2 = _targets[play["end"]]
			var across := target.size.x > target.size.y
			_parked = {"position": target.get_center(), "rotation": PI / 2.0 if across else 0.0,
					"width": minf(target.size.x, target.size.y)}
			_send(play, key)
			return
		var back := at.y >= _hand_top - LIFT
		if back:
			_reorder(key, at)
		_refresh(not _reduced)
		if not back and _offers("play"):
			_refuse(key, MOVE)
	else:
		var plays := _plays_of(key)
		if plays.size() == 1:
			_send(plays[0], key)
		elif plays.size() > 1:
			_selected = -1 if _selected == key else key
			_refresh(not _reduced)
		elif _offers("play"):
			_refuse(key)


## A tile that fits neither end shakes, and the table says why.
func _refuse(key: int, wait := 0.0) -> void:
	_note = REFUSAL
	_sounds.play("refused")
	_overlay.queue_redraw()
	if not _reduced and _goals.has(key):
		_shake(_nodes[key], _goals[key]["position"], wait)


## The legal play of this tile whose end target is under the point, or {}.
func _play_at(key: int, at: Vector2) -> Dictionary:
	var best := {}
	var distance := INF
	var minimum: float = _metrics["target"]
	for play: Dictionary in _plays_of(key):
		var rect: Rect2 = _targets[play["end"]]
		rect = rect.grow_individual(
				maxf(0.0, minimum - rect.size.x) / 2.0 + 8.0, maxf(0.0, minimum - rect.size.y) / 2.0 + 8.0,
				maxf(0.0, minimum - rect.size.x) / 2.0 + 8.0, maxf(0.0, minimum - rect.size.y) / 2.0 + 8.0)
		var gap: float = at.distance_to(_targets[play["end"]].get_center())
		if rect.has_point(at) and gap < distance:
			best = play
			distance = gap
	return best


func _reorder(key: int, at: Vector2) -> void:
	var nearest := key
	var distance := INF
	for other: int in _hits:
		var gap := at.distance_to(_hits[other].get_center())
		if gap < distance:
			nearest = other
			distance = gap
	var to := _order.find(nearest)
	_order.erase(key)
	_order.insert(to, key)


func _send(play: Dictionary, key: int) -> void:
	_sent = play["type"]
	_pending_key = key
	_selected = -1
	_emit_intent(play)
	_refresh(not _reduced)


# --- keyboard -----------------------------------------------------------------

## The tiles that have a play, the two ends once a tile that fits both is chosen, the pile, pass and the result's sheet.
func _key_targets() -> Array:
	var targets: Array = []
	for key: int in _hits:
		if not _plays_of(key).is_empty():
			var half := Vector2(_goals[key]["width"] / 2.0, _goals[key]["width"])
			targets.append({"id": key, "rect": Rect2(_goals[key]["position"] - half, half * 2.0)})
	if _selected >= 0:
		for play: Dictionary in _plays_of(_selected):
			var id := KEY_LEFT_END if play["end"] == "left" else KEY_RIGHT_END
			targets.append({"id": id, "rect": _targets[play["end"]]})
	if _offers("draw"):
		targets.append({"id": KEY_PILE, "rect": _metrics["boneyard"]})
	if _offers("pass"):
		targets.append({"id": KEY_PASS, "rect": _pass_rect()})
	if _reveal_shown and not _reveal.is_empty():
		targets.append({"id": KEY_REVEAL, "rect": _reveal_panel()})
	return targets


## Enter is a finger's tap on the target, so it goes through the very same guards.
func _key_choose(id: Variant) -> void:
	for target: Dictionary in _key_targets():
		if target["id"] == id:
			var at: Vector2 = target["rect"].get_center()
			_press_at(at)
			_release_at(at, false)
			return


func _key_give_up() -> void:
	if _selected < 0 and _press.is_empty():
		return # laying the table again would cut a deal or a flight
	if _selected >= 0:
		_keyboard._focus = _selected # the ends go; the mark stays with the tile
		_keyboard._from = _selected # Esc restores this tile after the refresh
	_press = {} # a finger's press does not outlive the choice it was made on
	_selected = -1
	_refresh(not _reduced)


## The mark never goes by itself onto another thing that Enter would play: when what it was on is no longer offered, it
## is put away, and the next key only shows where it is now.
func _key_follow() -> void:
	var offered := _key_targets().map(func(target: Dictionary) -> int: return target["id"])
	if not offered.has(_keyboard._focus):
		_keyboard.dismiss()
	_keyboard.sync()


func _key_words() -> String:
	return "" if _selected < 0 else "Enter confirma, Esc desiste"


func _notice_canvas() -> CanvasItem:
	return _words


## On the wood's paper, as every sentence of this table.
func _draw_notice(canvas: CanvasItem, at: Vector2) -> void:
	if _notice.is_empty():
		return
	var size := 19.0
	while size > 13.0 and _text_width(_notice, size) > _metrics["size"].x - 48.0:
		size -= 1.0
	var half := Vector2(_text_width(_notice, size) / 2.0 + 16.0, 20.0)
	_slip(canvas, Rect2(at - half, half * 2.0))
	_text(canvas, at, _notice, size, Tiles.INK)
