extends Control

## DOS-style boot menu for Carmenitas.
##
## The menu is the project's main scene. It lists the three game versions on a
## black 320x200 screen drawn in code: the title and selection accents are red
## and the body text is light. Only versions with a data pack are enabled; 1992
## stays disabled until a faithful mode exists. Without any pack the screen
## explains how to place the external `data/` folder.

const AppPathsScript = preload("res://src/app/app_paths.gd")
const DosFontScript = preload("res://src/app/dos_font.gd")
const ScreenScalerScript = preload("res://src/app/screen_scaler.gd")

const BASE_SIZE: Vector2i = Vector2i(320, 200)
const MENU_GROUP: StringName = &"boot_menu"

const SCENE_1986: String = "res://src/app/main.tscn"
const SCENE_1990: String = "res://src/app/main_1990.tscn"

const VERSION_1986: String = "1986"
const VERSION_1990: String = "1990"
const VERSION_1992: String = "1992"

const TITLE_TEXT: String = "CARMENITAS"
const SUBTITLE_TEXT: String = "ESCOLHA A VERSAO"
const INSTRUCTION_LINE_1: String = "SEM DADOS: COLOQUE A PASTA"
const INSTRUCTION_LINE_2: String = "data/ AO LADO DO EXECUTAVEL"
const HOTKEY_LINE_1: String = "F11/ALT+ENTER TELA CHEIA   CTRL+Q SAIR"
const HOTKEY_LINE_2_PREFIX: String = "F10 MENU  ESC SAIR  ENTER ESCOLHER  "
const HOTKEY_LINE_2_DIRECT: String = "1 2 3"

const TITLE_Y: int = 26
const SUBTITLE_Y: int = 48
const MENU_TOP: int = 78
const MENU_STEP: int = 20
const INSTRUCTION_Y: int = 140
const HOTKEY_LINE_1_Y: int = 164
const HOTKEY_LINE_2_Y: int = 176
const MARKER_OFFSET: int = 12

const BACKGROUND: Color = Color(0.0, 0.0, 0.0, 1.0)
const TITLE_COLOR: Color = Color(0.85, 0.08, 0.08, 1.0)
const ACCENT_COLOR: Color = Color(0.95, 0.2, 0.12, 1.0)
const TEXT_COLOR: Color = Color(0.78, 0.78, 0.78, 1.0)
const DIM_COLOR: Color = Color(0.38, 0.38, 0.38, 1.0)

var selected_index: int = 0

var _entries: Array[Dictionary] = []
var _availability_injected: bool = false


func _init() -> void:
	_entries.append({
		"version": VERSION_1986,
		"label": "1986 CLASSIC",
		"scene": SCENE_1986,
		"enabled": false,
	})
	_entries.append({
		"version": VERSION_1990,
		"label": "1990 ENHANCED",
		"scene": SCENE_1990,
		"enabled": false,
	})
	_entries.append({
		"version": VERSION_1992,
		"label": "1992 DELUXE",
		"scene": "",
		"enabled": false,
	})


func _ready() -> void:
	add_to_group(MENU_GROUP)
	if not _availability_injected:
		set_pack_availability(_compute_availability())
	resized.connect(_on_resized)
	queue_redraw()


## Injects the pack availability instead of reading the disk. Tests use this to
## exercise the menu without touching real packs.
func set_pack_availability(values: Dictionary) -> void:
	_availability_injected = true
	_apply_availability(values)


func has_any_pack() -> bool:
	return entry_enabled(0) or entry_enabled(1)


func entry_count() -> int:
	return _entries.size()


func entry_version(index: int) -> String:
	if index < 0 or index >= _entries.size():
		return ""
	return str(_entries[index].get("version", ""))


func entry_enabled(index: int) -> bool:
	if index < 0 or index >= _entries.size():
		return false
	return bool(_entries[index].get("enabled", false))


func entry_scene(index: int) -> String:
	if index < 0 or index >= _entries.size():
		return ""
	return str(_entries[index].get("scene", ""))


