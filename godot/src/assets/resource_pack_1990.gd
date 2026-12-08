extends RefCounted

## Loader do pacote 1990 gerado por `tools/build_resource_pack_1990.py`.
##
## O pacote é opcional e fica separado do 1986. Quando presente em
## `res://assets/generated-1990/`, este loader valida o `manifest.json`
## (formato, tamanhos e SHA-256 de cada arquivo), carrega `cities.json`,
## `palettes.json`, `screens.json`, `resources.json` e `fonts.json` e expõe as
## imagens como `Texture2D`. `resources.json` traz os grupos de UI do
## `CARMEN.DAT` (1000, 1100, 1200, 1300, 1400, 1500, 1600, 2000, 2100,
## 2200-2500 e 3000); `fonts.json` traz as três fontes bitmap proporcionais do
## EXE (`small`, `body` e `narrow`, ver `reference/1990/fonts.md`);
## `strings.json` traz os textos ASCII do sign-on/atribuição lidos do EXE;
## `computer_strings.json` traz os rótulos e as mensagens do CRIME; e
## `clue_strings.json` as tabelas da testemunha. `dossier_strings.json` traz os
## dez registros de vilão e os rótulos do card (G4); `about_strings.json` traz
## os créditos do About Carmen e o prompt do Game > New (G5);
## `outcome_strings.json` os textos do epílogo/desfecho 1990 (G3);
## `resume_strings.json` a pergunta de retomada de save (item 20);
## `rank_thresholds.json` a progressão de rank 1990; e
## `attribute_thresholds.json` a tabela 12x5 de atributos do caso 1990
## (provada igual à de 1986 transposta; ver `reference/1990/README.md` §5.10).
##
## Os PNGs são lidos como bytes e decodificados com `Image`, sem depender do
## pipeline de importação do editor.

const FORMAT_ID: String = "carmen-sandiego-1990-resource-pack"
const FORMAT_VERSION: int = 1
const DEFAULT_PACK_PATH: String = "res://assets/generated-1990"
const CITIES_PATH: String = "cities.json"
const PALETTES_PATH: String = "palettes.json"
const SCREENS_PATH: String = "screens.json"
const RESOURCES_PATH: String = "resources.json"
const LOCATIONS_PATH: String = "locations.json"
const FONTS_PATH: String = "fonts.json"
const STRINGS_PATH: String = "strings.json"
const ABOUT_STRINGS_PATH: String = "about_strings.json"
const CLUE_STRINGS_PATH: String = "clue_strings.json"
const COMPUTER_STRINGS_PATH: String = "computer_strings.json"
const DOSSIER_STRINGS_PATH: String = "dossier_strings.json"
const OPTIONS_STRINGS_PATH: String = "options_strings.json"
const OUTCOME_STRINGS_PATH: String = "outcome_strings.json"
const RESUME_STRINGS_PATH: String = "resume_strings.json"
const RANK_THRESHOLDS_PATH: String = "rank_thresholds.json"
const ATTRIBUTE_THRESHOLDS_PATH: String = "attribute_thresholds.json"

var pack_path: String = ""
var manifest: Dictionary = {}
var errors: PackedStringArray = PackedStringArray()
var warnings: PackedStringArray = PackedStringArray()

var _files: Dictionary = {}
var _cities: Array = []
var _palettes: Dictionary = {}
var _screens: Array = []
var _resources: Array = []
var _locations: Array = []
var _fonts: Array = []
var _strings: Dictionary = {}
var _about_strings: Dictionary = {}
var _clue_strings: Dictionary = {}
var _computer_strings: Dictionary = {}
var _dossier_strings: Dictionary = {}
var _options_strings: Dictionary = {}
var _outcome_strings: Dictionary = {}
var _resume_strings: Dictionary = {}
var _rank_thresholds: Array = []
var _attribute_thresholds: Array = []
var _texture_cache: Dictionary = {}


static func pack_exists(path: String = DEFAULT_PACK_PATH) -> bool:
	return FileAccess.file_exists(path.path_join("manifest.json"))


