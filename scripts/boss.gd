extends CharacterBody3D
## Boss "Punisher" (model: Punisher - Tales of Arise, CC-BY-NC, lihat CREDITS.md).
##
## Alur pertarungan:
##   INTRO -> CHASE (jalan mendekat) -> ATTACK (satu jurus, ada telegraph garis merah
##   sebelum tiap pukulan) -> recovery (boss terbuka) -> CHASE -> ...
##   Poise habis (parry sempurna / banyak hit)  -> STAGGER (berlutut, damage +50%)
##   HP <= 50%                                  -> PHASE (mengaum, shockwave) -> fase 2
##   HP 0                                       -> DEAD (roboh) -> sinyal `defeated`
##
## Kompatibel dengan player.gd lewat grup "enemies": `dead`, `take_damage()`, `stagger()`,
## dan `hit_radius` (jarak ke TEPI badan, karena boss besar).
##
## Pemetaan animasi model (8 klip tanpa nama, dikenali lewat panjangnya):
##   1.92s idle | 2.02s jalan | 2.80s Fist Slam | 3.77s Leap Slam | 4.25s Sweep
##   5.67s Combo | 7.47s Barrage (fase 2) | 10.67s Rampage (fase 2)
## Waktu "t" di tabel ATTACKS = detik DI DALAM animasi (kecepatan 1x).

signal hp_changed(hp: int, max_hp: int)
signal poise_changed(poise: float, max_poise: float)
signal phase_changed(phase: int)
signal attack_started(attack_name: String)
signal broke_poise
signal defeated

enum S { INTRO, CHASE, ATTACK, STAGGER, PHASE, DEAD }

const BossFx := preload("res://scripts/boss_fx.gd")
const MODEL_PATH := "res://assets/boss/punisher/scene.gltf"
## Tulang tangan (3 per sisi) untuk menempatkan VFX tebasan tepat di kepalan.
const HAND_BONES := ["HAND_L_7", "HAND2_L_29", "HAND3_L_18", "HAND_R_42", "HAND2_R_66", "HAND3_R_55"]
const LIGHT_INDICATOR_PATH := "res://scenes/light_indicator.tscn"
const SHOCKWAVE_PATH := "res://scenes/shockwave.tscn"

## Tinggi tulang model asli pada pose idle (meter) -> dasar skala otomatis.
const MODEL_REF_HEIGHT := 1.40
## Pusat badan model (x, z) pada pose idle, supaya boss berpusat di origin node.
const MODEL_CENTER := Vector2(0.017, 0.10)
## Kecepatan telapak kaki saat animasi jalan (satuan model/detik) -> tanpa kaki "meluncur".
const WALK_UNITS_PER_SEC := 0.56
## Panjang klip (detik) untuk mengenali animasi.
const LEN_IDLE := 1.92
const LEN_WALK := 2.02
## Pose "berlutut" saat stagger = klip Leap Slam pada detik ini (lengan menapak tanah).
const KNEEL_LEN := 3.77
const KNEEL_AT := 1.75