func selected_version() -> String:
	return entry_version(selected_index)


## Instruction lines shown at the bottom of the menu. The hotkeys are only
## advertised here, never as an overlay over the running game.
func hotkey_instructions() -> PackedStringArray:
	return PackedStringArray([
		HOTKEY_LINE_1,
		HOTKEY_LINE_2_PREFIX + HOTKEY_LINE_2_DIRECT,
	])


## Moves the selection by one or more entries, skipping disabled versions and
## wrapping around. It is a no-op when no version is enabled.
func move_selection(direction: int) -> void:
	if direction == 0 or _entries.is_empty():
		return
	var count: int = _entries.size()
	var index: int = selected_index
	for _step: int in range(count):
		index = posmod(index + direction, count)
		if entry_enabled(index):
			selected_index = index
			_refresh()
			return


## Selects an entry by its menu index and returns the scene to load, or an
## empty string when the entry is disabled or out of range.
func choose_index(index: int) -> String:
	if index < 0 or index >= _entries.size():
		return ""
	if not entry_enabled(index):
		return ""
	selected_index = index
	_refresh()
	return entry_scene(index)


## Confirms the current selection and returns the scene to load.
func confirm() -> String:
	return choose_index(selected_index)


## Handles menu navigation keys. Returns true when the key was consumed.
## Confirm keys and the 1/2/3 shortcuts are handled by `_input`, which starts
## the scene; this function stays callable without a scene tree.
func handle_key_event(event: InputEventKey) -> bool:
	if not event.pressed or event.echo:
		return false
	if event.ctrl_pressed or event.alt_pressed:
		return false
	var keycode: int = _keycode(event)
	match keycode:
		KEY_UP, KEY_W:
			move_selection(-1)
			return true
		KEY_DOWN, KEY_S:
			move_selection(1)
			return true
	return false


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.ctrl_pressed or key_event.alt_pressed:
		return
	var scene_path: String = ""
	match _keycode(key_event):
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			scene_path = confirm()
		KEY_1:
			scene_path = choose_index(0)
		KEY_2:
			scene_path = choose_index(1)
		KEY_3:
			scene_path = choose_index(2)
		_:
			if handle_key_event(key_event):
				get_viewport().set_input_as_handled()
			return
	get_viewport().set_input_as_handled()
	if not scene_path.is_empty():
		get_tree().change_scene_to_file(scene_path)


func _draw() -> void:
	var window_size: Vector2i = Vector2i(get_viewport_rect().size)
	var window_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(window_size))
	draw_rect(window_rect, BACKGROUND)
	var fit: Rect2 = ScreenScalerScript.fit_rect(window_size, BASE_SIZE)
	var scale: int = int(fit.size.x / float(BASE_SIZE.x))
	if scale < 1:
		scale = 1
	var origin: Vector2 = fit.position

	_draw_border(origin, fit.size, scale)
	_draw_text_centered(TITLE_TEXT, TITLE_Y, TITLE_COLOR, scale, origin)
	_draw_text_centered(SUBTITLE_TEXT, SUBTITLE_Y, TEXT_COLOR, scale, origin)

	for index: int in range(_entries.size()):
		var entry: Dictionary = _entries[index]
		var row_y: int = MENU_TOP + index * MENU_STEP
		var selected: bool = index == selected_index
		var enabled: bool = bool(entry.get("enabled", false))
		var color: Color = DIM_COLOR
		if enabled:
			color = ACCENT_COLOR if selected else TEXT_COLOR
		var label: String = str(entry.get("label", ""))
		if str(entry.get("version", "")) == VERSION_1992:
			label += " - EM DESENVOLVIMENTO"
		var text_width: int = DosFontScript.measure_text(label)
		var text_x: int = floori((BASE_SIZE.x - text_width) / 2.0)
		if selected:
			_draw_text(">", text_x - MARKER_OFFSET, row_y, ACCENT_COLOR, scale, origin)
		_draw_text(label, text_x, row_y, color, scale, origin)

	if not has_any_pack():
		_draw_text_centered(INSTRUCTION_LINE_1, INSTRUCTION_Y, TEXT_COLOR, scale, origin)
		_draw_text_centered(INSTRUCTION_LINE_2, INSTRUCTION_Y + 12, TEXT_COLOR, scale, origin)

	_draw_hotkey_block(scale, origin)


