extends RefCounted

## Fonte bitmap proporcional do Carmen Sandiego Enhanced 1990, carregada de
## `fonts.json` do pack (`resource_pack_1990.gd`).
##
## O núcleo é puro: não desenha nada, só mede e quebra texto. O binário guarda
## três fontes no segmento `0x1815` (ver `reference/1990/fonts.md`):
##
## * `small` — 5 px de tinta, só maiúsculas/pontuação, legendas pequenas;
## * `body` — 7 px + 2 de descida, larga: barra de menu, cabeçalho e corpo;
## * `narrow` — 7 px + 2 de descida, estreita: listas e texto compacto.
##
## Cada glifo traz `height`, `advance`, `step` e `rows` (uma string hex por
## linha, 1 bpp, MSB primeiro). O avanço real é `step` (= `advance + 1`), que
## já inclui o espaço de 1 px entre glifos usado pelo original. O topo do
## glifo é a linha 0 da caixa; glifos com descida (`g`, `p`, `q`, `y`) têm
## duas linhas em branco no topo e alinham pela mesma linha de base.

var name: String = ""
var first_code: int = 0x20
var last_code: int = 0x7E
var baseline: int = 7
var descender: int = 2
var line_height: int = 10
var spacing: int = 1

var _glyphs: Dictionary = {}
var _atlas: ImageTexture = null
var _atlas_x: Dictionary = {}


func load_font(font_data: Dictionary) -> void:
	name = str(font_data.get("name", ""))
	first_code = int(font_data.get("first", 0x20))
	last_code = int(font_data.get("last", 0x7E))
	baseline = int(font_data.get("baseline", 7))
	descender = int(font_data.get("descender", 2))
	line_height = int(font_data.get("line_height", baseline + descender + 1))
	spacing = int(font_data.get("spacing", 1))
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
	return int(glyph.get("step", int(glyph.get("advance", 0)) + spacing))


func advance_of_char(character: String) -> int:
	if character.is_empty():
		return 0
	return advance_for(character.unicode_at(0))


## Remove bytes de controle do original, preservando `\r` e os glifos
## especiais 0x7F..0x85 que existem nas fontes (`body`/`narrow`).
static func clean_text(text: String) -> String:
	var result: String = ""
	for index: int in range(text.length()):
		var code: int = text.unicode_at(index)
		if code == 13:
			result += "\r"
		elif (code >= 0x20 and code <= 0x7E) or (code >= 0x7F and code <= 0x85):
			result += String.chr(code)
	return result


## Monta um atlas RGBA com os glifos brancos; o chamador modula a cor.
func build_atlas() -> void:
	_atlas = null
	_atlas_x.clear()
	var codes: Array = _glyphs.keys()
	codes.sort()
	var total_width: int = 1
	var max_height: int = 1
	for code_value: Variant in codes:
		var glyph: Dictionary = _glyphs[code_value] as Dictionary
		total_width += maxi(int(glyph.get("advance", 0)), 1)
		max_height = maxi(max_height, int(glyph.get("height", 0)))
	var image: Image = Image.create(total_width, max_height, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.0))
	var x: int = 0
	for code_value: Variant in codes:
		var code: int = int(code_value)
		var glyph: Dictionary = _glyphs[code] as Dictionary
		var width: int = int(glyph.get("advance", 0))
		var height: int = int(glyph.get("height", 0))
		_atlas_x[code] = x
		var rows_value: Variant = glyph.get("rows", [])
		if typeof(rows_value) == TYPE_ARRAY and width > 0 and height > 0:
			var rows: Array = rows_value as Array
			for row_index: int in range(mini(height, rows.size())):
				var hex: String = str(rows[row_index])
				var byte_count: int = int(hex.length() / 2)
				for byte_index: int in range(byte_count):
					var value: int = hex.substr(byte_index * 2, 2).hex_to_int()
					for bit: int in range(8):
						if (value & (0x80 >> bit)) != 0:
							var pixel: int = byte_index * 8 + bit
							if pixel < width:
								image.set_pixel(x + pixel, row_index, Color(1.0, 1.0, 1.0, 1.0))
		x += maxi(width, 1)
	_atlas = ImageTexture.create_from_image(image)


func has_atlas() -> bool:
	return _atlas != null


## Desenha o texto com `position` no topo da caixa do glifo. A cor é aplicada
## como modulação do atlas, então cada chamada pode usar uma cor diferente.
func draw_text(canvas: CanvasItem, position: Vector2, text: String, color: Color) -> void:
	if _atlas == null:
		return
	var x: float = position.x
	var clean: String = clean_text(text)
	for index: int in range(clean.length()):
		var code: int = clean.unicode_at(index)
		var glyph: Dictionary = get_glyph(code)
		if not glyph.is_empty():
			var width: int = int(glyph.get("advance", 0))
			var height: int = int(glyph.get("height", 0))
			if width > 0 and height > 0 and _atlas_x.has(code):
				var atlas_x: int = int(_atlas_x[code])
				canvas.draw_texture_rect_region(
					_atlas,
					Rect2(x, position.y, width, height),
					Rect2(atlas_x, 0, width, height),
					color
				)
		x += float(advance_for(code))


func measure_line(line: String) -> int:
	var width: int = 0
	var clean: String = clean_text(line)
	for index: int in range(clean.length()):
		width += advance_for(clean.unicode_at(index))
	return width


## Altura de uma linha, do topo da caixa do glifo até a próxima linha.
func get_line_height() -> int:
	return line_height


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


## Quebra gulosa por palavra, como no 1986: a linha quebra quando o candidato
## (linha atual + separador + a próxima palavra) atinge `max_width`.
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