## Tabel jurus. t / end / start = detik animasi; tele = detik NYATA telegraph.
## Waktu "t" diukur dari momen dampak asli tiap animasi (puncak kecepatan tangan, 60 Hz).
## shape: "cone" (reach, angle) | "circle" (reach). max_y: pemain yang melompat di atas
## ketinggian itu lolos dari serangan lingkaran. wave: ledakan shockwave visual.
## parry: true = KUNING (bisa parry & dodge) | false = MERAH (hanya dodge, block/parry ditembus).
## Serangan KOMBINASI (combo, barrage, rampage) semuanya KUNING supaya bisa di-parry beruntun (rantai parry).
## Serangan tunggal berat (leap_slam, sweep) MERAH.
## vfx: "slash" (tebasan dari tangan + garis angin, tilt = kemiringan) | "ring" (cincin angin di tanah).
const ATTACKS := {
	"fist_slam": {
		"label": "Fist Slam", "anim": 2.80, "speed": 1.0, "end": 2.3, "phase": 1, "weight": 3,
		"min_range": 0.0, "max_range": 7.5,
		"hits": [
			{"t": 0.96, "shape": "cone", "reach": 5.4, "angle": 65.0, "damage": 22, "knock": 10.0, "tele": 0.75, "shake": 0.7,
				"parry": true, "vfx": "slash", "tilt": -70.0},
		],
	},
	"leap_slam": {
		"label": "Leap Slam", "anim": 3.77, "speed": 1.0, "end": 3.3, "phase": 1, "weight": 3,
		"min_range": 6.0, "max_range": 18.0,
		"lunge": {"t0": 0.35, "t1": 1.12, "max_dist": 10.0, "stop_gap": 2.4},
		"hits": [
			{"t": 1.14, "shape": "circle", "reach": 5.6, "damage": 30, "knock": 14.0, "tele": 1.0, "wave": true, "max_y": 0.9, "shake": 1.0,
				"parry": false, "vfx": "ring"},
		],
	},
	"sweep": {
		"label": "Sweep", "anim": 4.25, "speed": 1.0, "end": 3.6, "phase": 1, "weight": 2,
		"min_range": 0.0, "max_range": 8.0,
		"hits": [
			{"t": 2.12, "shape": "cone", "reach": 6.2, "angle": 80.0, "damage": 24, "knock": 13.0, "tele": 0.9, "shake": 0.7,
				"parry": false, "vfx": "slash", "tilt": 6.0},
		],
	},
	"combo": {
		"label": "Claw Combo", "anim": 5.67, "speed": 1.0, "end": 5.6, "phase": 1, "weight": 2,
		"min_range": 0.0, "max_range": 7.0,
		"hits": [
			{"t": 1.26, "shape": "cone", "reach": 5.0, "angle": 60.0, "damage": 12, "knock": 7.0, "tele": 0.7,
				"parry": true, "vfx": "slash", "tilt": 28.0},
			{"t": 2.07, "shape": "cone", "reach": 5.0, "angle": 60.0, "damage": 12, "knock": 7.0, "tele": 0.55,
				"parry": true, "vfx": "slash", "tilt": -28.0},
			{"t": 3.32, "shape": "circle", "reach": 5.4, "damage": 16, "knock": 10.0, "tele": 0.7, "max_y": 0.9,
				"parry": true, "vfx": "ring"},
			{"t": 4.94, "shape": "cone", "reach": 5.4, "angle": 55.0, "damage": 22, "knock": 12.0, "tele": 0.8, "shake": 0.7,
				"parry": true, "vfx": "slash", "tilt": -62.0},
		],
	},
	"barrage": {
		"label": "Barrage", "anim": 7.47, "speed": 1.05, "start": 2.6, "end": 6.6, "phase": 2, "weight": 3,
		"min_range": 0.0, "max_range": 9.0,
		"hits": [
			{"t": 3.30, "shape": "cone", "reach": 5.8, "angle": 60.0, "damage": 16, "knock": 9.0, "tele": 0.55,
				"parry": true, "vfx": "slash", "tilt": 18.0},
			{"t": 4.32, "shape": "cone", "reach": 5.8, "angle": 60.0, "damage": 16, "knock": 9.0, "tele": 0.55,
				"parry": true, "vfx": "slash", "tilt": -18.0},
			{"t": 5.0, "shape": "circle", "reach": 6.2, "damage": 26, "knock": 14.0, "tele": 0.8, "wave": true, "max_y": 0.9, "shake": 1.0,
				"parry": true, "vfx": "ring"},
		],
	},
	"rampage": {
		"label": "Rampage", "anim": 10.67, "speed": 1.2, "start": 2.3, "end": 9.3, "phase": 2, "weight": 2,
		"min_range": 3.0, "max_range": 14.0,
		"hits": [
			{"t": 3.02, "shape": "cone", "reach": 6.0, "angle": 55.0, "damage": 14, "knock": 9.0, "tele": 0.55,
				"parry": true, "vfx": "slash", "tilt": 30.0},
			{"t": 4.58, "shape": "cone", "reach": 6.0, "angle": 55.0, "damage": 12, "knock": 8.0, "tele": 0.6,
				"parry": true, "vfx": "slash", "tilt": -30.0},
			{"t": 6.25, "shape": "cone", "reach": 6.0, "angle": 55.0, "damage": 12, "knock": 8.0, "tele": 0.6,
				"parry": true, "vfx": "slash", "tilt": 30.0},
			{"t": 7.92, "shape": "cone", "reach": 6.4, "angle": 70.0, "damage": 22, "knock": 13.0, "tele": 0.7, "shake": 0.8,
				"parry": true, "vfx": "slash", "tilt": 0.0},
		],
	},
}

@export_group("Boss")
@export var boss_name := "PUNISHER"
@export var max_hp := 1800
@export var boss_height := 4.2                ## tinggi boss (meter); skala model dihitung otomatis
@export var intro_delay := 2.2                ## diam dulu sebelum mulai menyerang
@export var damage_scale := 1.0               ## pengali semua damage boss (tuning kesulitan)

@export_group("Gerak")
@export var walk_anim_speed := 1.25           ## kecepatan animasi jalan; kecepatan gerak mengikuti (tanpa foot slide)
@export var turn_speed := 2.4                 ## rad/detik saat berjalan
@export var attack_turn_speed := 3.4          ## rad/detik saat membidik di windup serangan
@export var keep_distance := 2.6              ## berhenti mendekat pada jarak ini dari player
@export var gravity := 25.0
@export var cooldown_min := 0.9
@export var cooldown_max := 1.8

