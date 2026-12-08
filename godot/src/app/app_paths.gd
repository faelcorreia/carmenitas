extends RefCounted

## Resolves where the generated data pack for each game version lives.
##
## The release is a single binary per platform and reads a `data/` folder next
## to the executable: `data/1986/`, `data/1990/` and `data/1992/`, each with a
## `manifest.json`. Development builds fall back to the `res://` packs the
## converters write under `godot/assets/`. The editor and the web export always
## use the bundled `res://` path because they have no writable folder beside a
## native executable.

const VERSION_1986: String = "1986"
const VERSION_1990: String = "1990"
const VERSION_1992: String = "1992"

const DATA_DIR: String = "data"
const MANIFEST_NAME: String = "manifest.json"

## Bundled development packs. Keys are the version identifiers used in the
## release layout; values are the `res://` paths the converters write by
## default.
const DEV_PACK_PATHS: Dictionary = {
	VERSION_1986: "res://assets/generated",
	VERSION_1990: "res://assets/generated-1990",
	VERSION_1992: "res://assets/generated-1992",
}


## The bundled `res://` pack path for a version, or an empty string when the
## version is unknown. This is the development fallback and the path used by
## the editor and the web export.
static func dev_pack_path(version: String) -> String:
	return str(DEV_PACK_PATHS.get(version, ""))


## The external pack path for a version, `<exe_dir>/data/<version>`, or an
## empty string when the version is unknown or the executable folder is not
## available.
static func external_pack_path(exe_dir: String, version: String) -> String:
	if not DEV_PACK_PATHS.has(version):
		return ""
	if exe_dir.is_empty():
		return ""
	return exe_dir.path_join(DATA_DIR).path_join(version)


## Pure resolution step: the external pack wins when it has a `manifest.json`;
## otherwise the bundled `res://` path is used. Editor and web builds skip the
## external lookup entirely and always return the bundled path.
static func pack_path_for(exe_dir: String, version: String, is_editor: bool) -> String:
	var fallback: String = dev_pack_path(version)
	if is_editor:
		return fallback
	var external: String = external_pack_path(exe_dir, version)
	if external.is_empty():
		return fallback
	if FileAccess.file_exists(external.path_join(MANIFEST_NAME)):
		return external
	return fallback


## True when the resolved pack for `version` has a readable `manifest.json`.
static func pack_exists_for(exe_dir: String, version: String, is_editor: bool) -> bool:
	var path: String = pack_path_for(exe_dir, version, is_editor)
	if path.is_empty():
		return false
	return FileAccess.file_exists(path.path_join(MANIFEST_NAME))


## True when the running build has no native executable folder to read from
## (editor or web). Those builds always use the bundled `res://` packs.
static func is_bundled_environment() -> bool:
	return OS.has_feature("editor") or OS.has_feature("web")


## Folder that contains the running executable, or an empty string in editor
## and web builds where the external lookup does not apply.
static func executable_directory() -> String:
	if is_bundled_environment():
		return ""
	var executable: String = OS.get_executable_path()
	if executable.is_empty():
		return ""
	return executable.get_base_dir()


## High-level helper used by the app: resolve the pack path for a version using
## the current environment.
static func pack_path(version: String) -> String:
	return pack_path_for(executable_directory(), version, is_bundled_environment())


## High-level helper used by the app: whether the current environment can load
## the pack for a version.
static func pack_exists(version: String) -> bool:
	return pack_exists_for(executable_directory(), version, is_bundled_environment())
