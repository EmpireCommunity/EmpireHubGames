extends RefCounted
## The names as every table can draw them. A name is typed by a person: styled letters and digits become the plain
## ones, what no font of ours draws goes, and two chairs never read the same words.

# Styled characters that stand alone, each under its plain one: the mathematical letters that live elsewhere, small
# capitals, superscripts and subscripts.
const STYLED := "ℂℊℋℌℍℎℐℑℒℓℕℙℚℛℜℝℤℨℬℭℯℰℱℳℴ𝚤𝚥⓪" \
		+ "ᴀʙᴄᴅᴇꜰɢʜɪᴊᴋʟᴍɴᴏᴘꞯʀꜱᴛᴜᴠᴡʏᴢ" \
		+ "ᵃᵇᶜᵈᵉᶠᵍʰⁱʲᵏˡᵐⁿᵒᵖʳˢᵗᵘᵛʷˣʸᶻ" + "ᴬᴮᴰᴱᴳᴴᴵᴶᴷᴸᴹᴺᴼᴾᴿᵀᵁⱽᵂ" \
		+ "⁰¹²³⁴⁵⁶⁷⁸⁹₀₁₂₃₄₅₆₇₈₉"
const PLAIN := "CgHHHhIILlNPQRRRZZBCeEFMoij0" \
		+ "abcdefghijklmnopqrstuvwyz" \
		+ "abcdefghijklmnoprstuvwxyz" + "ABDEGHIJKLMNOPRTUVW" \
		+ "01234567890123456789"
# Runs in ASCII's order: [first, last, what the first stands for]. Fullwidth, circled, parenthesised, squared.
const RUNS := [[0xFF01, 0xFF5E, 0x21], [0x2460, 0x2468, 0x31], [0x2474, 0x247C, 0x31], [0x2776, 0x277E, 0x31],
		[0x2780, 0x2788, 0x31], [0x278A, 0x2792, 0x31], [0x249C, 0x24B5, 0x61], [0x24B6, 0x24CF, 0x41],
		[0x24D0, 0x24E9, 0x61], [0x1F110, 0x1F129, 0x41], [0x1F130, 0x1F149, 0x41], [0x1F150, 0x1F169, 0x41],
		[0x1F170, 0x1F189, 0x41]]
# One style of the mathematical Greek, in its order.
const GREEK := "ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΘΣΤΥΦΧΨΩ∇αβγδεζηθικλμνξοπρςστυφχψω∂εθκφρπ"
const MARKS := [[0x0300, 0x036F], [0x0483, 0x0489], [0x0591, 0x05BD], [0x05BF, 0x05BF], [0x05C1, 0x05C2],
		[0x05C4, 0x05C5], [0x05C7, 0x05C7], [0x1AB0, 0x1AFF], [0x1DC0, 0x1DFF], [0x20D0, 0x20FF], [0xFE20, 0xFE2F]]
# What shows nothing, whether or not a font claims it: controls, joiners and direction marks.
const HIDDEN := [[0x00, 0x1F], [0x7F, 0x9F], [0xAD, 0xAD], [0x034F, 0x034F], [0x200B, 0x200F], [0x202A, 0x202E],
		[0x2060, 0x206F], [0xFEFF, 0xFEFF]]
const SPACES := [[0x09, 0x0D], [0x20, 0x20], [0x85, 0x85], [0xA0, 0xA0], [0x1680, 0x1680], [0x2000, 0x200A],
		[0x2028, 0x2029], [0x202F, 0x202F], [0x205F, 0x205F], [0x3000, 0x3000]]
const LRM := "\u200e"


## seat -> the words for it, for the seats of one `table` message. A name with nothing to read is "Jogador N", N from
## the chair; names that come out alike get their chair's number.
static func of_seats(seats: Array) -> Dictionary:
	var shown := {}
	var alike := {}
	for entry: Dictionary in seats:
		var seat: int = entry["seat"]
		var words := plain(entry["name"])
		if words.is_empty():
			words = "Jogador %d" % (seat + 1)
		shown[seat] = words
		alike[words.to_lower()] = alike.get(words.to_lower(), 0) + 1
	# shortcut: a plate that cuts a long name cuts its number too; keep it when two long names alike are seen.
	var taken := {}
	for seat: int in shown:
		var words: String = shown[seat]
		if alike[words.to_lower()] > 1:
			words += " %d" % (seat + 1)
		while taken.has(words.to_lower()):
			words += " %d" % (seat + 1)
		taken[words.to_lower()] = true
		shown[seat] = words
	return shown


## A name in plain, drawable characters; "" when no letter or digit of it can be drawn. Accents stay.
static func plain(raw: String) -> String:
	var font := ThemeDB.fallback_font # Inter, then Godot's own: the end of the chain of every font a name meets
	var out := ""
	var marks := "" # those waiting on the last letter
	var lettered := false # whether the last character stayed, so that a mark has where to sit
	for i in raw.length():
		var code := _unstyled(raw.unicode_at(i))
		if _within(code, MARKS):
			marks += char(code)
			continue
		var space := _within(code, SPACES)
		if not space and _within(code, HIDDEN):
			continue
		out += _sitting(marks, font) if lettered else ""
		marks = ""
		lettered = not space and font.has_char(code)
		if space:
			out += " "
		elif lettered:
			out += char(code)
	out += _sitting(marks, font) if lettered else ""
	out = " ".join(out.split(" ", false))
	if RegEx.create_from_string("[\\p{L}\\p{N}]").search(out) == null:
		return ""
	# A right-to-left name keeps to itself: the sentence around it still reads left to right.
	if RegEx.create_from_string("[\\x{0590}-\\x{08FF}\\x{FB1D}-\\x{FDFF}\\x{FE70}-\\x{FEFC}]").search(out):
		out = LRM + out + LRM
	return out


## One or two marks are accents; a pile of them is decoration, and goes whole.
static func _sitting(marks: String, font: Font) -> String:
	var kept := ""
	if marks.length() <= 2:
		for i in marks.length():
			if font.has_char(marks.unicode_at(i)):
				kept += marks[i]
	return kept


static func _unstyled(code: int) -> int:
	if code >= 0x1D400 and code < 0x1D6A4:
		var at := (code - 0x1D400) % 52
		return 0x41 + at if at < 26 else 0x61 + at - 26
	if code >= 0x1D6A8 and code < 0x1D7CA:
		return GREEK.unicode_at((code - 0x1D6A8) % 58)
	if code >= 0x1D7CE and code <= 0x1D7FF:
		return 0x30 + (code - 0x1D7CE) % 10
	for run: Array in RUNS:
		if code >= run[0] and code <= run[1]:
			return run[2] + code - run[0]
	var found := STYLED.find(char(code)) if code > 0x7F else -1
	return PLAIN.unicode_at(found) if found >= 0 else code


static func _within(code: int, ranges: Array) -> bool:
	for pair: Array in ranges:
		if code >= pair[0] and code <= pair[1]:
			return true
	return false