@export_group("Poise (guard break)")
@export var max_poise := 150.0
@export var poise_per_damage := 1.0           ## poise berkurang = damage hit x ini
@export var parry_poise_damage := 50.0        ## poise berkurang oleh PERFECT PARRY (150/50 = 3x parry untuk memecahkan)
@export var poise_regen := 10.0               ## poise per detik setelah jeda
@export var poise_regen_delay := 4.0
@export var stagger_time := 4.5               ## lama BREAK (sebelumnya 3.5)
@export var break_damage_mult := 1.5          ## boss kena damage lebih besar saat stagger

@export_group("Reaksi parry")
@export var parry_stun_time := 0.28           ## stun SANGAT singkat saat kena perfect parry (timeline serangan membeku)
@export var parry_knockback := 7.0            ## kecepatan dorong awal boss ke belakang (m/s) ~ 0.8 m
@export var parry_knock_decay := 32.0
@export var parry_step_in_time := 0.22        ## setelah stun boss melangkah maju kembali (combo tetap dalam jangkauan -> bisa di-parry beruntun)

@export_group("Fase 2")
@export_range(0.1, 0.9, 0.05) var phase2_hp_frac := 0.5
@export var phase2_speed_mult := 1.2          ## serangan & jalan lebih cepat
@export var phase2_damage_mult := 1.15

@export_group("Efek")
@export var indicator_scale := 1.5            ## ukuran garis telegraph (light_indicator.size_scale)

var hp := 1800
var dead := false
var hit_radius := 1.7                         ## dibaca player.gd (jarak serang dihitung ke tepi badan)
var phase := 1
var poise := 100.0

var _state: int = S.INTRO
var _state_t := 0.0
var _player: Node3D
var _spawn := Vector3.ZERO
var _spawn_yaw := 0.0
var _cd := 1.0
var _last_attack := ""
var _poise_cd := 0.0
var _phase_pending := false
var _phase_waved := false
var _player_dead_t := -1.0

var _atk_name := ""
var _atk: Dictionary = {}
var _atk_t := 0.0
var _atk_speed := 1.0
var _hit_idx := 0
var _tele_idx := 0
var _stun_t := 0.0                           ## sisa stun singkat akibat parry
var _kb_vel := Vector3.ZERO
var _stun_origin := Vector3.ZERO
var _step_in_t := 0.0
var _step_in_vel := Vector3.ZERO
var _ap_speed_saved := 1.0
var _tele_eff: Array = []                    ## lama telegraph efektif tiap hit (dibatasi jarak antar hit)
var _skeleton: Skeleton3D
var _hand_ids: Array = []
var _indicators: Dictionary = {}
var _lunge_started := false
var _lunge_dir := Vector3.ZERO
var _lunge_speed := 0.0

var _model_scale := 3.0
var _model: Node3D
var _ap: AnimationPlayer
var _anim_names: Dictionary = {}              ## "idle"/"walk"/"fist_slam"/... -> nama klip
var _cur_loop := ""
var _overlay: StandardMaterial3D
var _flash := 0.0
var _tween: Tween

@onready var _body: Node3D = $Body
@onready var _col: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 3
	hp = max_hp
	poise = max_poise
	_spawn = global_position
	_spawn_yaw = rotation.y
	_cd = intro_delay + 0.8
	_setup_collision()
	_setup_model()
	_play_loop("idle", 1.0)
	hp_changed.emit(hp, max_hp)
	poise_changed.emit(poise, max_poise)


# ----------------------------------------------------------------------------- setup

func _setup_collision() -> void:
	var cap := CapsuleShape3D.new()
	cap.radius = boss_height * 0.28
	cap.height = boss_height * 0.78
	_col.shape = cap
	_col.position = Vector3(0.0, cap.height * 0.5, 0.0)
	hit_radius = cap.radius + 0.45


func _setup_model() -> void:
	_model_scale = boss_height / MODEL_REF_HEIGHT
	var scene := load(MODEL_PATH) as PackedScene if ResourceLoader.exists(MODEL_PATH) else null
	var pivot := Node3D.new()
	pivot.name = "ModelPivot"
	pivot.rotation.y = PI     # depan model = +Z, depan node Godot = -Z
	_body.add_child(pivot)
	if scene == null:
		push_warning("[Boss] model tidak ditemukan di %s -- pakai placeholder. Ekstrak zip model ke assets/boss/punisher/." % MODEL_PATH)
		_make_placeholder(pivot)
		return
	_model = scene.instantiate() as Node3D
	_model.scale = Vector3.ONE * _model_scale
	_model.position = Vector3(-MODEL_CENTER.x, 0.0, -MODEL_CENTER.y) * _model_scale
	pivot.add_child(_model)

	# overlay transparan untuk hit flash / efek fase
	_overlay = StandardMaterial3D.new()
	_overlay.albedo_color = Color(1, 1, 1, 0)
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _overlay

	var aps := _model.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():
		return
	_ap = aps[0] as AnimationPlayer
	_ap.playback_default_blend_time = 0.25
	_map_animations()
	var sks := _model.find_children("*", "Skeleton3D", true, false)
	if not sks.is_empty():
		_skeleton = sks[0] as Skeleton3D
		for hn in HAND_BONES:
			var bi := _skeleton.find_bone(hn)
			if bi >= 0:
				_hand_ids.append(bi)


