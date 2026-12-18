extends Node3D
## Scene dunia ada di main.tscn (edit lewat editor).
## Script ini mendaftarkan tombol input dan memasang HUD + menu pause otomatis,
## jadi tidak perlu setup node tambahan di editor.

const PauseMenu := preload("res://scripts/pause_menu.gd")
const Settings := preload("res://scripts/settings.gd")
const HUDScript := preload("res://scripts/hud.gd")
const HUD_SCENE_PATH := "res://hud.tscn"


func _ready() -> void:
	_key("move_forward", KEY_W)
	_key("move_back", KEY_S)
	_key("move_left", KEY_A)
	_key("move_right", KEY_D)
	_key("run", KEY_SHIFT)
	_key("jump", KEY_SPACE)
	_key("block", KEY_F)
	_key("skill", KEY_E)
	_mouse("attack", MOUSE_BUTTON_LEFT)
	_mouse("dash", MOUSE_BUTTON_RIGHT)

	# Terapkan binding yang tersimpan di user://settings.cfg (diisi dari menu
	# Setting) di atas default di atas. Tanpa file setting, default dipakai.
	Settings.load_bindings()

	# Pasang HUD: pakai hud.tscn kalau ada dan valid; kalau tidak (file hilang,
	# salah versi, atau tekstur potret kurang), hud.gd merakit sendiri semua
	# node-nya lewat kode — lihat scripts/hud.gd.
	var hud_scene: PackedScene = load(HUD_SCENE_PATH)
	if hud_scene and hud_scene.can_instantiate():
		add_child(hud_scene.instantiate())
	else:
		add_child(HUDScript.new())

	# Pasang menu pause (pemicunya tombol ESC). Di dalamnya sudah ada tombol
	# Setting -> pengaturan kontrol.
	add_child(PauseMenu.new())


func _key(action: String, keycode: Key) -> void:
	# Aksi sudah terdaftar (mis. dari binding tersimpan atau scene di-reload)?
	# Jangan ditimpa, biarkan pilihan user tetap dipakai.
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var e := InputEventKey.new()
	e.physical_keycode = keycode
	InputMap.action_add_event(action, e)


func _mouse(action: String, button: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var e := InputEventMouseButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)