func load_pack(path: String = DEFAULT_PACK_PATH) -> bool:
	_reset_state()
	pack_path = path.trim_suffix("/")
	if pack_path.is_empty():
		_error("caminho do pacote vazio")
		return false

	var manifest_path: String = pack_path.path_join("manifest.json")
	if not FileAccess.file_exists(manifest_path):
		_error(
			"manifest.json não encontrado em %s; gere o pacote com "
			% pack_path
			+ "tools/build_resource_pack_1990.py --source <diretório 1990> "
			+ "--image <imagem descompactada>"
		)
		return false
	var text: String = FileAccess.get_file_as_string(manifest_path)
	if text.is_empty():
		_error("manifest.json vazio ou ilegível: %s" % manifest_path)
		return false
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_error("manifest.json inválido: esperado um objeto JSON")
		return false
	manifest = parsed as Dictionary

	if str(manifest.get("format", "")) != FORMAT_ID:
		_error("manifest.json não é um pacote Carmen Sandiego 1990")
		return false
	if int(manifest.get("version", -1)) != FORMAT_VERSION:
		_error(
			"versão de formato não suportada: %s (esperado %d)"
			% [str(manifest.get("version", "?")), FORMAT_VERSION]
		)
		return false
	if not _validate_files():
		return false

	var cities_value: Variant = _read_json(CITIES_PATH)
	if typeof(cities_value) != TYPE_ARRAY:
		_error("cities.json inválido")
		return false
	_cities = cities_value as Array

	var palettes_value: Variant = _read_json(PALETTES_PATH)
	if typeof(palettes_value) != TYPE_DICTIONARY:
		_error("palettes.json inválido")
		return false
	_palettes = palettes_value as Dictionary

	var screens_value: Variant = _read_json(SCREENS_PATH)
	if typeof(screens_value) != TYPE_ARRAY:
		_error("screens.json inválido")
		return false
	_screens = screens_value as Array

	var resources_value: Variant = _read_json(RESOURCES_PATH)
	if typeof(resources_value) != TYPE_ARRAY:
		_error("resources.json inválido")
		return false
	_resources = resources_value as Array

	var locations_value: Variant = _read_json(LOCATIONS_PATH)
	if typeof(locations_value) != TYPE_ARRAY:
		_error("locations.json inválido")
		return false
	_locations = locations_value as Array

	# fonts.json is optional so packs generated before the fonts existed keep
	# loading; new packs always include it.
	if _files.has(FONTS_PATH):
		var fonts_value: Variant = _read_json(FONTS_PATH)
		if typeof(fonts_value) != TYPE_ARRAY:
			_error("fonts.json inválido")
			return false
		_fonts = fonts_value as Array

	# strings.json follows the same rule: optional for older packs, required by
	# the current builder.
	if _files.has(STRINGS_PATH):
		var strings_value: Variant = _read_json(STRINGS_PATH)
		if typeof(strings_value) != TYPE_DICTIONARY:
			_error("strings.json inválido")
			return false
		_strings = strings_value as Dictionary

	# about_strings.json carries the About Carmen credits and the Game > New
	# prompt (G5). Optional for older packs.
	if _files.has(ABOUT_STRINGS_PATH):
		var about_value: Variant = _read_json(ABOUT_STRINGS_PATH)
		if typeof(about_value) != TYPE_DICTIONARY:
			_error("about_strings.json inválido")
			return false
		_about_strings = about_value as Dictionary

	# clue_strings.json carries the 1990 witness tables (prefixes, generic
	# answers, suspect-city lines, roles and attribute phrases). Optional for
	# packs generated before the extraction existed.
	if _files.has(CLUE_STRINGS_PATH):
		var clue_value: Variant = _read_json(CLUE_STRINGS_PATH)
		if typeof(clue_value) != TYPE_DICTIONARY:
			_error("clue_strings.json inválido")
			return false
		_clue_strings = clue_value as Dictionary

	# computer_strings.json carries the CRIME screen labels (SEX..COMPUTE),
	# READY. and the warrant result messages. Optional for older packs.
	if _files.has(COMPUTER_STRINGS_PATH):
		var computer_value: Variant = _read_json(COMPUTER_STRINGS_PATH)
		if typeof(computer_value) != TYPE_DICTIONARY:
			_error("computer_strings.json inválido")
			return false
		_computer_strings = computer_value as Dictionary

	# dossier_strings.json carries the ten villain records and the eight field
	# labels read from the EXE (G4). Optional for older packs; the card falls
	# back to the short menu name when it is missing.
	if _files.has(DOSSIER_STRINGS_PATH):
		var dossier_value: Variant = _read_json(DOSSIER_STRINGS_PATH)
		if typeof(dossier_value) != TYPE_DICTIONARY:
			_error("dossier_strings.json inválido")
			return false
		_dossier_strings = dossier_value as Dictionary

	# options_strings.json carries the Options dropdown labels and the joystick
	# message box read from the EXE (G6). Optional for older packs; the shell
	# keeps the same English fallbacks when the file is absent.
	if _files.has(OPTIONS_STRINGS_PATH):
		var options_value: Variant = _read_json(OPTIONS_STRINGS_PATH)
		if typeof(options_value) != TYPE_DICTIONARY:
			_error("options_strings.json inválido")
			return false
		_options_strings = options_value as Dictionary

	# outcome_strings.json carries the 1990 epilogue texts and the One..Ten
	# countdown words (G3). Optional for older packs; without it the 1990 path
	# keeps the conservative 1986 transcript.
	if _files.has(OUTCOME_STRINGS_PATH):
		var outcome_value: Variant = _read_json(OUTCOME_STRINGS_PATH)
		if typeof(outcome_value) != TYPE_DICTIONARY:
			_error("outcome_strings.json inválido")
			return false
		_outcome_strings = outcome_value as Dictionary

	# resume_strings.json carries the save-resume question and notices read
	# from the EXE (item 20). Optional for older packs; without it the shell
	# keeps the question hidden and never asks to resume.
	if _files.has(RESUME_STRINGS_PATH):
		var resume_value: Variant = _read_json(RESUME_STRINGS_PATH)
		if typeof(resume_value) != TYPE_DICTIONARY:
			_error("resume_strings.json inválido")
			return false
		_resume_strings = resume_value as Dictionary

	# rank_thresholds.json carries the 1990 rank progression (solved counts
	# 0/1/5/12/20/30) used by the promotion countdown. Optional for older packs.
	if _files.has(RANK_THRESHOLDS_PATH):
		var ranks_value: Variant = _read_json(RANK_THRESHOLDS_PATH)
		if typeof(ranks_value) != TYPE_DICTIONARY:
			_error("rank_thresholds.json inválido")
			return false
		var thresholds_value: Variant = (ranks_value as Dictionary).get("thresholds", [])
		if typeof(thresholds_value) != TYPE_ARRAY:
			_error("rank_thresholds.json sem a lista thresholds")
			return false
		_rank_thresholds = thresholds_value as Array

	# attribute_thresholds.json carries the 12 category rows of 5 attribute
	# probabilities read from the 1990 image (reference/1990/README.md §5.10).
	# Optional for older packs; without it the bridge keeps the 1986 table,
	# which is numerically identical (proven in the same section).
	if _files.has(ATTRIBUTE_THRESHOLDS_PATH):
		var attr_value: Variant = _read_json(ATTRIBUTE_THRESHOLDS_PATH)
		if typeof(attr_value) != TYPE_DICTIONARY:
			_error("attribute_thresholds.json inválido")
			return false
		var rows_value: Variant = (attr_value as Dictionary).get("thresholds", [])
		if typeof(rows_value) != TYPE_ARRAY:
			_error("attribute_thresholds.json sem a lista thresholds")
			return false
		_attribute_thresholds = rows_value as Array

	var counts_value: Variant = manifest.get("counts", null)
	if typeof(counts_value) != TYPE_DICTIONARY:
		_error("manifest.counts inválido")
		return false
	var counts: Dictionary = counts_value as Dictionary
	if _cities.size() != int(counts.get("cities", -1)):
		_error("contagem de cidades não confere com o manifest")
	if _screens.size() != int(counts.get("screens", -1)):
		_error("contagem de telas não confere com o manifest")
	if _resources.size() != int(counts.get("resources", -1)):
		_error("contagem de recursos não confere com o manifest")
	if _locations.size() != int(counts.get("locations", -1)):
		_error("contagem de locais não confere com o manifest")
	if counts.has("fonts") and _fonts.size() != int(counts.get("fonts", -1)):
		_error("contagem de fontes não confere com o manifest")
	if counts.has("strings") and _strings.size() != int(counts.get("strings", -1)):
		_error("contagem de strings não confere com o manifest")
	if counts.has("about_strings"):
		if _about_strings.size() != int(counts.get("about_strings", -1)):
			_error("contagem de about strings não confere com o manifest")
	if counts.has("clue_strings"):
		if _clue_string_total() != int(counts.get("clue_strings", -1)):
			_error("contagem de clue strings não confere com o manifest")
	if counts.has("computer_strings"):
		if _computer_strings.size() != int(counts.get("computer_strings", -1)):
			_error("contagem de computer strings não confere com o manifest")
	if counts.has("dossiers"):
		if _dossier_records().size() != int(counts.get("dossiers", -1)):
			_error("contagem de dossiês não confere com o manifest")
	if counts.has("dossier_strings"):
		if _dossier_string_total() != int(counts.get("dossier_strings", -1)):
			_error("contagem de dossier strings não confere com o manifest")
	if counts.has("options_strings"):
		if _options_strings.size() != int(counts.get("options_strings", -1)):
			_error("contagem de options strings não confere com o manifest")
	if counts.has("outcome_strings"):
		if _outcome_strings.size() != int(counts.get("outcome_strings", -1)):
			_error("contagem de outcome strings não confere com o manifest")
	if counts.has("resume_strings"):
		if _resume_strings.size() != int(counts.get("resume_strings", -1)):
			_error("contagem de resume strings não confere com o manifest")
	if counts.has("rank_thresholds"):
		if _rank_thresholds.size() != int(counts.get("rank_thresholds", -1)):
			_error("contagem de rank thresholds não confere com o manifest")
	if counts.has("attribute_thresholds"):
		if _attribute_thresholds.size() != int(counts.get("attribute_thresholds", -1)):
			_error("contagem de attribute thresholds não confere com o manifest")
	if _palettes.size() != _cities.size():
		_error("contagem de paletas não confere com as cidades")

	return errors.is_empty()