func _make_placeholder(parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = boss_height * 0.28
	cm.height = boss_height * 0.9
	mi.mesh = cm
	mi.position.y = cm.height * 0.5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.18, 0.2, 0.26)
	m.emission_enabled = true
	m.emission = Color(0.1, 0.5, 0.35)
	m.emission_energy_multiplier = 0.4
	mi.material_override = m
	parent.add_child(mi)
	_overlay = StandardMaterial3D.new()
	_overlay.albedo_color = Color(1, 1, 1, 0)
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_overlay = _overlay


## Nama klip dari glTF tidak stabil antar versi Godot, jadi dikenali dari panjangnya.
func _map_animations() -> void:
	_anim_names["idle"] = _anim_by_length(LEN_IDLE)
	_anim_names["walk"] = _anim_by_length(LEN_WALK)
	_anim_names["kneel"] = _anim_by_length(KNEEL_LEN)
	for key in ATTACKS:
		_anim_names[key] = _anim_by_length(float(ATTACKS[key]["anim"]))
	for key in ["idle", "walk"]:
		var nm: String = _anim_names[key]
		if nm != "":
			_ap.get_animation(nm).loop_mode = Animation.LOOP_LINEAR


func _anim_by_length(length: float) -> String:
	var best := ""
	var best_d := 0.15
	for nm in _ap.get_animation_list():
		var d := absf(_ap.get_animation(nm).length - length)
		if d < best_d:
			best_d = d
			best = nm
	if best == "":
		push_warning("[Boss] klip animasi ~%.2fs tidak ditemukan" % length)
	return best


# ----------------------------------------------------------------------------- animasi

func _play_loop(kind: String, speed: float) -> void:
	if _ap == null:
		return
	var nm: String = _anim_names.get(kind, "")
	if nm == "":
		return
	if _cur_loop == kind:
		_set_ap_speed(speed)
		return
	_cur_loop = kind
	_set_ap_speed(speed)
	_ap.play(nm, -1.0, 1.0)


func _play_clip(kind: String, speed: float, start := 0.0, blend := 0.25) -> void:
	_cur_loop = ""
	if _ap == null:
		return
	var nm: String = _anim_names.get(kind, "")
	if nm == "":
		return
	_set_ap_speed(speed)
	_ap.play(nm, blend, 1.0)
	if start > 0.0:
		_ap.seek(start, true)


## Kecepatan animasi HANYA lewat speed_scale. custom_speed di play() dikalikan dengan speed_scale,
## jadi memakai keduanya membuat animasi lebih cepat dari timeline damage/indikator dan
## "bocor" ke klip berikutnya (bug lama: jalan 1.25x terbawa jadi serangan 1.25x).
func _set_ap_speed(speed: float) -> void:
	if _ap == null:
		return
	if _stun_t > 0.0:
		_ap_speed_saved = speed     # sedang freeze (stun parry): terapkan setelah stun selesai
		return
	_ap.speed_scale = speed


func _speed_mult() -> float:
	return phase2_speed_mult if phase >= 2 else 1.0


func _dmg_mult() -> float:
	return damage_scale * (phase2_damage_mult if phase >= 2 else 1.0)


func walk_speed() -> float:
	return WALK_UNITS_PER_SEC * _model_scale * walk_anim_speed * _speed_mult()


# ----------------------------------------------------------------------------- loop utama

