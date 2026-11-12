extends RefCounted

## Loader do pacote gerado por `tools/build_resource_pack.py`.
##
## O pacote é opcional: o projeto funciona sem ele. Quando presente em
## `res://assets/generated/`, este loader lê e valida o `manifest.json`
## (formato, tamanhos e SHA-256 das saídas; hashes de origem quando os
## arquivos originais ainda estão acessíveis), carrega os índices JSON e
## expõe as imagens como `Texture2D`.
##
## Os PNGs são lidos como bytes e decodificados com `Image`, sem depender do
## pipeline de importação do editor — assim o carregamento funciona também em
## execução headless.

const FORMAT_ID: String = "carmen-sandiego-1986-resource-pack"
const FORMAT_VERSION: int = 1
const PROGRAM_FORMAT_ID: String = "carmen-sandiego-1986-program"
const PROGRAM_FORMAT_VERSION: int = 1
const PROGRAM_DATA_PATH: String = "data/program.json"
const DEFAULT_PACK_PATH: String = "res://assets/generated"

var pack_path: String = ""
var manifest: Dictionary = {}
var source_root: String = ""
var errors: PackedStringArray = PackedStringArray()
var warnings: PackedStringArray = PackedStringArray()

var _outputs: Dictionary = {}
var _counts: Dictionary = {}
var _cities_index: Dictionary = {}
var _resources_index: Dictionary = {}
var _program_data: Dictionary = {}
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
			+ "tools/build_resource_pack.py --source <diretório da versão 1986>"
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
		_error("manifest.json não é um pacote Carmen Sandiego 1986")
		return false
	if int(manifest.get("format_version", -1)) != FORMAT_VERSION:
		_error(
			"versão de formato não suportada: %s (esperado %d)"
			% [str(manifest.get("format_version", "?")), FORMAT_VERSION]
		)
		return false

	if not _validate_outputs():
		return false

	_validate_sources()

	var index_value: Variant = _read_json("data/index.json")
	if typeof(index_value) != TYPE_DICTIONARY:
		_error("data/index.json inválido")
		return false
	_cities_index = index_value as Dictionary

	var resources_value: Variant = _read_json("data/resources.json")
	if typeof(resources_value) != TYPE_DICTIONARY:
		_error("data/resources.json inválido")
		return false
	_resources_index = resources_value as Dictionary

	if _outputs.has(PROGRAM_DATA_PATH):
		var program_value: Variant = _read_json(PROGRAM_DATA_PATH)
		if typeof(program_value) != TYPE_DICTIONARY:
			_error("data/program.json inválido")
			return false
		var program: Dictionary = program_value as Dictionary
		if str(program.get("format", "")) != PROGRAM_FORMAT_ID:
			_error("data/program.json não é dados do programa 1986")
			return false
		if int(program.get("format_version", -1)) != PROGRAM_FORMAT_VERSION:
			_error("versão de data/program.json não suportada")
			return false
		_program_data = program
	else:
		warnings.append(
			"pacote sem data/program.json; telas do jogo indisponíveis "
			+ "(regenerar com CARMEN.EXE presente na origem)"
		)

	var counts_value: Variant = manifest.get("counts", null)
	if typeof(counts_value) != TYPE_DICTIONARY:
		_error("manifest.counts inválido")
		return false
	_counts = counts_value as Dictionary

	if get_cities().size() != int(_counts.get("cities", -1)):
		_error("contagem de cidades não confere com o manifest")
	if get_resources().size() != int(_counts.get("dat_images", -1)):
		_error("contagem de imagens de CARMEN.DAT não confere com o manifest")
	if _outputs.size() != int(_counts.get("outputs", -1)):
		_error("contagem de saídas não confere com o manifest")

	return errors.is_empty()


func get_counts() -> Dictionary:
	return _counts


func count_outputs() -> int:
	return _outputs.size()


func get_cities() -> Array:
	return _array_field(_cities_index, "cities")


func get_resources() -> Array:
	return _array_field(_resources_index, "images")


