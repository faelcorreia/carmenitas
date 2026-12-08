extends Node

## Global hotkeys that work on every screen, before the game consumes input.
##
## F11 and Alt+Enter toggle fullscreen, Ctrl+Q quits, F10 returns to the boot
## menu and Esc exits the game while the menu is active. The key mapping is a
## pure function so it can be tested without a window; the node only applies
## the action to the running tree.

const MENU_SCENE: String = "res://src/app/boot_menu.tscn"
const MENU_GROUP: StringName = &"boot_menu"

const ACTION_NONE: StringName = &""
const ACTION_TOGGLE_FULLSCREEN: StringName = &"toggle_fullscreen"
const ACTION_QUIT: StringName = &"quit"
const ACTION_BACK_TO_MENU: StringName = &"back_to_menu"
const ACTION_MENU_BACK: StringName = &"menu_back"


## Pure mapping from a keycode plus modifiers to a hotkey action. Returns
## `ACTION_NONE` when the key is not a global hotkey or when no action applies.
static func action_for_key(
	keycode: int, ctrl_pressed: bool, alt_pressed: bool, is_menu: bool
) -> StringName:
	if keycode == KEY_F11:
		return ACTION_TOGGLE_FULLSCREEN
	if alt_pressed and (keycode == KEY_ENTER or keycode == KEY_KP_ENTER):
		return ACTION_TOGGLE_FULLSCREEN
	if ctrl_pressed and keycode == KEY_Q:
		return ACTION_QUIT
	if keycode == KEY_F10:
		return ACTION_BACK_TO_MENU
	if is_menu and keycode == KEY_ESCAPE:
		return ACTION_MENU_BACK
	return ACTION_NONE


## Pure mapping for a full key event. Releases and key echo never trigger a
## hotkey, matching the usual press-to-act behavior.
static func action_for_event(event: InputEventKey, is_menu: bool) -> StringName:
	if not event.pressed or event.echo:
		return ACTION_NONE
	var keycode: int = int(event.keycode)
	if keycode == KEY_NONE:
		keycode = int(event.physical_keycode)
	return action_for_key(keycode, event.ctrl_pressed, event.alt_pressed, is_menu)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	var action: StringName = action_for_event(key_event, is_menu_active())
	if action == ACTION_NONE:
		return
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()
	_apply_action(action)


## True while the boot menu is the active screen. The menu adds itself to the
## `boot_menu` group on `_ready`.
func is_menu_active() -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	return tree.get_first_node_in_group(MENU_GROUP) != null


## Toggle between windowed and fullscreen. The state is queried from the display
## server, so nothing is persisted between runs.
func toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _apply_action(action: StringName) -> void:
	match action:
		ACTION_TOGGLE_FULLSCREEN:
			toggle_fullscreen()
		ACTION_QUIT, ACTION_MENU_BACK:
			get_tree().quit()
		ACTION_BACK_TO_MENU:
			if is_menu_active():
				return
			get_tree().change_scene_to_file(MENU_SCENE)
