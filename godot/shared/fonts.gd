extends Node
## The chain of every font a name may be drawn with, set once before any table is built: what one lacks falls to
## Inter, then to Godot's own font, which also has Greek, Cyrillic and Hebrew. The web export reaches no font of the
## system, so names.gd takes out what the chain does not have.

const INTER := preload("res://fonts/inter-700-latin.woff2")
const PLATES: Array[FontFile] = [preload("res://fonts/alegreya-sans-800-latin.woff2"),
		preload("res://fonts/alegreya-sans-900-latin.woff2")] # wood.gd's FACE and HEAVY, Latin only


func _init() -> void:
	var inter: Font = INTER
	inter.fallbacks = [ThemeDB.fallback_font]
	ThemeDB.fallback_font = inter
	for face in PLATES:
		face.fallbacks = [inter]