func get_aliases() -> Array:
	return _array_field(_resources_index, "aliases")


func has_program_data() -> bool:
	return not _program_data.is_empty()


## Dados extraídos de `CARMEN.EXE` (fonte, textos e tabelas). O dicionário é
## vazio quando o pacote foi gerado sem o executável original.
func load_program_data() -> Dictionary:
	return _program_data


func get_program_strings() -> Dictionary:
	return _dictionary_field(_program_data, "strings")


func get_program_font() -> Dictionary:
	return _dictionary_field(_program_data, "font")


func get_program_suspects() -> Array:
	return _array_field(_program_data, "suspects")


func get_program_ranks() -> Array:
	return _array_field(_program_data, "ranks")


func get_warrant_labels() -> Array:
	return _array_field(_program_data, "warrant_labels")


func get_warrant_options() -> Array:
	return _array_field(_program_data, "warrant_options")


## Tabelas de pistas do loop de caso (locais, papéis, frases e atributos).
func get_clue_tables() -> Dictionary:
	return _dictionary_field(_program_data, "clue_tables")


func get_movement_budget() -> Array:
	return _array_field(_program_data, "movement_budget")


func find_city(stem: String) -> Dictionary:
	var wanted: String = stem.to_lower()
	for city_value: Variant in get_cities():
		if typeof(city_value) != TYPE_DICTIONARY:
			continue
		var city: Dictionary = city_value as Dictionary
		if str(city.get("stem", "")).to_lower() == wanted:
			return city
	return {}


func find_resource(resource_id: int) -> Dictionary:
	var image: Dictionary = _find_image(resource_id)
	if not image.is_empty():
		return image
	for alias_value: Variant in get_aliases():
		if typeof(alias_value) != TYPE_DICTIONARY:
			continue
		var alias: Dictionary = alias_value as Dictionary
		if int(alias.get("id", -1)) == resource_id:
			return _find_image(int(alias.get("alias_of", -1)))
	return {}


func load_city_data(stem: String) -> Dictionary:
	var city: Dictionary = find_city(stem)
	if city.is_empty():
		_error("cidade não encontrada no índice: %s" % stem)
		return {}
	var rel: String = str(city.get("data", ""))
	if not _is_safe_rel_path(rel):
		_error("caminho de dados inválido para a cidade %s" % stem)
		return {}
	var value: Variant = _read_json(rel)
	if typeof(value) != TYPE_DICTIONARY:
		_error("JSON inválido para a cidade %s" % stem)
		return {}
	return value as Dictionary


func load_city_texture(stem: String) -> Texture2D:
	var city: Dictionary = find_city(stem)
	if city.is_empty():
		_error("cidade não encontrada no índice: %s" % stem)
		return null
	return _load_texture(str(city.get("png", "")))


func load_resource_texture(resource_id: int) -> Texture2D:
	var resource: Dictionary = find_resource(resource_id)
	if resource.is_empty():
		_error("recurso não encontrado no índice: %d" % resource_id)
		return null
	return _load_texture(str(resource.get("png", "")))


func load_all_textures() -> Dictionary:
	var city_count: int = 0
	var resource_count: int = 0
	var failed: int = 0

	for city_value: Variant in get_cities():
		if typeof(city_value) != TYPE_DICTIONARY:
			failed += 1
			continue
		var city: Dictionary = city_value as Dictionary
		if load_city_texture(str(city.get("stem", ""))) == null:
			failed += 1
		else:
			city_count += 1

	for image_value: Variant in get_resources():
		if typeof(image_value) != TYPE_DICTIONARY:
			failed += 1
			continue
		var image: Dictionary = image_value as Dictionary
		if load_resource_texture(int(image.get("id", -1))) == null:
			failed += 1
		else:
			resource_count += 1

	return {"cities": city_count, "resources": resource_count, "failed": failed}


func _reset_state() -> void:
	pack_path = ""
	manifest = {}
	source_root = ""
	errors = PackedStringArray()
	warnings = PackedStringArray()
	_outputs = {}
	_counts = {}
	_cities_index = {}
	_resources_index = {}
	_program_data = {}
	_texture_cache = {}