func get_counts() -> Dictionary:
	return {
		"cities": _cities.size(),
		"screens": _screens.size(),
		"palettes": _palettes.size(),
		"resources": _resources.size(),
		"locations": _locations.size(),
		"fonts": _fonts.size(),
		"strings": _strings.size(),
		"about_strings": _about_strings.size(),
		"clue_strings": _clue_string_total(),
		"computer_strings": _computer_strings.size(),
		"dossiers": _dossier_records().size(),
		"dossier_strings": _dossier_string_total(),
		"options_strings": _options_strings.size(),
		"outcome_strings": _outcome_strings.size(),
		"resume_strings": _resume_strings.size(),
		"rank_thresholds": _rank_thresholds.size(),
		"attribute_thresholds": _attribute_thresholds.size(),
	}


func get_cities() -> Array:
	return _cities


func get_screens() -> Array:
	return _screens


func get_resources() -> Array:
	return _resources


func get_locations() -> Array:
	return _locations


func get_fonts() -> Array:
	return _fonts


func get_strings() -> Dictionary:
	return _strings


func has_strings() -> bool:
	return not _strings.is_empty()


func find_string(key: String) -> String:
	return str(_strings.get(key, ""))


## Textos do diálogo About e do prompt Game > New (G5), lidos do EXE 1990.
## O caminho 1986 não lê este arquivo.
func has_about_strings() -> bool:
	return not _about_strings.is_empty()


