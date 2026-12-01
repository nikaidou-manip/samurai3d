extends Node3D
## Scene dunia ada di main.tscn (edit lewat editor).
## Script ini mendaftarkan tombol input dan memasang HUD + menu pause otomatis,
## jadi tidak perlu setup node tambahan di editor.

const PauseMenu := preload("res://scripts/pause_menu.gd")
const HUD_SCENE_PATH := "res://hud.tscn"


func _ready() -> void:
	_key("move_forward", KEY_W)
	_key("move_back", KEY_S)
	_key("move_left", KEY_A)
	_key("move_right", KEY_D)
	_key("run", KEY_SHIFT)
	_key("jump", KEY_SPACE)
	_key("dash", KEY_CTRL)
	_key("dash", KEY_Q)
	_key("block", KEY_F)
	_key("skill", KEY_E)
	_mouse("attack", MOUSE_BUTTON_LEFT)
	_mouse("block", MOUSE_BUTTON_RIGHT)

	# Pasang HUD dari hud.tscn. File harus ada di folder paling luar project
	# (res://hud.tscn, sejajar main.tscn). Kalau path-nya beda, ubah HUD_SCENE_PATH.
	var hud_scene: PackedScene = load(HUD_SCENE_PATH)
	if hud_scene:
		add_child(hud_scene.instantiate())
	else:
		push_error("HUD tidak terpasang: %s tidak ketemu. Taruh hud.tscn di folder utama project (sejajar main.tscn) atau ubah HUD_SCENE_PATH di main.gd." % HUD_SCENE_PATH)

	# Pasang menu pause (pemicunya tombol ESC).
	add_child(PauseMenu.new())


func _key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var e := InputEventKey.new()
	e.physical_keycode = keycode
	InputMap.action_add_event(action, e)


func _mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var e := InputEventMouseButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)
