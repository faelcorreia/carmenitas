extends RefCounted

## Loader estrito dos packs de audio opcionais (1990 e 1992).
##
## O pack e gerado por `tools/build_resource_pack.py --audio-1990-source ...`
## (ou `--audio-1992-source ...`) em `godot/assets/generated/audio-<ano>/`
## (ignorado pelo git). Os WAVs usam o sufixo `.wav.bin` para nao passarem
## pelo importador do Godot; este loader valida o manifest, o SHA-256 e o
## cabecalho WAV, e entrega PCM 16 bits para o `SoundBoard`.
##
## O pack nao substitui o pacote 1986: ele so troca as cues de audio quando a
## opcao `carmen/audio_pack` (ou `?audio_pack=1990`/`?audio_pack=1992` no
## Web) seleciona a versao. Nenhum dado do jogo original e embutido no codigo.
##
## `audio_pack_1992.gd` herda desta classe e troca apenas o formato, a versao
## e o rotulo usado nas mensagens de erro.

const FORMAT_ID: String = "carmen-sandiego-1990-audio-pack"
const FORMAT_VERSION: int = 1

var errors: PackedStringArray = PackedStringArray()
var manifest: Dictionary = {}
var cues: Dictionary = {}
var aliases: Dictionary = {}
var groups: Dictionary = {}
var scenes: Dictionary = {}


func load_pack(base_dir: String) -> bool:
	errors.clear()
	manifest.clear()
	cues.clear()
	aliases.clear()
	groups.clear()
	scenes.clear()
	var label: String = _label()
	var manifest_path: String = base_dir.path_join("manifest.json")
	if not FileAccess.file_exists(manifest_path):
		_error("pack %s sem manifest.json: %s" % [label, manifest_path])
		return false
	var text: String = FileAccess.get_file_as_string(manifest_path)
	if text.is_empty():
		_error("manifest %s vazio ou ilegivel: %s" % [label, manifest_path])
		return false
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_error("manifest %s nao e um objeto JSON" % label)
		return false
	var document: Dictionary = parsed as Dictionary
	manifest = document
	if str(document.get("format", "")) != _format_id():
		_error("manifest %s com formato inesperado" % label)
		return false
	if int(document.get("format_version", 0)) != _format_version():
		_error("versao de manifest %s nao suportada" % label)
		return false
	var cues_value: Variant = document.get("cues", null)
	if typeof(cues_value) != TYPE_DICTIONARY:
		_error("manifest %s sem secao cues" % label)
		return false
	var cue_entries: Dictionary = cues_value as Dictionary
	if cue_entries.is_empty():
		_error("manifest %s sem cues" % label)
		return false
	for key_value: Variant in cue_entries.keys():
		var key: String = str(key_value)
		var entry_value: Variant = cue_entries[key_value]
		if typeof(entry_value) != TYPE_DICTIONARY:
			_error("cue %s %s nao e objeto" % [label, key])
			continue
		var entry: Dictionary = entry_value as Dictionary
		var relative: String = str(entry.get("path", ""))
		if not _valid_relative_path(relative):
			_error("cue %s %s com caminho invalido: %s" % [label, key, relative])
			continue
		var absolute: String = base_dir.path_join(relative)
		if not FileAccess.file_exists(absolute):
			_error("cue %s %s ausente: %s" % [label, key, absolute])
			continue
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(absolute)
		if bytes.is_empty():
			_error("cue %s %s vazio: %s" % [label, key, absolute])
			continue
		var expected_sha: String = str(entry.get("sha256", ""))
		if not expected_sha.is_empty() and _sha256(bytes) != expected_sha:
			_error("cue %s %s com SHA-256 divergente" % [label, key])
			continue
		var wav: Dictionary = parse_wav(bytes)
		if not bool(wav.get("ok", false)):
			_error("cue %s %s nao e WAV PCM valido" % [label, key])
			continue
		var channels: int = int(wav.get("channels", 0))
		var sample_rate: int = int(wav.get("sample_rate", 0))
		var bits: int = int(wav.get("bits", 0))
		if bits != 16 or channels < 1 or channels > 2 or sample_rate <= 0:
			_error("cue %s %s com formato PCM nao suportado" % [label, key])
			continue
		cues[key] = {
			"pcm": wav.get("pcm", PackedByteArray()),
			"channels": channels,
			"sample_rate": sample_rate,
			"path": relative,
		}
	_load_aliases(document)
	_load_groups(document)
	_load_scenes(document)
	if cues.is_empty():
		_error("manifest %s nao carregou nenhuma cue valida" % label)
		return false
	return true


## Ganchos sobrescritos por `audio_pack_1992.gd`.
func _format_id() -> String:
	return FORMAT_ID


func _format_version() -> int:
	return FORMAT_VERSION


func _label() -> String:
	return "1990"


func _load_aliases(document: Dictionary) -> void:
	var aliases_value: Variant = document.get("aliases", null)
	if typeof(aliases_value) != TYPE_DICTIONARY:
		return
	var entries: Dictionary = aliases_value as Dictionary
	for name_value: Variant in entries.keys():
		var name: String = str(name_value)
		var entry_value: Variant = entries[name_value]
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value as Dictionary
		var cue: String = str(entry.get("cue", ""))
		if cues.has(cue):
			aliases[name] = cue


