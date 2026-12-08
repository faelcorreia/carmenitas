extends RefCounted

## Minimal 5x7 bitmap font drawn by code for the DOS-style boot menu.
##
## The glyphs are original pixel patterns, stored as seven rows of five bits
## (bit 4 is the leftmost column). Keeping the font in code means the menu has
## no font asset and no dependency on the game's extracted fonts.

const WIDTH: int = 5
const HEIGHT: int = 7
const SPACING: int = 1

static var _glyphs: Dictionary = {}


## Rows for one character. Unknown characters and empty input fall back to a
## blank glyph so drawing never reads out of range.
static func cells_for(character: String) -> PackedByteArray:
	var table: Dictionary = _glyph_table()
	var key: String = character.substr(0, 1).to_upper()
	var rows: Variant = table.get(key, null)
	if typeof(rows) == TYPE_PACKED_BYTE_ARRAY:
		return rows as PackedByteArray
	return _blank_rows()


## Pixel width of a single line, including the one-pixel gap between glyphs.
static func measure_text(text: String) -> int:
	if text.is_empty():
		return 0
	return text.length() * (WIDTH + SPACING) - SPACING


static func _glyph_table() -> Dictionary:
	if _glyphs.is_empty():
		_glyphs = _build_glyphs()
	return _glyphs


static func _blank_rows() -> PackedByteArray:
	return PackedByteArray([0, 0, 0, 0, 0, 0, 0])


static func _p(rows: Array) -> PackedByteArray:
	var packed: PackedByteArray = PackedByteArray()
	for value: Variant in rows:
		packed.append(int(value))
	return packed