func get_about_strings() -> Dictionary:
	return _about_strings


func find_about_string(key: String) -> String:
	return str(_about_strings.get(key, ""))


## Strings do computador de mandados (CRIME): rótulos, READY. e mensagens do
## resultado. O caminho 1986 não lê este arquivo.
func has_computer_strings() -> bool:
	return not _computer_strings.is_empty()


func get_computer_strings() -> Dictionary:
	return _computer_strings


func find_computer_string(key: String) -> String:
	return str(_computer_strings.get(key, ""))


## Rótulos do menu Options e o diálogo do Joystick (G6), lidos do EXE 1990. O
## caminho 1986 não lê este arquivo.
func has_options_strings() -> bool:
	return not _options_strings.is_empty()


func get_options_strings() -> Dictionary:
	return _options_strings


func find_options_string(key: String) -> String:
	return str(_options_strings.get(key, ""))


## Textos do epílogo/desfecho 1990 e as palavras One..Ten do contador de
## promoções (G3), lidos do bloco ASCII do EXE. O caminho 1986 não lê este
## arquivo; sem ele o fluxo 1990 mantém o transcript conservador.
func has_outcome_strings() -> bool:
	return not _outcome_strings.is_empty()


func get_outcome_strings() -> Dictionary:
	return _outcome_strings