func _physics_process(delta: float) -> void:
	if dead:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	_state_t += delta
	_update_flash(delta)
	_update_poise(delta)
	_check_player_death(delta)

	var player_alive: bool = _player != null and not _player.is_dead()
	var to_p := Vector3.ZERO
	var dist := INF
	if player_alive:
		to_p = _player.global_position - global_position
		to_p.y = 0.0
		dist = to_p.length()

	if _stun_t > 0.0:
		# STUN parry: animasi, timeline serangan & telegraph membeku sebentar; boss terdorong sedikit
		_stun_t -= delta
		velocity.x = _kb_vel.x
		velocity.z = _kb_vel.z
		velocity.y -= gravity * delta
		_kb_vel = _kb_vel.move_toward(Vector3.ZERO, parry_knock_decay * delta)
		move_and_slide()
		if _stun_t <= 0.0:
			_end_parry_stun()
		return

	var hv := Vector3(velocity.x, 0.0, velocity.z)
	match _state:
		S.INTRO:
			hv = hv.move_toward(Vector3.ZERO, 20.0 * delta)
			if _state_t >= intro_delay:
				_set_state(S.CHASE)
		S.CHASE:
			hv = _tick_chase(delta, hv, to_p, dist, player_alive)
		S.ATTACK:
			hv = _tick_attack(delta, hv, to_p, dist, player_alive)
		S.STAGGER:
			hv = hv.move_toward(Vector3.ZERO, 25.0 * delta)
			if _state_t >= stagger_time:
				_end_stagger()
		S.PHASE:
			hv = hv.move_toward(Vector3.ZERO, 25.0 * delta)
			_tick_phase()
	if _step_in_t > 0.0 and _state != S.STAGGER and _state != S.DEAD:
		_step_in_t -= delta
		hv = _step_in_vel          # melangkah maju kembali ke posisi sebelum terdorong
	velocity.x = hv.x
	velocity.z = hv.z
	velocity.y -= gravity * delta
	move_and_slide()


func _set_state(s: int) -> void:
	_state = s
	_state_t = 0.0


func _forward() -> Vector3:
	var f := -global_transform.basis.z
	f.y = 0.0
	return f.normalized()


func _face_toward(to: Vector3, delta: float, rate: float) -> void:
	if to.length() < 0.05:
		return
	var target := atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, target, clampf(rate * delta, 0.0, 1.0))


# ----------------------------------------------------------------------------- CHASE

func _tick_chase(delta: float, hv: Vector3, to_p: Vector3, dist: float, player_alive: bool) -> Vector3:
	if not player_alive:
		_play_loop("idle", 1.0)
		return hv.move_toward(Vector3.ZERO, 14.0 * delta)
	_cd = maxf(0.0, _cd - delta)
	_face_toward(to_p, delta, turn_speed * _speed_mult())
	if _phase_pending and phase == 1:
		_begin_phase_change()
		return hv
	if _cd <= 0.0:
		var pick := _pick_attack(dist)
		if pick != "":
			_begin_attack(pick)
			return hv
	if dist > keep_distance:
		var target := _forward() * walk_speed()
		_play_loop("walk", walk_anim_speed * _speed_mult())
		return hv.move_toward(target, 14.0 * delta)
	_play_loop("idle", 1.0)
	return hv.move_toward(Vector3.ZERO, 14.0 * delta)


func _pick_attack(dist: float) -> String:
	var pool: Array = []
	var total := 0.0
	for key in ATTACKS:
		var a: Dictionary = ATTACKS[key]
		if int(a["phase"]) > phase:
			continue
		if dist < float(a["min_range"]) or dist > float(a["max_range"]):
			continue
		var w := float(a["weight"])
		if key == _last_attack:
			w *= 0.25      # jangan monoton: hindari mengulang jurus yang sama
		pool.append([key, w])
		total += w
	if pool.is_empty():
		return ""
	var r := randf() * total
	for e in pool:
		r -= float(e[1])
		if r <= 0.0:
			return e[0]
	return pool[pool.size() - 1][0]


# ----------------------------------------------------------------------------- ATTACK

## Dipakai AI dan juga bisa dipanggil manual (debug/test): paksa satu jurus.
func force_attack(key: String) -> void:
	if dead or not ATTACKS.has(key):
		return
	_cancel_attack()
	_begin_attack(key)


func _begin_attack(key: String) -> void:
	_atk_name = key
	_atk = ATTACKS[key]
	_atk_speed = float(_atk["speed"]) * _speed_mult()
	_atk_t = float(_atk.get("start", 0.0))
	_hit_idx = 0
	_tele_idx = 0
	_lunge_started = false
	_tele_eff.clear()
	var prev_t := _atk_t
	for h in _atk["hits"]:
		var gap := (float(h["t"]) - prev_t) / _atk_speed
		_tele_eff.append(minf(float(h.get("tele", 0.7)), maxf(gap - 0.1, 0.2)))   # telegraph tidak menumpuk hit sebelumnya
		prev_t = float(h["t"])
	_set_state(S.ATTACK)
	_play_clip(key, _atk_speed, _atk_t)
	attack_started.emit(String(_atk["label"]))


