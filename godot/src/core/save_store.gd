extends RefCounted

## Saves locais (F8), equivalentes a DETECTIV.DAT/HALLFAME.DAT.
##
## Dois documentos JSON versionados por variante do jogo:
##
##   user://saves/carmen-1986-detectiv.json  -> roster + caso atual
##   user://saves/carmen-1986-hallfame.json  -> HALLFAME (limite 28)
##
## O sufixo de variante separa o modo classico 1986 de uma eventual versao
## enhanced/deluxe. O diretorio e configuravel para que os testes usem um
## caminho temporario e nunca gravem no repositorio.
##
## Documento comum:
##   format         string  "carmen-sandiego-remake/detectiv" | ".../hallfame"
##   version        int     schema atual (4)
##   variant        string  "1986"
##   port_version   string  versao do port que gravou
##
## Detectiv:
##   roster         array de {name: string, solved: int}
##   current_case   objeto do caso ou null
##   settings       {randomization: "classic" | "alternate"}
##
## Hall da fama:
##   entries        array de {name: string, solved: int} (ate 28)
##
## O bundle de export/import usa format ".../save-bundle" com os dois
## documentos aninhados em `detective` e `hall_of_fame`.
##
## Falha de leitura (JSON invalido/truncado, formato ou versao desconhecida)
## nao interrompe o jogo: o carregamento devolve defaults e registra o erro em
## `errors`; a proxima gravacao cria um save novo.
##
## Migracoes ao carregar (regravadas na primeira carga bem-sucedida):
##   v1 -> v4: `case` vira `current_case`, `names` vira `entries`.
##   v2 -> v4: estados do xorshift32 viram estados do LCG16 (F11). Nao existe
##             conversao fiel do fluxo; o estado misturado e documentado e
##             apenas mantem o caso retomavel.
##   v3 -> v4: acrescenta `settings.randomization` e o modo de RNG do caso
##             salvo (F14). Saves v3 retomam no modo classico.

const FORMAT_DETECTIVE: String = "carmen-sandiego-remake/detectiv"
const FORMAT_HALL_OF_FAME: String = "carmen-sandiego-remake/hallfame"
const FORMAT_BUNDLE: String = "carmen-sandiego-remake/save-bundle"
const SCHEMA_VERSION: int = 4
const LCG_SCHEMA_VERSION: int = 3
const XORSHIFT_SCHEMA_VERSION: int = 2
const LEGACY_SCHEMA_VERSION: int = 1
const RANDOMIZATION_CLASSIC: String = "classic"
const RANDOMIZATION_ALTERNATE: String = "alternate"
const PORT_VERSION: String = "0.8.0"
const DEFAULT_VARIANT: String = "1986"
const DEFAULT_ROOT: String = "user://saves"
const HALL_OF_FAME_LIMIT: int = 28
const FILE_PREFIX: String = "carmen"

var base_dir: String = DEFAULT_ROOT
var variant: String = DEFAULT_VARIANT
var errors: Array[String] = []
var migrated: bool = false
## Configuração do perfil (F14). O modo clássico é sempre o padrão.
var settings: Dictionary = {"randomization": RANDOMIZATION_CLASSIC}


## Raiz efetiva dos saves. O projeto usa `user://saves`; o runner de testes
## sobrescreve a setting `carmen/saves/root` para um diretorio isolado.
static func default_root() -> String:
	return str(ProjectSettings.get_setting("carmen/saves/root", DEFAULT_ROOT))


func _init(p_base_dir: String = DEFAULT_ROOT, p_variant: String = DEFAULT_VARIANT) -> void:
	base_dir = p_base_dir
	variant = sanitize_variant(p_variant)


func detective_path() -> String:
	return base_dir.path_join("%s-%s-detectiv.json" % [FILE_PREFIX, variant])


func hall_of_fame_path() -> String:
	return base_dir.path_join("%s-%s-hallfame.json" % [FILE_PREFIX, variant])


func clear_errors() -> void:
	errors.clear()
	migrated = false


## ---- gravar --------------------------------------------------------------

