extends RefCounted

## Fonte bitmap 2bpp do Carmen Sandiego 1986, carregada de `data/program.json`.
##
## O núcleo é puro: não desenha nada, só mede e quebra texto. O layout segue o
## que o binário original usa: avanço por glifo, altura de linha de 10 px e
## quebra por largura em pixels. Bytes de controle >= 0x80 (pausas do original)
## são descartados; `\r` marca fim de linha.

const LINE_HEIGHT: int = 10

var first_code: int = 0x20
var last_code: int = 0x7E
var line_height: int = LINE_HEIGHT

var _glyphs: Dictionary = {}


func load_program_font(font_data: Dictionary) -> void:
	first_code = int(font_data.get("first", 0x20))
	last_code = int(font_data.get("last", 0x7E))
	line_height = int(font_data.get("line_height", LINE_HEIGHT))
	_glyphs.clear()
	var glyphs_value: Variant = font_data.get("glyphs", [])
	if typeof(glyphs_value) != TYPE_ARRAY:
		return
	for glyph_value: Variant in glyphs_value as Array:
		if typeof(glyph_value) != TYPE_DICTIONARY:
			continue
		var glyph: Dictionary = glyph_value as Dictionary
		var code: int = int(glyph.get("code", -1))
		if code < 0:
			continue
		_glyphs[code] = glyph


func has_glyph(code: int) -> bool:
	return _glyphs.has(code)


func get_glyph(code: int) -> Dictionary:
	if not _glyphs.has(code):
		return {}
	return _glyphs[code] as Dictionary


func advance_for(code: int) -> int:
	var glyph: Dictionary = get_glyph(code)
	if glyph.is_empty():
		return 0
	return int(glyph.get("advance", 0))


func advance_of_char(character: String) -> int:
	if character.is_empty():
		return 0
	return advance_for(character.unicode_at(0))


## Remove os bytes de pausa do original (>= 0x80) e controles não imprimíveis,
## preservando `\r` como separador de linha.
static func clean_text(text: String) -> String:
	var result: String = ""
	for index: int in range(text.length()):
		var code: int = text.unicode_at(index)
		if code == 13:
			result += "\r"
		elif code >= 0x20 and code <= 0x7E:
			result += String.chr(code)
	return result


func measure_line(line: String) -> int:
	var width: int = 0
	var clean: String = clean_text(line)
	for index: int in range(clean.length()):
		width += advance_for(clean.unicode_at(index))
	return width


## Quebra em linhas de no máximo `max_width` px. Linhas vazias são preservadas.
func wrap_text(text: String, max_width: int) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	var clean: String = clean_text(text)
	if clean.is_empty():
		lines.append("")
		return lines
	for raw: String in clean.split("\r", true):
		_wrap_single_line(raw, max_width, lines)
	if lines.is_empty():
		lines.append("")
	return lines


## Quebra gulosa por palavra, como a evidencia do F10a §7 reproduz para as
## capturas: a linha quebra quando o candidato (linha atual + separador + a
## proxima palavra) atinge `max_width` (`wrap_line`, 0x12e1a: `cmp; jae`).
## Os separadores vencidos pela quebra ficam no fim da linha anterior, como no
## original quando `draw_wrapped_text` (0x13133) avanca o ponteiro.
func _wrap_single_line(line: String, max_width: int, lines: PackedStringArray) -> void:
	if line.is_empty():
		lines.append("")
		return
	var current: String = ""
	var index: int = 0
	var length: int = line.length()
	while index < length:
		var separator_start: int = index
		while index < length and line.unicode_at(index) == 32:
			index += 1
		var word_start: int = index
		while index < length and line.unicode_at(index) != 32:
			index += 1
		var chunk: String = line.substr(separator_start, index - separator_start)
		var word: String = line.substr(word_start, index - word_start)
		if word.is_empty():
			current += chunk
			break
		if current.is_empty():
			current = chunk
		elif measure_line(current + chunk) >= max_width:
			lines.append(current)
			current = word
		else:
			current += chunk
	lines.append(current)