func _tick_attack(delta: float, hv: Vector3, to_p: Vector3, dist: float, player_alive: bool) -> Vector3:
	var hits: Array = _atk["hits"]
	_atk_t += delta * _atk_speed

	# telegraph: munculkan garis merah beberapa saat sebelum tiap pukulan
	while _tele_idx < hits.size():
		var h: Dictionary = hits[_tele_idx]
		var tele: float = _tele_eff[_tele_idx]
		if _atk_t < float(h["t"]) - tele * _atk_speed:
			break
		var remain := (float(h["t"]) - _atk_t) / _atk_speed
		_spawn_indicator(_tele_idx, clampf(remain, 0.12, tele), bool(h.get("parry", true)))
		_tele_idx += 1

	# membidik player sampai sesaat sebelum pukulan berikutnya (lalu terkunci -> bisa di-dodge)
	if _hit_idx < hits.size() and player_alive:
		var nh: Dictionary = hits[_hit_idx]
		var lock_t: float = float(_atk["lunge"]["t0"]) if _atk.has("lunge") and _hit_idx == 0 else float(nh["t"]) - 0.32 * _atk_speed
		if _atk_t < lock_t:
			_face_toward(to_p, delta, attack_turn_speed)

	# lompatan maju (leap slam)
	if _atk.has("lunge"):
		var lg: Dictionary = _atk["lunge"]
		if _atk_t >= float(lg["t0"]) and _atk_t <= float(lg["t1"]):
			if not _lunge_started:
				_lunge_started = true
				_lunge_dir = _forward()
				var d := clampf(dist - float(lg["stop_gap"]), 0.0, float(lg["max_dist"])) if player_alive else 0.0
				_lunge_speed = d / maxf((float(lg["t1"]) - float(lg["t0"])) / _atk_speed, 0.05)
			hv = _lunge_dir * _lunge_speed
		else:
			hv = hv.move_toward(Vector3.ZERO, 30.0 * delta)
	else:
		hv = hv.move_toward(Vector3.ZERO, 16.0 * delta)

	while _hit_idx < hits.size() and _atk_t >= float(hits[_hit_idx]["t"]):
		_fire_hit(_hit_idx, hits[_hit_idx])
		_hit_idx += 1

	if _atk_t >= float(_atk["end"]) or _state_t > 25.0:
		_end_attack()
	return hv


func _fire_hit(idx: int, h: Dictionary) -> void:
	_release_indicator(idx)   # biarkan kilat putih "sekarang!" tampil, lalu hilang sendiri
	_spawn_hit_fx(h)
	if bool(h.get("wave", false)):
		_spawn_shockwave(float(h["reach"]))
	_shake_player(float(h.get("shake", 0.45)))
	if _player == null or _player.is_dead():
		return
	var to := _player.global_position - global_position
	var dy := to.y
	to.y = 0.0
	var dist := to.length()
	if dist > float(h["reach"]) + 0.4:
		return
	if str(h["shape"]) == "cone" and dist > 0.6:
		if _forward().dot(to / dist) < cos(deg_to_rad(float(h["angle"]))):
			return
	if h.has("max_y") and dy > float(h["max_y"]):
		return    # pemain melompat di atas gelombang
	_player.take_damage(int(round(float(h["damage"]) * _dmg_mult())), global_position, float(h["knock"]), bool(h.get("parry", true)))


func _end_attack() -> void:
	_kill_all_indicators()
	_last_attack = _atk_name
	_atk_name = ""
	_cd = randf_range(cooldown_min, cooldown_max) / _speed_mult()
	_cur_loop = ""
	_set_state(S.CHASE)


func _cancel_attack() -> void:
	_kill_all_indicators()
	_atk_name = ""
	_lunge_started = false


# ----------------------------------------------------------------------------- telegraph & efek

func _spawn_indicator(idx: int, windup: float, parryable := true) -> void:
	_kill_indicator(idx)
	var scene := load(LIGHT_INDICATOR_PATH) as PackedScene
	if scene == null:
		return
	var fx := scene.instantiate()
	fx.set("windup", windup)
	fx.set("parryable", parryable)        # KUNING = parry/dodge, MERAH = hanya dodge
	fx.set("size_scale", indicator_scale)
	add_child(fx)
	_indicators[idx] = fx


## Serangan dilepas: lepas saja (indikator menampilkan kilat lalu hilang sendiri).
func _release_indicator(idx: int) -> void:
	_indicators.erase(idx)


func _kill_indicator(idx: int) -> void:
	if _indicators.has(idx):
		var fx = _indicators[idx]
		if fx != null and is_instance_valid(fx):
			fx.call("kill")
		_indicators.erase(idx)


func _kill_all_indicators() -> void:
	for idx in _indicators.keys():
		_kill_indicator(idx)


