extends "res://scripts/main.gd"
## Arena boss fight. Mewarisi main.gd (tombol input + HUD player + menu pause),
## lalu menambah HUD boss dan alur menang -> kembali ke menu utama.

const BossHUD := preload("res://scripts/boss_hud.gd")
const MAIN_MENU := "res://main_menu.tscn"

@export var return_delay := 6.0     ## detik (waktu nyata) setelah menang sebelum kembali ke menu

var _hud: CanvasLayer


func _ready() -> void:
	super._ready()
	var boss := get_node_or_null("Boss")
	if boss == null:
		push_warning("[Challenge] node Boss tidak ada")
		return
	_hud = BossHUD.new()
	add_child(_hud)
	_hud.bind(boss)
	boss.connect("defeated", _on_boss_defeated)


func _on_boss_defeated() -> void:
	_hud.show_victory()
	# timer waktu nyata supaya tetap jalan walau slow-mo sedang aktif
	get_tree().create_timer(return_delay, true, false, true).timeout.connect(_back_to_menu)


func _back_to_menu() -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MAIN_MENU)