func _load_groups(document: Dictionary) -> void:
	var groups_value: Variant = document.get("random_groups", null)
	if typeof(groups_value) != TYPE_DICTIONARY:
		return
	var entries: Dictionary = groups_value as Dictionary
	for name_value: Variant in entries.keys():
		var name: String = str(name_value)
		var entry_value: Variant = entries[name_value]
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value as Dictionary
		var list_value: Variant = entry.get("cues", null)
		if typeof(list_value) != TYPE_ARRAY:
			continue
		var valid: Array = []
		for cue_value: Variant in list_value as Array:
			var cue: String = str(cue_value)
			if cues.has(cue):
				valid.append(cue)
		if not valid.is_empty():
			groups[name] = valid


## Cenas de audio do pack 1992 (listas de ids do AUDIO.DAT resolvidas para
## cues). O pack 1990 nao tem a secao e o dicionario fica vazio.
func _load_scenes(document: Dictionary) -> void:
	var scenes_value: Variant = document.get("scenes", null)
	if typeof(scenes_value) != TYPE_DICTIONARY:
		return
	var entries: Dictionary = scenes_value as Dictionary
	for name_value: Variant in entries.keys():
		var name: String = str(name_value)
		var entry_value: Variant = entries[name_value]
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value as Dictionary
		var list_value: Variant = entry.get("cues", null)
		if typeof(list_value) != TYPE_ARRAY:
			continue
		var valid: Array = []
		for cue_value: Variant in list_value as Array:
			var cue: String = str(cue_value)
			if cues.has(cue):
				valid.append(cue)
		scenes[name] = valid


func has_cue(cue: String) -> bool:
	if cues.has(cue):
		return true
	return aliases.has(cue)


func resolve(cue: String) -> String:
	if cues.has(cue):
		return cue
	var target: String = str(aliases.get(cue, ""))
	if not target.is_empty() and cues.has(target):
		return target
	return ""


func get_cue(cue: String) -> Dictionary:
	var target: String = resolve(cue)
	if target.is_empty():
		return {}
	return cues[target] as Dictionary


func get_cue_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for key_value: Variant in cues.keys():
		names.append(str(key_value))
	names.sort()
	return names


func has_group(group: String) -> bool:
	return groups.has(group)


func get_group(group: String) -> Array:
	if not groups.has(group):
		return []
	return groups[group] as Array


func has_scene(scene: String) -> bool:
	return scenes.has(scene)


func get_scene(scene: String) -> Array:
	if not scenes.has(scene):
		return []
	return scenes[scene] as Array


func _error(message: String) -> void:
	errors.append(message)


static func _valid_relative_path(path: String) -> bool:
	if path.is_empty() or path.begins_with("/") or path.contains(".."):
		return false
	return path.ends_with(".wav.bin")


static func _sha256(data: PackedByteArray) -> String:
	var context: HashingContext = HashingContext.new()
	if context.start(HashingContext.HASH_SHA256) != OK:
		return ""
	if context.update(data) != OK:
		return ""
	return context.finish().hex_encode()


## Le um WAV PCM 16 bits (RIFF/WAVE) e devolve `pcm` sem o cabecalho.
static func parse_wav(data: PackedByteArray) -> Dictionary:
	if data.size() < 44:
		return {"ok": false}
	if data.slice(0, 4).get_string_from_ascii() != "RIFF":
		return {"ok": false}
	if data.slice(8, 12).get_string_from_ascii() != "WAVE":
		return {"ok": false}
	var cursor: int = 12
	var channels: int = 0
	var sample_rate: int = 0
	var bits: int = 0
	var pcm: PackedByteArray = PackedByteArray()
	while cursor + 8 <= data.size():
		var chunk_id: String = data.slice(cursor, cursor + 4).get_string_from_ascii()
		var chunk_size: int = _u32(data, cursor + 4)
		var payload_start: int = cursor + 8
		var payload_end: int = payload_start + chunk_size
		if payload_end > data.size():
			return {"ok": false}
		if chunk_id == "fmt ":
			if chunk_size < 16:
				return {"ok": false}
			var audio_format: int = _u16(data, payload_start)
			channels = _u16(data, payload_start + 2)
			sample_rate = _u32(data, payload_start + 4)
			bits = _u16(data, payload_start + 14)
			if audio_format != 1:
				return {"ok": false}
		elif chunk_id == "data":
			pcm = data.slice(payload_start, payload_end)
		cursor = payload_end
		if chunk_size % 2 != 0:
			cursor += 1
	if pcm.is_empty() or channels == 0 or sample_rate == 0 or bits != 16:
		return {"ok": false}
	if pcm.size() % (channels * 2) != 0:
		return {"ok": false}
	return {
		"ok": true,
		"channels": channels,
		"sample_rate": sample_rate,
		"bits": bits,
		"pcm": pcm,
	}


static func _u16(data: PackedByteArray, offset: int) -> int:
	return int(data[offset]) | (int(data[offset + 1]) << 8)


static func _u32(data: PackedByteArray, offset: int) -> int:
	return (
		int(data[offset])
		| (int(data[offset + 1]) << 8)
		| (int(data[offset + 2]) << 16)
		| (int(data[offset + 3]) << 24)
	)