## VFX tipis tiap pukulan: tebasan dari kepalan + garis angin (kuning/merah sesuai jenis serangan),
## atau cincin angin di tanah untuk serangan area.
func _spawn_hit_fx(h: Dictionary) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var col: Color = BossFx.color_for(bool(h.get("parry", true)))
	var reach := float(h["reach"])
	var k := boss_height / 4.2
	var fwd := _forward()
	if str(h.get("vfx", "slash")) == "ring":
		BossFx.wind_ring(parent, global_position + Vector3(0.0, 0.15, 0.0), reach, 0.5 * k, col)
		return
	var tilt := float(h.get("tilt", 20.0))
	var hands := _front_hands(2)
	if hands.is_empty():
		hands.append(global_position + Vector3(0.0, boss_height * 0.45, 0.0) + fwd * reach * 0.5)
	var n := 0
	for hp in hands:
		var d: Vector3 = hp - global_position
		d.y = 0.0
		var yaw := atan2(-d.x, -d.z) if d.length() > 0.6 else rotation.y
		BossFx.slash(parent, hp + fwd * 0.5, yaw, reach * 0.8, 0.24 * k, tilt if n == 0 else -tilt, col)
		n += 1
	BossFx.wind_streaks(parent, global_position + Vector3(0.0, boss_height * 0.45, 0.0) + fwd * 1.2, fwd, 5, reach * 0.85, 1.4 * k, col)


## Posisi dunia `count` kepalan terdepan (searah hadap boss).
func _front_hands(count: int) -> Array:
	var out: Array = []
	if _skeleton == null:
		return out
	var fwd := _forward()
	var scored: Array = []
	for bi in _hand_ids:
		var p: Vector3 = _skeleton.global_transform * _skeleton.get_bone_global_pose(bi).origin
		scored.append([(p - global_position).dot(fwd), p])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(count, scored.size()):
		out.append(scored[i][1])
	return out


func _spawn_shockwave(radius: float) -> void:
	var scene := load(SHOCKWAVE_PATH) as PackedScene
	if scene == null or get_parent() == null:
		return
	var sw := scene.instantiate()
	sw.set("radius", radius)
	get_parent().add_child(sw)
	(sw as Node3D).global_position = global_position + Vector3(0.0, 0.05, 0.0)


func _shake_player(amount: float) -> void:
	if _player != null and _player.has_method("add_shake"):
		_player.call("add_shake", amount)


func _update_flash(delta: float) -> void:
	if _overlay == null:
		return
	if _state == S.PHASE:
		var pulse := 0.5 + 0.5 * sin(_state_t * 14.0)
		_overlay.albedo_color = Color(1.0, 0.1, 0.05, 0.18 + 0.32 * pulse)
		return
	_flash = maxf(0.0, _flash - delta * 4.0)
	_overlay.albedo_color = Color(1.0, 1.0, 1.0, _flash * 0.55)


# ----------------------------------------------------------------------------- poise & stagger

func _update_poise(delta: float) -> void:
	if _state == S.STAGGER or _state == S.DEAD:
		return
	if _poise_cd > 0.0:
		_poise_cd -= delta
	elif poise < max_poise:
		poise = minf(max_poise, poise + poise_regen * delta)
		poise_changed.emit(poise, max_poise)


func _hurt_poise(amount: float) -> void:
	if _state == S.STAGGER or _state == S.PHASE or _state == S.DEAD or _state == S.INTRO:
		return
	poise = maxf(0.0, poise - amount)
	_poise_cd = poise_regen_delay
	poise_changed.emit(poise, max_poise)
	if poise <= 0.0:
		_enter_stagger()


func _enter_stagger() -> void:
	_clear_parry_stun()
	_cancel_attack()
	_set_state(S.STAGGER)
	_flash = 1.0
	velocity = Vector3.ZERO
	poise = 0.0
	poise_changed.emit(poise, max_poise)
	broke_poise.emit()
	_cur_loop = ""
	if _ap != null and _anim_names.get("kneel", "") != "":
		_ap.speed_scale = 1.0
		_ap.play(_anim_names["kneel"], 0.0, 1.0)
		_ap.seek(KNEEL_AT, true)
		_ap.pause()


func _end_stagger() -> void:
	poise = max_poise
	poise_changed.emit(poise, max_poise)
	_cd = 0.8
	_cur_loop = ""
	_set_state(S.CHASE)
	if _ap != null:
		_ap.speed_scale = 1.0
		_ap.play(_anim_names.get("idle", ""), 0.4, 1.0)
		_cur_loop = "idle"


## Dipanggil player saat PERFECT PARRY (lihat player.gd -> attacker.stagger()).
func stagger(_long := 1.1) -> void:
	if dead:
		return
	_flash = 1.0
	_hurt_poise(parry_poise_damage)
	if _state == S.ATTACK or _state == S.CHASE:
		_begin_parry_stun()   # poise belum habis: cukup terdorong + stun sangat singkat (combo lanjut)


