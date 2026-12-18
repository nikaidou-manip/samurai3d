extends Node2D

const SettingsMenu := preload("res://scripts/settings_menu.gd")

var _settings  # CanvasLayer pengaturan kontrol, dibuat di _ready


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_settings = SettingsMenu.new()
	add_child(_settings)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

# buat tombol start
func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://main.tscn")

# buat tombol challenge (arena boss fight)
func _on_challenge_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/challenge.tscn")

# buat tombol setting (pengaturan kontrol, tersimpan otomatis)
func _on_settings_pressed() -> void:
	_settings.open()

# buat tombol exit
func _on_exit_pressed() -> void:
	get_tree().quit()