func save_detective(roster: Array, current_case: Variant) -> bool:
	if current_case != null and typeof(current_case) != TYPE_DICTIONARY:
		errors.append("caso atual invalido: esperado objeto ou null")
		return false
	var doc: Dictionary = make_detective_doc(roster, current_case, variant, settings)
	return _write_json(detective_path(), doc)


func save_hall_of_fame(entries: Array) -> bool:
	var doc: Dictionary = make_hall_of_fame_doc(entries, variant)
	return _write_json(hall_of_fame_path(), doc)


func save_profile(roster: Array, hall_of_fame: Array, current_case: Variant) -> bool:
	var detective_ok: bool = save_detective(roster, current_case)
	var hall_ok: bool = save_hall_of_fame(hall_of_fame)
	return detective_ok and hall_ok


## Lê apenas a configuração persistida (cria o padrão clássico se não houver
## save). Não altera roster/caso e não falha se o arquivo estiver ausente.
func load_randomization() -> String:
	load_detective()
	return get_randomization()


func get_randomization() -> String:
	return normalize_randomization(settings.get("randomization", RANDOMIZATION_CLASSIC))


func set_randomization(mode: String) -> void:
	settings = normalize_settings({"randomization": mode})


## Grava só a configuração, preservando roster, HALLFAME e caso atual.
func save_randomization(mode: String) -> bool:
	var loaded: Dictionary = load_detective()
	set_randomization(mode)
	if not bool(loaded.get("ok", false)):
		return save_detective([] as Array, null)
	return save_detective(
		loaded.get("roster", []) as Array,
		loaded.get("current_case")
	)


## ---- carregar ------------------------------------------------------------

## Ausente nao e erro (jogo novo). Corrompido e erro, mas devolve defaults.
func load_detective() -> Dictionary:
	var result: Dictionary = {
		"ok": true,
		"missing": false,
		"roster": [] as Array,
		"current_case": null as Variant,
		"settings": normalize_settings(settings),
		"migrated": false,
		"errors": [] as Array,
	}
	var path: String = detective_path()
	if not FileAccess.file_exists(path):
		result["missing"] = true
		return result
	var read: Dictionary = _read_text(path)
	if not bool(read.get("ok", false)):
		result["ok"] = false
		result["errors"] = [str(read.get("error", ""))]
		return result
	var parsed: Dictionary = parse_document(str(read.get("text", "")), FORMAT_DETECTIVE, variant)
	if not bool(parsed.get("ok", false)):
		result["ok"] = false
		result["errors"] = [str(parsed.get("error", ""))]
		return result
	var doc: Dictionary = parsed.get("doc", {}) as Dictionary
	var roster_value: Variant = doc.get("roster", [])
	if typeof(roster_value) != TYPE_ARRAY:
		result["ok"] = false
		result["errors"] = ["campo roster invalido"]
		return result
	result["roster"] = normalize_roster(roster_value)
	var case_value: Variant = doc.get("current_case", null)
	result["current_case"] = _normalize_case(case_value)
	settings = normalize_settings(doc.get("settings", settings))
	result["settings"] = normalize_settings(settings)
	result["migrated"] = bool(parsed.get("migrated", false))
	if bool(result["migrated"]):
		migrated = true
		# Regrava no schema atual; se falhar, o dado carregado continua valido.
		save_detective(result.get("roster", []) as Array, result.get("current_case"))
	return result


func load_hall_of_fame() -> Dictionary:
	var result: Dictionary = {
		"ok": true,
		"missing": false,
		"entries": [] as Array,
		"migrated": false,
		"errors": [] as Array,
	}
	var path: String = hall_of_fame_path()
	if not FileAccess.file_exists(path):
		result["missing"] = true
		return result
	var read: Dictionary = _read_text(path)
	if not bool(read.get("ok", false)):
		result["ok"] = false
		result["errors"] = [str(read.get("error", ""))]
		return result
	var parsed: Dictionary = parse_document(str(read.get("text", "")), FORMAT_HALL_OF_FAME, variant)
	if not bool(parsed.get("ok", false)):
		result["ok"] = false
		result["errors"] = [str(parsed.get("error", ""))]
		return result
	var doc: Dictionary = parsed.get("doc", {}) as Dictionary
	var entries_value: Variant = doc.get("entries", [])
	if typeof(entries_value) != TYPE_ARRAY:
		result["ok"] = false
		result["errors"] = ["campo entries invalido"]
		return result
	result["entries"] = normalize_hall_of_fame(entries_value)
	result["migrated"] = bool(parsed.get("migrated", false))
	if bool(result["migrated"]):
		migrated = true
		save_hall_of_fame(result.get("entries", []) as Array)
	return result