## Perfect parry: boss terdorong sedikit menjauhi player + stun sangat singkat.
## Selama stun, animasi dan telegraph ikut membeku sehingga hit berikutnya di combo tetap selaras.
func _begin_parry_stun() -> void:
	if _player != null:
		var away := global_position - _player.global_position
		away.y = 0.0
		if away.length() > 0.01:
			_kb_vel = away.normalized() * parry_knockback
	if _stun_t <= 0.0:
		_stun_origin = global_position
		_ap_speed_saved = _ap.speed_scale if _ap != null else 1.0
		if _ap != null:
			_ap.speed_scale = 0.0
		for fx in _indicators.values():
			if fx != null and is_instance_valid(fx):
				fx.set_process(false)
	_stun_t = parry_stun_time


func _end_parry_stun() -> void:
	_stun_t = 0.0
	_kb_vel = Vector3.ZERO
	var back := _stun_origin - global_position
	back.y = 0.0
	if back.length() > 0.05 and parry_step_in_time > 0.0:
		_step_in_vel = back / parry_step_in_time
		_step_in_t = parry_step_in_time
	if _ap != null:
		_ap.speed_scale = _ap_speed_saved
	for fx in _indicators.values():
		if fx != null and is_instance_valid(fx):
			fx.set_process(true)


func _clear_parry_stun() -> void:
	if _stun_t > 0.0:
		_end_parry_stun()
	_step_in_t = 0.0


# ----------------------------------------------------------------------------- fase 2

func _begin_phase_change() -> void:
	_cancel_attack()
	_phase_waved = false
	_set_state(S.PHASE)
	_cur_loop = ""
	_play_loop("idle", 1.0)


func _tick_phase() -> void:
	if not _phase_waved and _state_t >= 0.7:
		_phase_waved = true
		_spawn_shockwave(9.0)
		_shake_player(1.0)
		if _player != null and not _player.is_dead():
			var away := _player.global_position - global_position
			away.y = 0.0
			if away.length() < 11.0 and away.length() > 0.01:
				_player.velocity += away.normalized() * 14.0
	if _state_t >= 2.0:
		phase = 2
		_phase_pending = false
		phase_changed.emit(phase)
		_cd = 0.7
		_set_state(S.CHASE)


# ----------------------------------------------------------------------------- damage

func take_damage(amount: int, _from: Vector3, _knock := 5.0) -> void:
	if dead or _state == S.PHASE or _state == S.INTRO:
		return
	var dmg := amount
	if _state == S.STAGGER:
		dmg = int(round(amount * break_damage_mult))
	hp = maxi(0, hp - dmg)
	_flash = 1.0
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()
		return
	if phase == 1 and float(hp) <= float(max_hp) * phase2_hp_frac:
		_phase_pending = true
	_hurt_poise(float(amount) * poise_per_damage)


func _die() -> void:
	_clear_parry_stun()
	dead = true
	_set_state(S.DEAD)
	_cancel_attack()
	velocity = Vector3.ZERO
	_col.set_deferred("disabled", true)
	if _ap != null:
		_ap.pause()
	hp_changed.emit(0, max_hp)
	if _overlay != null:
		_overlay.albedo_color = Color(1, 1, 1, 0.0)
	_tween = create_tween()
	_tween.tween_property(_body, "rotation:x", -PI * 0.42, 1.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(1.2)
	_tween.tween_property(_body, "scale", Vector3(0.02, 0.02, 0.02), 1.0)
	defeated.emit()


# ----------------------------------------------------------------------------- reset (player mati)

func _check_player_death(delta: float) -> void:
	if _player == null:
		return
	if _player.is_dead():
		if _player_dead_t < 0.0:
			_player_dead_t = 0.0
		_player_dead_t += delta
		if _player_dead_t > 1.8:
			reset_fight()
	else:
		_player_dead_t = -1.0


## Player mati -> ulang: boss pulih penuh dan kembali ke titik awal.
func reset_fight() -> void:
	_clear_parry_stun()
	_player_dead_t = -1.0
	_cancel_attack()
	hp = max_hp
	poise = max_poise
	phase = 1
	_phase_pending = false
	global_position = _spawn
	rotation.y = _spawn_yaw
	velocity = Vector3.ZERO
	_cd = 2.0
	_cur_loop = ""
	_set_state(S.INTRO)
	_play_loop("idle", 1.0)
	intro_delay = 1.5
	hp_changed.emit(hp, max_hp)
	poise_changed.emit(poise, max_poise)
	phase_changed.emit(phase)


# ----------------------------------------------------------------------------- util (HUD / test)

func state_name() -> String:
	return S.keys()[_state]


func is_staggered() -> bool:
	return _state == S.STAGGER


func current_attack() -> String:
	return _atk_name
