extends Node
## Inter is the font of every table (DESIGN.md, "A Regra do Nome"), set once before any of them is built. What it
## lacks falls to Godot's own font, which also has Greek and Cyrillic; the web export reaches no font of the system.

const INTER := preload("res://fonts/inter-700-latin.woff2")


func _init() -> void:
	var inter: Font = INTER
	inter.fallbacks = [ThemeDB.fallback_font]
	ThemeDB.fallback_font = inter
