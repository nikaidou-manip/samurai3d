extends CanvasLayer
## HUD pakai scene (hud.tscn): layout, warna, ukuran, ikon, gambar semua diatur
## di editor lewat node — script ini hanya mengisi nilai (HP, cooldown, hit).
##
## Node diambil pakai %NamaUnik. Caranya: klik kanan node di scene dock ->
## "Access as Unique Name", lalu di script panggil dengan %NamaNode.
## Keuntungannya: kalau node dipindah/di-rename, script tidak rusak
## (beda dengan get_node("TopLeft/HPBar") yang pakai path).

@onready var _hp_label: Label = %HPLabel
@onready var _hp_bar: ProgressBar = %HPBar
@onready var _dash_bar: ProgressBar = %DashBar
@onready var _skill_bar: ProgressBar = %SkillBar
@onready var _info: Label = %InfoLabel

var player  # dicari otomatis lewat group "player"

var _hits := 0
var _hit_timer := 0.0


func _ready() -> void:
	# Validasi: script ini butuh node dari hud.tscn. Kalau HUD di main.tscn masih
	# node CanvasLayer kosong (versi lama) atau node belum di-set "Access as
	# Unique Name", %NamaNode di bawah tidak ketemu dan bernilai null.
	if _hp_label == null or _hp_bar == null or _dash_bar == null or _skill_bar == null or _info == null:
		push_error("""HUD: node scene tidak ketemu (%HPLabel / %HPBar / %DashBar / %SkillBar / %InfoLabel).
Pastikan node HUD di main.tscn adalah instance hud.tscn (punya anak TopLeft dan HelpLabel),
bukan CanvasLayer kosong, dan tiap node penting sudah klik kanan -> Access as Unique Name.""")
		return  # berhenti di sini supaya tidak muncul error null berulang tiap frame
	player = get_tree().get_first_node_in_group("player")
	if player:
		player.hp_changed.connect(_on_hp_changed)
		player.hit_landed.connect(_on_hit)
		_on_hp_changed(player.hp, player.max_hp)


func _on_hp_changed(hp: int, max_hp: int) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_label.text = "HP %d / %d" % [hp, max_hp]


func _on_hit() -> void:
	_hits += 1
	_hit_timer = 2.0


func _process(delta: float) -> void:
	if player == null:
		return
	_dash_bar.max_value = player.dash_cooldown
	_dash_bar.value = player.dash_cooldown - player.dash_cd
	_skill_bar.max_value = player.skill_cooldown
	_skill_bar.value = player.skill_cooldown - player.skill_cd
	_hit_timer -= delta
	if _hit_timer <= 0.0:
		_hits = 0
	_info.text = ("Hit x%d" % _hits) if _hits > 0 else ""