func find_outcome_string(key: String) -> String:
	return str(_outcome_strings.get(key, ""))


## Pergunta e avisos da retomada de save 1990 (item 20), lidos do EXE. O
## caminho 1986 não lê este arquivo.
func has_resume_strings() -> bool:
	return not _resume_strings.is_empty()


func get_resume_strings() -> Dictionary:
	return _resume_strings


func find_resume_string(key: String) -> String:
	return str(_resume_strings.get(key, ""))


## Progressão de rank 1990 (contagens de casos resolvidos): 0/1/5/12/20/30.
## O caminho 1986 continua com a tabela `rank_levels` do programa.
func has_rank_thresholds() -> bool:
	return not _rank_thresholds.is_empty()


func get_rank_thresholds() -> Array:
	return _rank_thresholds.duplicate()


## Tabela 1990 de atributos do caso: 12 linhas (categoria/local 1..12) por
## 5 colunas (hobby, hair, feature, vehicle, food), na ordem do EXE. O
## `GameScreen1990` transpõe para o formato do motor; o caminho 1986 não lê
## este arquivo e continua com a tabela do `program.json`.
func has_attribute_thresholds() -> bool:
	return not _attribute_thresholds.is_empty()


func get_attribute_thresholds() -> Array:
	return _attribute_thresholds.duplicate(true)


## Dossiês dos 10 vilões (G4): registros e rótulos lidos do bloco ASCII do EXE
## 1990. O caminho 1986 não lê este arquivo.
func has_dossier_strings() -> bool:
	return not _dossier_strings.is_empty()


func get_dossier_strings() -> Dictionary:
	return _dossier_strings


func get_dossier_labels() -> Array:
	var value: Variant = _dossier_strings.get("labels", [])
	if typeof(value) != TYPE_ARRAY:
		return []
	return value as Array


func get_dossier_menu_names() -> Array:
	var value: Variant = _dossier_strings.get("menu_names", [])
	if typeof(value) != TYPE_ARRAY:
		return []
	return value as Array


func get_dossier_count() -> int:
	return _dossier_records().size()


## Registro do vilão `index` (0..9) com as oito chaves do EXE: `name`, `sex`,
## `occupation`, `hobby`, `hair_color`, `auto`, `feature` e `other`.
func get_dossier_record(index: int) -> Dictionary:
	var records: Array = _dossier_records()
	if index < 0 or index >= records.size():
		return {}
	var value: Variant = records[index]
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


func get_dossier_menu_name(index: int) -> String:
	var names: Array = get_dossier_menu_names()
	if index < 0 or index >= names.size():
		return ""
	return str(names[index])


