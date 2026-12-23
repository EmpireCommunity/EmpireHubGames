extends Node
## Client of window.EmpireBridge (contracts.md section 8). The only way in and out of the game.

signal received(message: Dictionary)

const Messages := preload("res://bridge/messages.gd")

var _bridge: JavaScriptObject
var _receive: JavaScriptObject # keep the reference, or the callback is freed


func start() -> void:
	if not OS.has_feature("web"):
		return
	_bridge = JavaScriptBridge.get_interface("EmpireBridge")
	if _bridge == null:
		push_warning("window.EmpireBridge is missing: the game is driven by the hub only")
		return
	_receive = JavaScriptBridge.create_callback(_on_message)
	_bridge.subscribe(_receive)
	_send("ready")


func send_intent(seq: int, intent: Dictionary) -> void:
	_send("intent", {"seq": seq, "intent": intent})


## A move being prepared, for the others to see; the caller keeps it under 5 a second.
func send_preview(seq: int, preview: Dictionary) -> void:
	_send("preview", {"seq": seq, "preview": preview})


func send_animated(seq: int) -> void:
	_send("animated", {"seq": seq})


func send_error(message: String) -> void:
	_send("error", {"message": message.left(200)})


func _send(type: String, fields: Dictionary = {}) -> void:
	if _bridge != null:
		_bridge.send(Messages.envelope(type, fields))


func _on_message(arguments: Array) -> void:
	if arguments.is_empty():
		return
	var message := Messages.parse(arguments[0])
	if not message.is_empty():
		received.emit(message)
