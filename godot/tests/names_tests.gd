extends RefCounted
## Names typed by people, as a table gets them (shared/names.gd): the regression of the boxes on the plates (HUB-84).

const Names := preload("res://shared/names.gd")
const Wood := preload("res://shared/wood/wood.gd")


static func run(root: Node, check: Callable) -> void:
	# The plates' faces are Latin only: without their chain, Greek and Cyrillic are boxes in the web export.
	for face: Font in [Wood.FACE, Wood.HEAVY]:
		check.call(face.has_char("Ω".unicode_at(0)) and face.has_char("Ж".unicode_at(0)), "a plate face draws Greek and Cyrillic")

	var said := {
		"𝓜𝓪𝓻𝓲𝓪 𝟕": "Maria 7",
		"✨ Ωmega 🔥": "Ωmega",
		"꧁☬ Жанна ☬꧂": "Жанна",
		"Ｊｏａ\u0303ｏ\u200d": "Joa\u0303o", # fullwidth, the accent kept, a joiner gone
		"ᴸᵉᵒ Ⓝⓤⓝⓔⓢ": "Leo Nunes",
		"ℬia\u3000 ᴅᴀs 🇧🇷": "Bia das",
		"Z\u0301\u0302\u0303é": "Zé", # a pile of marks goes whole
		"\u202eרות\u2069": "\u200eרות\u200e", # right to left, held apart from the sentence around it
		"★彡 🎲 :)": "",
		"李明": "",
	}
	for raw: String in said:
		check.call(Names.plain(raw) == said[raw], "the name %s reads %s, not %s" % [raw, said[raw], Names.plain(raw)])

	var table: Node2D = load("res://truco/truco.tscn").instantiate()
	root.add_child(table)
	var seats := [{"seat": 0, "name": "🎲🎲", "connected": true}, {"seat": 1, "name": "𝐀𝐧𝐚", "connected": true},
			{"seat": 2, "name": "ana", "connected": true}, {"seat": 3, "name": "Ωmar", "connected": true}]
	table.apply_table({"yourSeat": 3, "turnSeats": [0], "seats": seats})
	check.call(table._names == {0: "Jogador 1", 1: "Ana 2", 2: "ana 3", 3: "Ωmar"},
			"every chair reads its own words: %s" % table._names)
	table.free()