func _dossier_records() -> Array:
	var value: Variant = _dossier_strings.get("records", [])
	if typeof(value) != TYPE_ARRAY:
		return []
	return value as Array


func _dossier_string_total() -> int:
	if _dossier_strings.is_empty():
		return 0
	var total: int = get_dossier_labels().size() + get_dossier_menu_names().size()
	for value: Variant in _dossier_records():
		if typeof(value) == TYPE_DICTIONARY:
			total += (value as Dictionary).size()
	return total


func has_clue_strings() -> bool:
	return not _clue_strings.is_empty()


func get_clue_strings() -> Dictionary:
	return _clue_strings


func has_fonts() -> bool:
	return not _fonts.is_empty()


func find_font(name: String) -> Dictionary:
	for font_value: Variant in _fonts:
		if typeof(font_value) != TYPE_DICTIONARY:
			continue
		var font: Dictionary = font_value as Dictionary
		if str(font.get("name", "")) == name:
			return font
	return {}


func find_location(index: int) -> String:
	if index < 1 or index > _locations.size():
		return ""
	return str(_locations[index - 1])


func find_city(city_id: int) -> Dictionary:
	for city_value: Variant in _cities:
		if typeof(city_value) != TYPE_DICTIONARY:
			continue
		var city: Dictionary = city_value as Dictionary
		if int(city.get("id", -1)) == city_id:
			return city
	return {}


func get_palette(city_id: int) -> Array:
	var value: Variant = _palettes.get(str(city_id), null)
	if typeof(value) != TYPE_ARRAY:
		return []
	return value as Array


func load_city_texture(city_id: int) -> Texture2D:
	var city: Dictionary = find_city(city_id)
	if city.is_empty():
		_error("cidade não encontrada no índice: %d" % city_id)
		return null
	var graphic_value: Variant = city.get("graphic", null)
	if typeof(graphic_value) != TYPE_DICTIONARY:
		_error("cidade %d sem bloco graphic" % city_id)
		return null
	var graphic: Dictionary = graphic_value as Dictionary
	return _load_texture(str(graphic.get("path", "")))


func load_screen_texture(name: String) -> Texture2D:
	var wanted: String = name.to_lower()
	for screen_value: Variant in _screens:
		if typeof(screen_value) != TYPE_DICTIONARY:
			continue
		var screen: Dictionary = screen_value as Dictionary
		if str(screen.get("name", "")).to_lower() == wanted:
			return _load_texture(str(screen.get("path", "")))
	_error("tela não encontrada no índice: %s" % name)
	return null


func find_resource(resource_id: int) -> Dictionary:
	for resource_value: Variant in _resources:
		if typeof(resource_value) != TYPE_DICTIONARY:
			continue
		var resource: Dictionary = resource_value as Dictionary
		if int(resource.get("id", -1)) == resource_id:
			return resource
	return {}


func load_resource_texture(resource_id: int) -> Texture2D:
	var resource: Dictionary = find_resource(resource_id)
	if resource.is_empty():
		_error("recurso de UI não encontrado no índice: %d" % resource_id)
		return null
	return _load_texture(str(resource.get("path", "")))


func load_all_textures() -> Dictionary:
	var city_count: int = 0
	var screen_count: int = 0
	var resource_count: int = 0
	var failed: int = 0
	for city_value: Variant in _cities:
		if typeof(city_value) != TYPE_DICTIONARY:
			failed += 1
			continue
		var city: Dictionary = city_value as Dictionary
		if load_city_texture(int(city.get("id", -1))) == null:
			failed += 1
		else:
			city_count += 1
	for screen_value: Variant in _screens:
		if typeof(screen_value) != TYPE_DICTIONARY:
			failed += 1
			continue
		var screen: Dictionary = screen_value as Dictionary
		if load_screen_texture(str(screen.get("name", ""))) == null:
			failed += 1
		else:
			screen_count += 1
	for resource_value: Variant in _resources:
		if typeof(resource_value) != TYPE_DICTIONARY:
			failed += 1
			continue
		var resource: Dictionary = resource_value as Dictionary
		if load_resource_texture(int(resource.get("id", -1))) == null:
			failed += 1
		else:
			resource_count += 1
	return {
		"cities": city_count,
		"screens": screen_count,
		"resources": resource_count,
		"failed": failed,
	}