func _error(message: String) -> void:
	errors.append(message)


func _validate_outputs() -> bool:
	var outputs_value: Variant = manifest.get("outputs", null)
	if typeof(outputs_value) != TYPE_ARRAY:
		_error("manifest.json sem a lista 'outputs'")
		return false
	var outputs_array: Array = outputs_value as Array
	if outputs_array.is_empty():
		_error("manifest.json não lista nenhuma saída")
		return false

	for output_value: Variant in outputs_array:
		if typeof(output_value) != TYPE_DICTIONARY:
			_error("entrada inválida em manifest.outputs")
			continue
		var output: Dictionary = output_value as Dictionary
		var rel: String = str(output.get("path", ""))
		if not _is_safe_rel_path(rel):
			_error("caminho de saída inválido no manifest: %s" % rel)
			continue
		if _outputs.has(rel):
			_error("caminho de saída duplicado no manifest: %s" % rel)
			continue
		var full: String = pack_path.path_join(rel)
		if not FileAccess.file_exists(full):
			_error("saída listada no manifest não existe: %s" % rel)
			continue
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(full)
		var expected_size: int = int(output.get("size", -1))
		if bytes.size() != expected_size:
			_error(
				"tamanho não confere em %s (%d != %d)"
				% [rel, bytes.size(), expected_size]
			)
			continue
		var expected_sha: String = str(output.get("sha256", "")).to_lower()
		if expected_sha != _sha256(bytes):
			_error("SHA-256 não confere em %s" % rel)
			continue
		_outputs[rel] = true

	return errors.is_empty()


func _validate_sources() -> void:
	var source_value: Variant = manifest.get("source", null)
	if typeof(source_value) != TYPE_DICTIONARY:
		warnings.append("manifest.json sem bloco 'source'; hashes de origem não verificados")
		return
	var source: Dictionary = source_value as Dictionary
	source_root = str(source.get("root", ""))
	if source_root.is_empty():
		warnings.append("manifest.json sem 'source.root'; hashes de origem não verificados")
		return

	var files_value: Variant = source.get("files", null)
	if typeof(files_value) != TYPE_ARRAY:
		warnings.append("manifest.json sem 'source.files'; hashes de origem não verificados")
		return

	for file_value: Variant in files_value as Array:
		if typeof(file_value) != TYPE_DICTIONARY:
			warnings.append("entrada inválida em manifest.source.files")
			continue
		var file: Dictionary = file_value as Dictionary
		var name: String = str(file.get("name", ""))
		if not _is_safe_rel_path(name):
			warnings.append("nome de arquivo de origem inválido: %s" % name)
			continue
		var full: String = source_root.path_join(name)
		if not FileAccess.file_exists(full):
			warnings.append("origem ausente, hash não verificado: %s" % full)
			continue
		var actual_sha: String = _sha256(FileAccess.get_file_as_bytes(full))
		if actual_sha != str(file.get("sha256", "")).to_lower():
			_error("SHA-256 de origem não confere: %s" % full)


func _read_json(rel_path: String) -> Variant:
	if not _is_safe_rel_path(rel_path):
		_error("caminho de JSON inválido: %s" % rel_path)
		return null
	if not _outputs.has(rel_path):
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
	if not _outputs.has(rel_path):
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


func _find_image(resource_id: int) -> Dictionary:
	for image_value: Variant in get_resources():
		if typeof(image_value) != TYPE_DICTIONARY:
			continue
		var image: Dictionary = image_value as Dictionary
		if int(image.get("id", -1)) == resource_id:
			return image
	return {}


func _array_field(container: Dictionary, field: String) -> Array:
	var value: Variant = container.get(field, null)
	if typeof(value) != TYPE_ARRAY:
		return []
	return value as Array


func _dictionary_field(container: Dictionary, field: String) -> Dictionary:
	var value: Variant = container.get(field, null)
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return value as Dictionary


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