static func _build_glyphs() -> Dictionary:
	return {
		" ": _blank_rows(),
		"A": _p([0b01110, 0b10001, 0b10001, 0b11111, 0b10001, 0b10001, 0b10001]),
		"B": _p([0b11110, 0b10001, 0b10001, 0b11110, 0b10001, 0b10001, 0b11110]),
		"C": _p([0b01110, 0b10001, 0b10000, 0b10000, 0b10000, 0b10001, 0b01110]),
		"D": _p([0b11110, 0b10001, 0b10001, 0b10001, 0b10001, 0b10001, 0b11110]),
		"E": _p([0b11111, 0b10000, 0b10000, 0b11110, 0b10000, 0b10000, 0b11111]),
		"F": _p([0b11111, 0b10000, 0b10000, 0b11110, 0b10000, 0b10000, 0b10000]),
		"G": _p([0b01110, 0b10001, 0b10000, 0b10111, 0b10001, 0b10001, 0b01111]),
		"H": _p([0b10001, 0b10001, 0b10001, 0b11111, 0b10001, 0b10001, 0b10001]),
		"I": _p([0b01110, 0b00100, 0b00100, 0b00100, 0b00100, 0b00100, 0b01110]),
		"J": _p([0b00111, 0b00010, 0b00010, 0b00010, 0b00010, 0b10010, 0b01100]),
		"K": _p([0b10001, 0b10010, 0b10100, 0b11000, 0b10100, 0b10010, 0b10001]),
		"L": _p([0b10000, 0b10000, 0b10000, 0b10000, 0b10000, 0b10000, 0b11111]),
		"M": _p([0b10001, 0b11011, 0b10101, 0b10101, 0b10001, 0b10001, 0b10001]),
		"N": _p([0b10001, 0b11001, 0b10101, 0b10011, 0b10001, 0b10001, 0b10001]),
		"O": _p([0b01110, 0b10001, 0b10001, 0b10001, 0b10001, 0b10001, 0b01110]),
		"P": _p([0b11110, 0b10001, 0b10001, 0b11110, 0b10000, 0b10000, 0b10000]),
		"Q": _p([0b01110, 0b10001, 0b10001, 0b10001, 0b10101, 0b10010, 0b01101]),
		"R": _p([0b11110, 0b10001, 0b10001, 0b11110, 0b10100, 0b10010, 0b10001]),
		"S": _p([0b01111, 0b10000, 0b10000, 0b01110, 0b00001, 0b00001, 0b11110]),
		"T": _p([0b11111, 0b00100, 0b00100, 0b00100, 0b00100, 0b00100, 0b00100]),
		"U": _p([0b10001, 0b10001, 0b10001, 0b10001, 0b10001, 0b10001, 0b01110]),
		"V": _p([0b10001, 0b10001, 0b10001, 0b10001, 0b10001, 0b01010, 0b00100]),
		"W": _p([0b10001, 0b10001, 0b10001, 0b10101, 0b10101, 0b11011, 0b10001]),
		"X": _p([0b10001, 0b10001, 0b01010, 0b00100, 0b01010, 0b10001, 0b10001]),
		"Y": _p([0b10001, 0b10001, 0b01010, 0b00100, 0b00100, 0b00100, 0b00100]),
		"Z": _p([0b11111, 0b00001, 0b00010, 0b00100, 0b01000, 0b10000, 0b11111]),
		"0": _p([0b01110, 0b10001, 0b10011, 0b10101, 0b11001, 0b10001, 0b01110]),
		"1": _p([0b00100, 0b01100, 0b00100, 0b00100, 0b00100, 0b00100, 0b01110]),
		"2": _p([0b01110, 0b10001, 0b00001, 0b00010, 0b00100, 0b01000, 0b11111]),
		"3": _p([0b11110, 0b00001, 0b00001, 0b01110, 0b00001, 0b00001, 0b11110]),
		"4": _p([0b00010, 0b00110, 0b01010, 0b10010, 0b11111, 0b00010, 0b00010]),
		"5": _p([0b11111, 0b10000, 0b11110, 0b00001, 0b00001, 0b10001, 0b01110]),
		"6": _p([0b00110, 0b01000, 0b10000, 0b11110, 0b10001, 0b10001, 0b01110]),
		"7": _p([0b11111, 0b00001, 0b00010, 0b00100, 0b01000, 0b01000, 0b01000]),
		"8": _p([0b01110, 0b10001, 0b10001, 0b01110, 0b10001, 0b10001, 0b01110]),
		"9": _p([0b01110, 0b10001, 0b10001, 0b01111, 0b00001, 0b00010, 0b01100]),
		".": _p([0b00000, 0b00000, 0b00000, 0b00000, 0b00000, 0b00110, 0b00110]),
		",": _p([0b00000, 0b00000, 0b00000, 0b00000, 0b00110, 0b00110, 0b00100]),
		":": _p([0b00000, 0b00110, 0b00110, 0b00000, 0b00110, 0b00110, 0b00000]),
		";": _p([0b00000, 0b00110, 0b00110, 0b00000, 0b00110, 0b00110, 0b00100]),
		"!": _p([0b00100, 0b00100, 0b00100, 0b00100, 0b00100, 0b00000, 0b00100]),
		"?": _p([0b01110, 0b10001, 0b00001, 0b00010, 0b00100, 0b00000, 0b00100]),
		"-": _p([0b00000, 0b00000, 0b00000, 0b11111, 0b00000, 0b00000, 0b00000]),
		"/": _p([0b00001, 0b00010, 0b00010, 0b00100, 0b01000, 0b01000, 0b10000]),
		"(": _p([0b00010, 0b00100, 0b01000, 0b01000, 0b01000, 0b00100, 0b00010]),
		")": _p([0b01000, 0b00100, 0b00010, 0b00010, 0b00010, 0b00100, 0b01000]),
		"'": _p([0b00100, 0b00100, 0b01000, 0b00000, 0b00000, 0b00000, 0b00000]),
		">": _p([0b01000, 0b00100, 0b00010, 0b00001, 0b00010, 0b00100, 0b01000]),
		"<": _p([0b00010, 0b00100, 0b01000, 0b10000, 0b01000, 0b00100, 0b00010]),
		"+": _p([0b00000, 0b00100, 0b00100, 0b11111, 0b00100, 0b00100, 0b00000]),
	}