func _reset_state() -> void:
	pack_path = ""
	manifest = {}
	errors = PackedStringArray()
	warnings = PackedStringArray()
	_files = {}
	_cities = []
	_palettes = {}
	_screens = []
	_resources = []
	_locations = []
	_fonts = []
	_strings = {}
	_clue_strings = {}
	_computer_strings = {}
	_resume_strings = {}
	_texture_cache = {}


func _error(message: String) -> void:
	errors.append(message)


func _clue_string_total() -> int:
	if _clue_strings.is_empty():
		return 0
	var total: int = 0
	for key: String in ["at_previous_city", "at_suspect_city", "generic"]:
		var value: Variant = _clue_strings.get(key, [])
		if typeof(value) == TYPE_ARRAY:
			total += (value as Array).size()
	var roles_value: Variant = _clue_strings.get("roles", [])
	if typeof(roles_value) == TYPE_ARRAY:
		for group_value: Variant in roles_value as Array:
			if typeof(group_value) == TYPE_ARRAY:
				total += (group_value as Array).size()
	var phrases_value: Variant = _clue_strings.get("attribute_phrases", [])
	if typeof(phrases_value) == TYPE_ARRAY:
		for group_value: Variant in phrases_value as Array:
			if typeof(group_value) != TYPE_ARRAY:
				continue
			for value_value: Variant in group_value as Array:
				if typeof(value_value) == TYPE_ARRAY:
					total += (value_value as Array).size()
	return total


func _validate_files() -> bool:
	var files_value: Variant = manifest.get("files", null)
	if typeof(files_value) != TYPE_DICTIONARY:
		_error("manifest.json sem o dicionário 'files'")
		return false
	var files: Dictionary = files_value as Dictionary
	if files.is_empty():
		_error("manifest.json não lista nenhum arquivo")
		return false
	for key_value: Variant in files.keys():
		var rel: String = str(key_value)
		if not _is_safe_rel_path(rel):
			_error("caminho inválido no manifest: %s" % rel)
			continue
		var entry_value: Variant = files[key_value]
		if typeof(entry_value) != TYPE_DICTIONARY:
			_error("entrada inválida em manifest.files: %s" % rel)
			continue
		var entry: Dictionary = entry_value as Dictionary
		var full: String = pack_path.path_join(rel)
		if not FileAccess.file_exists(full):
			_error("arquivo listado no manifest não existe: %s" % rel)
			continue
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(full)
		if bytes.size() != int(entry.get("size", -1)):
			_error("tamanho não confere em %s" % rel)
			continue
		if _sha256(bytes) != str(entry.get("sha256", "")).to_lower():
			_error("SHA-256 não confere em %s" % rel)
			continue
		_files[rel] = true
	return errors.is_empty()


func _read_json(rel_path: String) -> Variant:
	if not _is_safe_rel_path(rel_path):
		_error("caminho de JSON inválido: %s" % rel_path)
		return null
	if not _files.has(rel_path):
		_error("JSON não listado no manifest: %s" % rel_path)
		return null
	var full: String = pack_path.path_join(rel_path)
	var text: String = FileAccess.get_file_as_string(full)
	if text.is_empty():
		_error("JSON vazio ou ilegível: %s" % rel_path)
		return null
	var value: Variant = JSON.parse_string(text)
	if value == null:
		_error("JSON inválido: %s" % rel_path)
	return value


