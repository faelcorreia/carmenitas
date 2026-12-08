extends Control

## App shell: renders the 320x200 SubViewport through a TextureRect, scaling
## only by whole numbers and centering the result in the window. Reacts to
## desktop resizes and mobile viewports (including rotation) via size_changed.

const ScreenScalerScript = preload("res://src/app/screen_scaler.gd")
const AppPathsScript = preload("res://src/app/app_paths.gd")
const ResourcePackScript = preload("res://src/assets/resource_pack.gd")
const BASE_SIZE: Vector2i = Vector2i(320, 200)

@onready var _game_viewport: SubViewport = %GameViewport
@onready var _screen_texture: TextureRect = %ScreenTexture
@onready var _placeholder: Control = %PlaceholderScreen
@onready var _game_screen: Control = %GameScreen

var _pack: ResourcePackScript = null
var _game_active: bool = false


func _ready() -> void:
	_screen_texture.texture = _game_viewport.get_texture()
	_screen_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	_load_game()


func _load_game() -> void:
	var pack_path: String = AppPathsScript.pack_path(AppPathsScript.VERSION_1986)
	if pack_path.is_empty() or not ResourcePackScript.pack_exists(pack_path):
		_game_screen.visible = false
		return
	_pack = ResourcePackScript.new()
	if not _pack.load_pack(pack_path):
		_game_screen.visible = false
		for message: String in _pack.errors:
			push_warning("pacote de recursos: %s" % message)
		return
	var setup_ok: bool = bool(_game_screen.call("setup", _pack))
	if not setup_ok:
		push_warning("fluxo F5 indisponível: pacote sem dados de programa")
	_game_active = setup_ok
	_game_screen.visible = setup_ok
	_placeholder.visible = not setup_ok


## Reinicia o fluxo com um seed fixo. Usado por testes e pelo snapshot.
## O modo padrão é clássico para não depender da configuração persistida.
func start_game(seed_value: int, mode: String = "classic") -> bool:
	if _pack == null:
		return false
	var started: bool = bool(_game_screen.call("start_with_seed", seed_value, mode))
	_game_active = started
	_game_screen.visible = started
	_placeholder.visible = not started
	return started


func _apply_layout() -> void:
	apply_layout_for(Vector2i(get_viewport_rect().size))


## Pure layout step, also used by the mobile-viewport smoke test.
func apply_layout_for(window_size: Vector2i) -> void:
	var fit: Rect2 = ScreenScalerScript.fit_rect(window_size, BASE_SIZE)
	_screen_texture.position = fit.position
	_screen_texture.size = fit.size


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo:
			_trigger_from_keyboard(key_event)
	elif event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
		if touch_event.pressed:
			_trigger_from_pointer(touch_event.position, true)
	elif event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_trigger_from_pointer(mouse_event.position, false)


## Shared entry point for keyboard and touch. Tests call it directly.
func handle_placeholder_action(action: StringName) -> void:
	_placeholder.trigger(action)


func _trigger_from_keyboard(event: InputEventKey) -> void:
	var keycode: int = int(event.keycode)
	if keycode == KEY_NONE:
		keycode = int(event.physical_keycode)
	handle_placeholder_action(StringName("key:%d" % keycode))
	if _game_active:
		_game_screen.call("handle_key", event)


## Converte a posição de ponteiro (mouse ou toque real) da janela para a tela
## 320x200 e encaminha ao jogo, informando se a origem é um toque real.
func _trigger_from_pointer(screen_position: Vector2, is_real_touch: bool) -> void:
	var screen_rect: Rect2 = _screen_texture.get_global_rect()
	if not screen_rect.has_point(screen_position):
		return
	handle_placeholder_action(&"touch")
	if not _game_active:
		return
	var local: Vector2 = (screen_position - screen_rect.position) * Vector2(
		float(BASE_SIZE.x) / screen_rect.size.x,
		float(BASE_SIZE.y) / screen_rect.size.y
	)
	_game_screen.call("handle_touch", local, is_real_touch)
