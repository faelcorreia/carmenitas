extends Control

## Standalone app shell for the Enhanced 1990 slice. It mirrors `main.gd` but
## loads `ResourcePack1990` and the new `GameScreen1990`. The boot menu starts
## it from `boot_menu.tscn`; the 1986 scene remains `main.tscn`.

const ScreenScalerScript = preload("res://src/app/screen_scaler.gd")
const AppPathsScript = preload("res://src/app/app_paths.gd")
const ResourcePack1990Script = preload("res://src/assets/resource_pack_1990.gd")
const SoundBoardScript = preload("res://src/app/sound_board.gd")
const BASE_SIZE: Vector2i = Vector2i(320, 200)
const MENU_SCENE: String = "res://src/app/boot_menu.tscn"

@onready var _game_viewport: SubViewport = %GameViewport
@onready var _screen_texture: TextureRect = %ScreenTexture
@onready var _placeholder: Control = %PlaceholderScreen
@onready var _game_screen: Control = %GameScreen

var _pack: ResourcePack1990Script = null
var _sound: SoundBoardScript = null
var _game_active: bool = false


func _ready() -> void:
	_screen_texture.texture = _game_viewport.get_texture()
	_screen_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()
	_load_game()


func _load_game() -> void:
	var pack_path: String = AppPathsScript.pack_path(AppPathsScript.VERSION_1990)
	if pack_path.is_empty() or not ResourcePack1990Script.pack_exists(pack_path):
		_game_screen.visible = false
		return
	_pack = ResourcePack1990Script.new()
	if not _pack.load_pack(pack_path):
		_game_screen.visible = false
		for message: String in _pack.errors:
			push_warning("pacote 1990: %s" % message)
		return
	var setup_ok: bool = bool(_game_screen.call("setup", _pack))
	if setup_ok:
		# O `setup()` abre no título (contrato dos testes); a entrada normal do
		# app passa pelo splash/ intro, que qualquer tecla/clique pula.
		_game_screen.call("start_intro")
		_attach_sound_board()
	_game_active = setup_ok
	_game_screen.visible = setup_ok
	_placeholder.visible = not setup_ok


## O `SoundBoard` 1990 é criado aqui, como no `game_screen.gd` do 1986: o shell
## da cena não instancia áudio (testes/snapshots ficam mudos). Sem o pack de
## áudio, o board fica vazio e o menu Options só alterna o flag visual.
func _attach_sound_board() -> void:
	if _sound == null:
		_sound = SoundBoardScript.new()
		_sound.name = "SoundBoard"
		add_child(_sound)
		if not _sound.setup_1990():
			push_warning(
				"audio 1990 indisponivel (%s); Options segue sem reprodução"
				% ", ".join(_sound.get_pack_errors())
			)
	_game_screen.call("set_sound_board", _sound)


func _apply_layout() -> void:
	apply_layout_for(Vector2i(get_viewport_rect().size))


func apply_layout_for(window_size: Vector2i) -> void:
	var fit: Rect2 = ScreenScalerScript.fit_rect(window_size, BASE_SIZE)
	_screen_texture.position = fit.position
	_screen_texture.size = fit.size


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and _game_active:
			_game_screen.call("handle_key", key_event)
			_consume_quit_request()
	elif event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
		if touch_event.pressed:
			_forward_pointer(touch_event.position, true)
	elif event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_forward_pointer(mouse_event.position, false)


## Game > Quit: o original volta ao DOS; no app o equivalente é o menu inicial
## (a política de navegação do port). A cena 1990 pede a troca com um flag e o
## app, dono da cena, executa a troca.
func _consume_quit_request() -> void:
	if bool(_game_screen.call("consume_quit_request")):
		get_tree().change_scene_to_file(MENU_SCENE)


func _forward_pointer(screen_position: Vector2, is_real_touch: bool) -> void:
	if not _game_active:
		return
	var screen_rect: Rect2 = _screen_texture.get_global_rect()
	if not screen_rect.has_point(screen_position):
		return
	var local: Vector2 = (screen_position - screen_rect.position) * Vector2(
		float(BASE_SIZE.x) / screen_rect.size.x,
		float(BASE_SIZE.y) / screen_rect.size.y
	)
	_game_screen.call("handle_touch", local, is_real_touch)
	_consume_quit_request()