func _load_texture(rel_path: String) -> Texture2D:
	if not _is_safe_rel_path(rel_path):
		_error("caminho de textura inválido: %s" % rel_path)
		return null
	if not _files.has(rel_path):
		_error("textura não listada no manifest: %s" % rel_path)
		return null
	if _texture_cache.has(rel_path):
		return _texture_cache[rel_path] as Texture2D
	var full: String = pack_path.path_join(rel_path)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(full)
	if bytes.is_empty():
		_error("textura vazia ou ilegível: %s" % rel_path)
		return null
	var image: Image = Image.new()
	var error: Error = image.load_png_from_buffer(bytes)
	if error != OK:
		_error("PNG inválido em %s (%s)" % [rel_path, error_string(error)])
		return null
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_texture_cache[rel_path] = texture
	return texture


static func _is_safe_rel_path(path: String) -> bool:
	if path.is_empty():
		return false
	if path.is_absolute_path():
		return false
	if path.begins_with("/") or path.begins_with("\\"):
		return false
	if path.contains(".."):
		return false
	return true


static func _sha256(bytes: PackedByteArray) -> String:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()


# -- adaptador para o núcleo de caso ----------------------------------------

## Converte os tokens de gênero 1990 (`0x80..0x83`) para as formas `@0..@3`
## que o `CaseEngine` 1986 substitui pelo sexo do suspeito. A tabela original
## está em `tools/decode_1990.py` (`GENDER_TOKENS`):
##
## * `0x80` = "She "/"He " (sujeito capitalizado; não aparece nas pistas do
##   pack, mantido por completude);
## * `0x81` = " she "/" he " (sujeito);
## * `0x82` = " her "/" his " (possessivo);
## * `0x83` = " her "/" him " (objeto; o 1986 não tem esta 4.ª forma).
##
## Os tokens já trazem os espaços nas duas pontas, então a conversão os
## preserva; o `CaseEngine` 1990 recebe uma 4.ª forma de pronome em
## `sign_on`/`game_screen_1990.gd` sem alterar o caminho 1986.
static func convert_clue_tokens(text: String) -> String:
	var result: String = text
	result = result.replace("\u0080", "@0 ")
	result = result.replace("\u0081", " @1 ")
	result = result.replace("\u0082", " @2 ")
	result = result.replace("\u0083", " @3 ")
	return result


## Traduz uma cidade do pack 1990 para o dicionário que o `CaseEngine` 1986
## consome (`items`, `descriptions`, `available_clue_categories` e `clues`).
## `categories` e `clues` estão na mesma ordem no pack; cada categoria vira uma
## chave de texto em `clues`, como no JSON de cidade 1986. O bloco `city` com
## `map_a`/`map_b` vem de `map.x`/`map.y`: é a coordenada usada pela fórmula de
## horas de viagem 1990 (`FUN_0000_ecc2`).
static func case_city_data(city: Dictionary) -> Dictionary:
	var categories: Array = []
	var raw_categories: Variant = city.get("categories", [])
	if typeof(raw_categories) == TYPE_ARRAY:
		for value: Variant in raw_categories as Array:
			categories.append(int(value))
	var clue_lists: Array = []
	var raw_clues: Variant = city.get("clues", [])
	if typeof(raw_clues) == TYPE_ARRAY:
		clue_lists = raw_clues as Array
	var clue_table: Dictionary = {}
	for index: int in range(mini(categories.size(), clue_lists.size())):
		var phrases: Array = []
		var raw_phrases: Variant = clue_lists[index]
		if typeof(raw_phrases) == TYPE_ARRAY:
			for phrase: Variant in raw_phrases as Array:
				phrases.append(convert_clue_tokens(str(phrase)))
		clue_table[str(int(categories[index]))] = phrases
	var map_point: Dictionary = {}
	var raw_map: Variant = city.get("map", {})
	if typeof(raw_map) == TYPE_DICTIONARY:
		map_point = raw_map as Dictionary
	return {
		"city": {
			"map_a": int(map_point.get("x", 0)),
			"map_b": int(map_point.get("y", 0)),
		},
		"items": _array_copy(city.get("items", [])),
		"descriptions": _array_copy(city.get("descriptions", [])),
		"available_clue_categories": categories,
		"clues": clue_table,
	}


static func _array_copy(value: Variant) -> Array:
	if typeof(value) != TYPE_ARRAY:
		return []
	return (value as Array).duplicate()