func load_profile() -> Dictionary:
	var detective: Dictionary = load_detective()
	var hall: Dictionary = load_hall_of_fame()
	var combined_errors: Array = []
	for message_value: Variant in detective.get("errors", []) as Array:
		combined_errors.append(str(message_value))
	for message_value: Variant in hall.get("errors", []) as Array:
		combined_errors.append(str(message_value))
	var detective_missing: bool = bool(detective.get("missing", false))
	var hall_missing: bool = bool(hall.get("missing", false))
	return {
		"ok": bool(detective.get("ok", false)) and bool(hall.get("ok", false)),
		"missing": detective_missing and hall_missing,
		"roster": detective.get("roster", []) as Array,
		"current_case": detective.get("current_case", null) as Variant,
		"hall_of_fame": hall.get("entries", []) as Array,
		"settings": normalize_settings(detective.get("settings", settings)),
		"migrated": bool(detective.get("migrated", false)) or bool(hall.get("migrated", false)),
		"errors": combined_errors,
	}


# ---- export/import -------------------------------------------------------

## Exporta os dois documentos em um unico bundle JSON.
func export_profile(path: String) -> bool:
	var profile: Dictionary = load_profile()
	if not bool(profile.get("ok", false)):
		for message_value: Variant in profile.get("errors", []) as Array:
			errors.append(str(message_value))
		return false
	var bundle: Dictionary = make_bundle_doc(
		profile.get("roster", []) as Array,
		profile.get("hall_of_fame", []) as Array,
		profile.get("current_case"),
		variant,
		profile.get("settings", settings)
	)
	return _write_json(path, bundle)


## Importa um bundle previamente exportado e regrava os dois arquivos locais.
func import_profile(path: String) -> Dictionary:
	var result: Dictionary = {
		"ok": false,
		"roster": [] as Array,
		"hall_of_fame": [] as Array,
		"current_case": null as Variant,
		"settings": default_settings(),
		"errors": [] as Array,
	}
	var read: Dictionary = _read_text(path)
	if not bool(read.get("ok", false)):
		result["errors"] = [str(read.get("error", ""))]
		return result
	var parsed: Dictionary = parse_document(str(read.get("text", "")), FORMAT_BUNDLE, variant)
	if not bool(parsed.get("ok", false)):
		result["errors"] = [str(parsed.get("error", ""))]
		return result
	var doc: Dictionary = parsed.get("doc", {}) as Dictionary
	var detective_value: Variant = doc.get("detective", null)
	var hall_value: Variant = doc.get("hall_of_fame", null)
	if typeof(detective_value) != TYPE_DICTIONARY or typeof(hall_value) != TYPE_DICTIONARY:
		result["errors"] = ["bundle sem detective/hall_of_fame"]
		return result
	var detective: Dictionary = detective_value as Dictionary
	var hall: Dictionary = hall_value as Dictionary
	if not bool(validate_document(detective, FORMAT_DETECTIVE, variant).get("ok", false)):
		result["errors"] = ["documento detective invalido no bundle"]
		return result
	if not bool(validate_document(hall, FORMAT_HALL_OF_FAME, variant).get("ok", false)):
		result["errors"] = ["documento hall_of_fame invalido no bundle"]
		return result
	var roster: Array = normalize_roster(detective.get("roster", []))
	var entries: Array = normalize_hall_of_fame(hall.get("entries", []))
	var current_case: Variant = _normalize_case(detective.get("current_case", null))
	settings = normalize_settings(detective.get("settings", settings))
	var written: bool = save_profile(roster, entries, current_case)
	result["ok"] = written
	result["roster"] = roster
	result["hall_of_fame"] = entries
	result["current_case"] = current_case
	result["settings"] = normalize_settings(settings)
	if not written:
		result["errors"] = errors.duplicate()
	return result


