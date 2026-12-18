extends CanvasLayer
## Menu pause: tekan ESC di dalam game untuk pause / lanjut.
## Tinggal dimuat dari main.gd (add_child), tidak perlu setup node di editor.

const MAIN_MENU_SCENE := "res://main_menu.tscn"
const SettingsMenu := preload("res://scripts/settings_menu.gd")

var _root: Control
var _settings  # CanvasLayer pengaturan kontrol (tombol "Setting")
var _was_captured := false


func _ready() -> void:
	# Node ini harus tetap jalan saat game di-pause (node lain otomatis berhenti).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	# Pengaturan kontrol: anak dari pause menu supaya ikut tampil di atasnya.
	# Saat panelnya terbuka, ESC di bawah sengaja diabaikan (lihat _input).
	_settings = SettingsMenu.new()
	add_child(_settings)
	_root.visible = false


func _input(event: InputEvent) -> void:
	# Menu setting terbuka? Biarkan settings_menu yang urus ESC (tutup/batal).
	if _settings != null and _settings.is_open():
		return
	# Pakai _input + set_input_as_handled supaya event ESC tidak sampai ke
	# player.gd (player.gd juga pakai ESC untuk lepas/tangkap mouse).
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if get_tree().paused:
			_resume()
		else:
			_pause()


func _pause() -> void:
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.visible = true


func _resume() -> void:
	get_tree().paused = false
	if _was_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_root.visible = false


func _on_resume_pressed() -> void:
	_resume()


func _on_settings_pressed() -> void:
	_settings.open()


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _build_ui() -> void:
	# Overlay gelap semi-transparan, dunia masih kelihatan samar di belakangnya.
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	box.add_child(title)

	box.add_child(_make_button("Lanjut", _on_resume_pressed))
	box.add_child(_make_button("Setting", _on_settings_pressed))
	box.add_child(_make_button("Ulangi", _on_restart_pressed))
	box.add_child(_make_button("Menu Utama", _on_menu_pressed))


func _make_button(text: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 44)
	b.pressed.connect(handler)
	return b
