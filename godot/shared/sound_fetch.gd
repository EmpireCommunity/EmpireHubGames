extends Node
## Brings the takes left out of the pack (Sounds.EXTRA), one at a time and each only once, from the page's own
## origin. A file is decoded only when it is exactly the one the table names; anything else leaves the takes there
## were. Outside the web there is no origin, and nothing is asked for.

const Sounds := preload("res://shared/sounds.gd")

const PATH := "/godot/"
const NAME := "^[a-z0-9_]+-[0-9a-f]{16,64}\\.ogg$"
const TIMEOUT := 15.0
const GIVE_UP_AFTER := 3 # failures in a row
const MOST_SECONDS := 10.0 # the CI's cap, in tools/godot/sounds-extra.ts

var origin := ""
var volume := 0.0: # the hub's sfxVolume: nothing is asked for at zero
	set(value):
		volume = value
		_next()
var _queue: Array = [] # [key, entry of EXTRA]
var _http: HTTPRequest
var _drawn := false
var _busy := false
var _failed := 0
var _removed := 0 # tables taken off the screen


func _init(extra: Dictionary = Sounds.EXTRA) -> void:
	var allowed := RegEx.create_from_string(NAME)
	for key: String in extra:
		for entry: Array in extra[key]:
			if allowed.search(entry[0]):
				_queue.append([key, entry])


func _ready() -> void:
	if OS.has_feature("web"):
		origin = str(JavaScriptBridge.get_interface("window").location.origin)
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT
	_http.accept_gzip = false # the browser has already unpacked what it received
	add_child(_http)
	_http.request_completed.connect(
			func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
				done(result, code, body),
			CONNECT_DEFERRED)


## A table has had its message: once it is on screen, the files may be asked for.
func table_drawn() -> void:
	if _drawn:
		return
	var removed := _removed
	# Two frames, as main.gd does for its sign: drawn in the first, shown by the second.
	await get_tree().process_frame
	await get_tree().process_frame
	if removed != _removed:
		return
	_drawn = true
	_next()


## The table left before it was on screen: the next one starts the wait again.
func table_removed() -> void:
	_removed += 1


func _next() -> void:
	if _busy or not _drawn or volume <= 0.0 or origin == "" or _queue.is_empty() or _failed >= GIVE_UP_AFTER:
		return
	_busy = true
	var entry: Array = _queue[0][1]
	if _send(origin + PATH + entry[0], entry[2]) != OK:
		done(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedByteArray())


func _send(url: String, size: int) -> Error:
	_http.body_size_limit = size
	return _http.request(url)


## The answer for the file at the head of the queue.
func done(result: int, code: int, body: PackedByteArray) -> void:
	var asked: Array = _queue.pop_front()
	_busy = false
	var stream := _decoded(asked[1], result, code, body)
	if stream:
		_failed = 0
		Sounds.add_take(asked[0], asked[1], stream)
	else:
		_failed += 1
	# After a timeout the browser may still be receiving that file: nothing more is asked for.
	if result == HTTPRequest.RESULT_TIMEOUT:
		_failed = GIVE_UP_AFTER
	_next()


## null unless these are the very bytes of the entry and they give some sound, no longer than the cap (Godot measures
## the length too). The hash comes first: the decoder
## takes a cut or damaged file without complaint and plays silence.
static func _decoded(entry: Array, result: int, code: int, body: PackedByteArray) -> AudioStream:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.size() != entry[2]:
		return null
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(body)
	if hashing.finish().hex_encode() != entry[1]:
		return null
	var stream := AudioStreamOggVorbis.load_from_buffer(body)
	if stream == null or stream.get_length() <= 0.0 or stream.get_length() > MOST_SECONDS:
		return null
	return stream