func _apply_availability(values: Dictionary) -> void:
	for index: int in range(_entries.size()):
		var version: String = entry_version(index)
		var enabled: bool = bool(values.get(version, false))
		if version == VERSION_1992:
			enabled = false
		_entries[index]["enabled"] = enabled
	if not entry_enabled(selected_index):
		var first: int = _first_enabled_index()
		selected_index = first if first >= 0 else 0
	_refresh()


func _first_enabled_index() -> int:
	for index: int in range(_entries.size()):
		if entry_enabled(index):
			return index
	return -1


func _compute_availability() -> Dictionary:
	return {
		VERSION_1986: AppPathsScript.pack_exists(VERSION_1986),
		VERSION_1990: AppPathsScript.pack_exists(VERSION_1990),
		VERSION_1992: false,
	}


func _refresh() -> void:
	if is_inside_tree():
		queue_redraw()


func _on_resized() -> void:
	queue_redraw()


static func _keycode(event: InputEventKey) -> int:
	var keycode: int = int(event.keycode)
	if keycode == KEY_NONE:
		keycode = int(event.physical_keycode)
	return keycode


func _draw_border(origin: Vector2, size: Vector2, scale: int) -> void:
	var inset: float = float(2 * scale)
	var border_rect: Rect2 = Rect2(origin + Vector2(inset, inset), size - Vector2(inset * 2.0, inset * 2.0))
	draw_rect(border_rect, TITLE_COLOR, false, float(scale))


## Bottom instruction block. The direct 1/2/3 shortcut is accented so it reads
## as a selectable hint without becoming an in-game overlay.
func _draw_hotkey_block(scale: int, origin: Vector2) -> void:
	_draw_text_centered(HOTKEY_LINE_1, HOTKEY_LINE_1_Y, TEXT_COLOR, scale, origin)
	var line_text: String = HOTKEY_LINE_2_PREFIX + HOTKEY_LINE_2_DIRECT
	var line_width: int = DosFontScript.measure_text(line_text)
	var line_x: int = floori((BASE_SIZE.x - line_width) / 2.0)
	_draw_text(HOTKEY_LINE_2_PREFIX, line_x, HOTKEY_LINE_2_Y, TEXT_COLOR, scale, origin)
	var accent_x: int = line_x + HOTKEY_LINE_2_PREFIX.length() * (
		DosFontScript.WIDTH + DosFontScript.SPACING
	)
	_draw_text(HOTKEY_LINE_2_DIRECT, accent_x, HOTKEY_LINE_2_Y, ACCENT_COLOR, scale, origin)


func _draw_text_centered(
	text: String, y: int, color: Color, scale: int, origin: Vector2
) -> void:
	var text_width: int = DosFontScript.measure_text(text)
	var x: int = floori((BASE_SIZE.x - text_width) / 2.0)
	_draw_text(text, x, y, color, scale, origin)


func _draw_text(
	text: String, start_x: int, start_y: int, color: Color, scale: int, origin: Vector2
) -> void:
	var cursor: int = start_x
	for index: int in range(text.length()):
		var character: String = text.substr(index, 1)
		var rows: PackedByteArray = DosFontScript.cells_for(character)
		for row: int in range(DosFontScript.HEIGHT):
			var bits: int = int(rows[row]) if row < rows.size() else 0
			for col: int in range(DosFontScript.WIDTH):
				if (bits & (1 << (DosFontScript.WIDTH - 1 - col))) == 0:
					continue
				var pixel: Vector2 = origin + Vector2(
					float((cursor + col) * scale), float((start_y + row) * scale)
				)
				draw_rect(Rect2(pixel, Vector2(float(scale), float(scale))), color)
		cursor += DosFontScript.WIDTH + DosFontScript.SPACING