# ---- schema puro (testavel sem I/O) --------------------------------------

static func default_settings() -> Dictionary:
	return {"randomization": RANDOMIZATION_CLASSIC}


## Qualquer valor desconhecido cai no clássico, que é o padrão do perfil.
static func normalize_randomization(value: Variant) -> String:
	if typeof(value) == TYPE_STRING:
		var text: String = str(value).strip_edges().to_lower()
		if text == RANDOMIZATION_ALTERNATE:
			return RANDOMIZATION_ALTERNATE
	return RANDOMIZATION_CLASSIC


static func normalize_settings(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return default_settings()
	var source: Dictionary = value as Dictionary
	return {
		"randomization": normalize_randomization(
			source.get("randomization", RANDOMIZATION_CLASSIC)
		),
	}


static func sanitize_variant(value: String) -> String:
	var cleaned: String = ""
	for index: int in range(value.length()):
		var code: int = value.unicode_at(index)
		var is_lower: bool = code >= 97 and code <= 122
		var is_digit: bool = code >= 48 and code <= 57
		if is_lower or is_digit or code == 95 or code == 45:
			cleaned += String.chr(code)
	return cleaned if not cleaned.is_empty() else DEFAULT_VARIANT


static func make_detective_doc(
	roster: Array,
	current_case: Variant,
	p_variant: String = DEFAULT_VARIANT,
	p_settings: Variant = null
) -> Dictionary:
	return {
		"format": FORMAT_DETECTIVE,
		"version": SCHEMA_VERSION,
		"variant": sanitize_variant(p_variant),
		"port_version": PORT_VERSION,
		"roster": normalize_roster(roster),
		"current_case": _normalize_case(current_case),
		"settings": normalize_settings(p_settings),
	}


static func make_hall_of_fame_doc(
	entries: Array,
	p_variant: String = DEFAULT_VARIANT
) -> Dictionary:
	return {
		"format": FORMAT_HALL_OF_FAME,
		"version": SCHEMA_VERSION,
		"variant": sanitize_variant(p_variant),
		"port_version": PORT_VERSION,
		"entries": normalize_hall_of_fame(entries),
	}


static func normalize_roster(value: Variant) -> Array:
	var result: Array = []
	if typeof(value) != TYPE_ARRAY:
		return result
	for entry_value: Variant in value as Array:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value as Dictionary
		var name_text: String = str(entry.get("name", "")).strip_edges()
		if name_text.is_empty():
			continue
		result.append({
			"name": name_text,
			"solved": maxi(int(entry.get("solved", 0)), 0),
		})
	return result


## Mantem a semantica do F6: no maximo 28, descartando os mais antigos.
static func normalize_hall_of_fame(value: Variant) -> Array:
	var result: Array = []
	if typeof(value) != TYPE_ARRAY:
		return result
	for entry_value: Variant in value as Array:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value as Dictionary
		var name_text: String = str(entry.get("name", "")).strip_edges()
		if name_text.is_empty():
			continue
		result.append({
			"name": name_text,
			"solved": maxi(int(entry.get("solved", 0)), 0),
		})
	while result.size() > HALL_OF_FAME_LIMIT:
		result.remove_at(0)
	return result


static func make_bundle_doc(
	roster: Array,
	hall_of_fame: Array,
	current_case: Variant,
	p_variant: String = DEFAULT_VARIANT,
	p_settings: Variant = null
) -> Dictionary:
	var resolved_variant: String = sanitize_variant(p_variant)
	return {
		"format": FORMAT_BUNDLE,
		"version": SCHEMA_VERSION,
		"variant": resolved_variant,
		"port_version": PORT_VERSION,
		"detective": make_detective_doc(
			roster, current_case, resolved_variant, p_settings
		),
		"hall_of_fame": make_hall_of_fame_doc(hall_of_fame, resolved_variant),
	}


## Valida um documento ja decodificado (schema atual) sem tocar no disco.
static func validate_document(doc: Dictionary, expected_format: String, expected_variant: String) -> Dictionary:
	if str(doc.get("format", "")) != expected_format:
		return {"ok": false, "error": "format desconhecido: %s" % str(doc.get("format", ""))}
	var version_value: Variant = doc.get("version", null)
	if typeof(version_value) != TYPE_INT and typeof(version_value) != TYPE_FLOAT:
		return {"ok": false, "error": "version ausente ou invalida"}
	if int(version_value) != SCHEMA_VERSION:
		return {"ok": false, "error": "schema nao migrado: %d" % int(version_value)}
	if str(doc.get("variant", "")) != expected_variant:
		return {"ok": false, "error": "variante de save inesperada: %s" % str(doc.get("variant", ""))}
	return {"ok": true, "error": ""}


## Decodifica e valida/migra o texto JSON. Nao lanca excecao e nunca devolve
## dados parciais: em erro, `ok=false` e `error` explica o motivo.
static func parse_document(
	text: String,
	expected_format: String,
	expected_variant: String
) -> Dictionary:
	var parser: JSON = JSON.new()
	var parse_error: int = parser.parse(text)
	if parse_error != OK:
		return {
			"ok": false,
			"doc": {},
			"migrated": false,
			"error": "JSON invalido na linha %d: %s" % [
				parser.get_error_line(), parser.get_error_message()
			],
		}
	var value: Variant = parser.data
	if typeof(value) != TYPE_DICTIONARY:
		return {"ok": false, "doc": {}, "migrated": false, "error": "JSON nao e um objeto"}
	var doc: Dictionary = value as Dictionary
	var format_value: Variant = doc.get("format", null)
	if typeof(format_value) != TYPE_STRING:
		return {"ok": false, "doc": {}, "migrated": false, "error": "format ausente"}
	if str(format_value) != expected_format:
		return {
			"ok": false,
			"doc": {},
			"migrated": false,
			"error": "format desconhecido: %s" % str(format_value),
		}
	var version_value: Variant = doc.get("version", null)
	if typeof(version_value) != TYPE_INT and typeof(version_value) != TYPE_FLOAT:
		return {"ok": false, "doc": {}, "migrated": false, "error": "version ausente ou invalida"}
	var version: int = int(version_value)
	if version == SCHEMA_VERSION:
		var validation: Dictionary = validate_document(doc, expected_format, expected_variant)
		if not bool(validation.get("ok", false)):
			return {
				"ok": false,
				"doc": {},
				"migrated": false,
				"error": str(validation.get("error", "")),
			}
		return {"ok": true, "doc": doc, "migrated": false, "error": ""}
	if version == LCG_SCHEMA_VERSION:
		var migrated_v3: Dictionary = migrate_v3_document(doc, expected_format, expected_variant)
		if migrated_v3.is_empty():
			return {
				"ok": false,
				"doc": {},
				"migrated": false,
				"error": "schema 3 nao pode ser migrado para %s" % expected_format,
			}
		return {"ok": true, "doc": migrated_v3, "migrated": true, "error": ""}
	if version == XORSHIFT_SCHEMA_VERSION:
		var migrated_v2: Dictionary = migrate_v2_document(doc, expected_format, expected_variant)
		if migrated_v2.is_empty():
			return {
				"ok": false,
				"doc": {},
				"migrated": false,
				"error": "schema 2 nao pode ser migrado para %s" % expected_format,
			}
		return {"ok": true, "doc": migrated_v2, "migrated": true, "error": ""}
	if version == LEGACY_SCHEMA_VERSION:
		var migrated_doc: Dictionary = migrate_document(doc, expected_format, expected_variant)
		if migrated_doc.is_empty():
			return {
				"ok": false,
				"doc": {},
				"migrated": false,
				"error": "schema 1 nao pode ser migrado para %s" % expected_format,
			}
		return {"ok": true, "doc": migrated_doc, "migrated": true, "error": ""}
	return {
		"ok": false,
		"doc": {},
		"migrated": false,
		"error": "versao de schema desconhecida: %d" % version,
	}


## Schema 1 (legado): detective usava `case`, hall da fama usava `names`
## (apenas nomes, sem contagem) e nao havia `variant`/`port_version`.
static func migrate_document(
	doc: Dictionary,
	expected_format: String,
	expected_variant: String
) -> Dictionary:
	if int(doc.get("version", 0)) != LEGACY_SCHEMA_VERSION:
		return {}
	var result: Dictionary = doc.duplicate(true)
	result["format"] = expected_format
	result["version"] = SCHEMA_VERSION
	result["variant"] = expected_variant
	result["port_version"] = PORT_VERSION
	result["settings"] = normalize_settings(result.get("settings"))
	match expected_format:
		FORMAT_DETECTIVE:
			var legacy_case: Variant = result.get("case", null)
			if not result.has("current_case"):
				result["current_case"] = _normalize_case(legacy_case)
			result.erase("case")
			result["roster"] = normalize_roster(result.get("roster", []))
		FORMAT_HALL_OF_FAME:
			var legacy_names: Variant = result.get("names", null)
			if not result.has("entries") and typeof(legacy_names) == TYPE_ARRAY:
				var entries: Array = []
				for name_value: Variant in legacy_names as Array:
					var name_text: String = str(name_value).strip_edges()
					if not name_text.is_empty():
						entries.append({"name": name_text, "solved": 0})
				result["entries"] = entries
			result.erase("names")
			result["entries"] = normalize_hall_of_fame(result.get("entries", []))
		_:
			return {}
	return result


## Schema 3: perfil anterior à F14. Ganha a configuração
## `settings.randomization` e o modo de RNG no caso salvo; ambos os defaults
## apontam para o clássico, o único modo que existia.
static func migrate_v3_document(
	doc: Dictionary,
	expected_format: String,
	expected_variant: String
) -> Dictionary:
	if int(doc.get("version", 0)) != LCG_SCHEMA_VERSION:
		return {}
	var result: Dictionary = doc.duplicate(true)
	result["format"] = expected_format
	result["version"] = SCHEMA_VERSION
	result["variant"] = expected_variant
	result["port_version"] = PORT_VERSION
	match expected_format:
		FORMAT_DETECTIVE:
			result["roster"] = normalize_roster(result.get("roster", []))
			result["settings"] = normalize_settings(result.get("settings"))
			result["current_case"] = _normalize_case(result.get("current_case", null))
		FORMAT_HALL_OF_FAME:
			result["entries"] = normalize_hall_of_fame(result.get("entries", []))
		FORMAT_BUNDLE:
			var detective_value: Variant = result.get("detective", null)
			if typeof(detective_value) != TYPE_DICTIONARY:
				return {}
			var detective: Dictionary = detective_value as Dictionary
			detective["format"] = FORMAT_DETECTIVE
			detective["version"] = SCHEMA_VERSION
			detective["variant"] = expected_variant
			detective["port_version"] = PORT_VERSION
			detective["roster"] = normalize_roster(detective.get("roster", []))
			detective["settings"] = normalize_settings(detective.get("settings"))
			detective["current_case"] = _normalize_case(detective.get("current_case", null))
			var hall_value: Variant = result.get("hall_of_fame", null)
			if typeof(hall_value) != TYPE_DICTIONARY:
				return {}
			var hall: Dictionary = hall_value as Dictionary
			hall["format"] = FORMAT_HALL_OF_FAME
			hall["version"] = SCHEMA_VERSION
			hall["variant"] = expected_variant
			hall["port_version"] = PORT_VERSION
			hall["entries"] = normalize_hall_of_fame(hall.get("entries", []))
		_:
			return {}
	return result


## Schema 2: estados de 32 bits do xorshift. Nao ha conversao fiel do fluxo
## para o LCG16; o estado e misturado apenas para continuar deterministico.
static func migrate_v2_document(
	doc: Dictionary,
	expected_format: String,
	expected_variant: String
) -> Dictionary:
	if int(doc.get("version", 0)) != XORSHIFT_SCHEMA_VERSION:
		return {}
	var result: Dictionary = doc.duplicate(true)
	result["format"] = expected_format
	result["version"] = SCHEMA_VERSION
	result["variant"] = expected_variant
	result["port_version"] = PORT_VERSION
	result["settings"] = normalize_settings(result.get("settings"))
	match expected_format:
		FORMAT_DETECTIVE:
			result["roster"] = normalize_roster(result.get("roster", []))
			result["current_case"] = _migrate_v2_case(result.get("current_case", null))
		FORMAT_HALL_OF_FAME:
			result["entries"] = normalize_hall_of_fame(result.get("entries", []))
		FORMAT_BUNDLE:
			var detective_value: Variant = result.get("detective", null)
			if typeof(detective_value) != TYPE_DICTIONARY:
				return {}
			var detective: Dictionary = detective_value as Dictionary
			detective["format"] = FORMAT_DETECTIVE
			detective["version"] = SCHEMA_VERSION
			detective["variant"] = expected_variant
			detective["port_version"] = PORT_VERSION
			detective["roster"] = normalize_roster(detective.get("roster", []))
			detective["current_case"] = _migrate_v2_case(detective.get("current_case", null))
			var hall_value: Variant = result.get("hall_of_fame", null)
			if typeof(hall_value) != TYPE_DICTIONARY:
				return {}
			var hall: Dictionary = hall_value as Dictionary
			hall["format"] = FORMAT_HALL_OF_FAME
			hall["version"] = SCHEMA_VERSION
			hall["variant"] = expected_variant
			hall["port_version"] = PORT_VERSION
			hall["entries"] = normalize_hall_of_fame(hall.get("entries", []))
		_:
			return {}
	return result


static func _migrate_v2_case(value: Variant) -> Variant:
	if typeof(value) != TYPE_DICTIONARY:
		return null
	var case_doc: Dictionary = (value as Dictionary).duplicate(true)
	if case_doc.has("seed"):
		case_doc["seed"] = lcg_state_from_xorshift(int(case_doc.get("seed", 0)))
	if case_doc.has("flow_rng_state"):
		case_doc["flow_rng_state"] = lcg_state_from_xorshift(int(case_doc.get("flow_rng_state", 0)))
	var engine_value: Variant = case_doc.get("engine", null)
	if typeof(engine_value) == TYPE_DICTIONARY:
		var engine_doc: Dictionary = engine_value as Dictionary
		if engine_doc.has("rng_state"):
			engine_doc["rng_state"] = lcg_state_from_xorshift(int(engine_doc.get("rng_state", 0)))
		if engine_doc.has("seed"):
			engine_doc["seed"] = lcg_state_from_xorshift(int(engine_doc.get("seed", 0)))
		engine_doc["rng_mode"] = RANDOMIZATION_CLASSIC
	case_doc["rng_mode"] = RANDOMIZATION_CLASSIC
	return case_doc


## Mistura documentada de 32 -> 16 bits para saves antigos.
static func lcg_state_from_xorshift(state_value: int) -> int:
	return (state_value ^ (state_value >> 16)) & 0xFFFF


# ---- internos ------------------------------------------------------------

## O caso salvo registra o modo de RNG usado (F14); documentos anteriores
## caem no clássico. O motor guarda o próprio modo no subdocumento `engine`.
static func _normalize_case(value: Variant) -> Variant:
	if typeof(value) != TYPE_DICTIONARY:
		return null
	var case_doc: Dictionary = (value as Dictionary).duplicate(true)
	var mode: String = normalize_randomization(
		case_doc.get("rng_mode", RANDOMIZATION_CLASSIC)
	)
	case_doc["rng_mode"] = mode
	var engine_value: Variant = case_doc.get("engine", null)
	if typeof(engine_value) == TYPE_DICTIONARY:
		var engine_doc: Dictionary = engine_value as Dictionary
		engine_doc["rng_mode"] = normalize_randomization(
			engine_doc.get("rng_mode", mode)
		)
	return case_doc


func _read_text(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "text": "", "error": "falha ao abrir %s (erro %d)" % [path, FileAccess.get_open_error()]}
	var text: String = file.get_as_text()
	file.close()
	return {"ok": true, "text": text, "error": ""}


func _write_json(path: String, doc: Dictionary) -> bool:
	var directory: String = path.get_base_dir()
	if not directory.is_empty():
		var dir_error: int = DirAccess.make_dir_recursive_absolute(directory)
		if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
			errors.append("falha ao criar %s (erro %d)" % [directory, dir_error])
			return false
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		errors.append("falha ao gravar %s (erro %d)" % [path, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(doc, "\t", false))
	file.close()
	return true
