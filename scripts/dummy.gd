extends CharacterBody3D
## Musuh slime: ngeluyur pas santai, kejar player kalau kedeteksi, windup (merah) lalu nyerang (melompat). Bisa di-stagger serangan player.

@export var max_hp := 60
@export var chase_speed := 2.6
@export var detect_range := 9.0
@export var attack_range := 2.0
@export var attack_damage := 12
@export var windup_time := 0.7
@export var attack_cooldown := 2.0
@export var heavy_every := 3             ## tiap serangan ke-N = SERANGAN BERAT (indikator MERAH, tidak bisa di-parry). 0 = tidak ada
@export var heavy_damage_mult := 1.6
@export var heavy_windup_mult := 1.25
@export var gravity := 20.0
@export var respawn_time := 4.0
@export var slime_width := 1.3        ## lebar slime (meter); model asli sangat kecil, jadi di-skala otomatis
@export var wander_speed := 1.2       ## kecepatan ngeluyur
@export var jarak_wander := 10.0      ## seberapa jauh boleh jauh dari titik spawn

const CLEAR := Color(1.0, 0.05, 0.05, 0.0)
const LIGHT_INDICATOR_PATH := "res://scenes/light_indicator.tscn"

var hp := 60
var dead := false
var _state := "idle"   # idle, windup, stun
var _timer := 0.0
var _atk_cd := 1.0
var _spawn := Vector3.ZERO
var _player: Node3D
var _overlay: StandardMaterial3D
var _tween: Tween
var _wander_arah := Vector3.ZERO
var _wander_timer := 0.0
var _indicator: Node3D                 ## cahaya telegraph saat windup (light_indicator.tscn)
var _atk_count := 0
var _heavy := false                    ## serangan yang sedang disiapkan = berat (merah, hanya dodge)
var _cur_windup := 0.7

@onready var _label: Label3D = $Label3D
@onready var _body: Node3D = $Body
@onready var _slime: Node3D = $Body/Slime
@onready var _col: CollisionShape3D = $CollisionShape3D

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 3
	hp = max_hp
	_spawn = global_position
	_fit_slime()
	# overlay transparan untuk efek telegraph (merah) dan hit flash (putih)
	_overlay = StandardMaterial3D.new()
	_overlay.albedo_color = CLEAR
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mi in _slime.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _overlay
	# animasi bounce bawaan slime sebagai idle (loop, fase acak agar tidak serempak)
	var aps := _slime.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		var ap := aps[0] as AnimationPlayer
		var names := ap.get_animation_list()
		if names.size() > 0:
			var clip := ap.get_animation(names[0])
			clip.loop_mode = Animation.LOOP_LINEAR
			ap.play(names[0])
			ap.seek(randf() * clip.length, true)
	_update_label()

## Transform mesh relatif terhadap node slime (tanpa bergantung pada global transform).
func _mesh_box(mi: MeshInstance3D) -> AABB:
	var t := Transform3D.IDENTITY
	var n: Node = mi
	while n != _slime:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t * mi.get_aabb()

func _fit_slime() -> void:
	var box := AABB()
	var first := true
	for mi in _slime.find_children("*", "MeshInstance3D", true, false):
		var b := _mesh_box(mi as MeshInstance3D)
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	var width := maxf(box.size.x, box.size.z)
	if width <= 0.0:
		return
	var s := slime_width / width
	var c := box.get_center()
	_slime.scale = Vector3.ONE * s
	_slime.position = Vector3(-c.x * s, -box.position.y * s, -c.z * s)  # tengah di origin, dasar di lantai

func _update_label() -> void:
	_label.text = "HP %d/%d" % [hp, max_hp]

func _face(to: Vector3) -> void:
	if to.length() > 0.01:
		rotation.y = atan2(-to.x, -to.z)

func _physics_process(delta: float) -> void:
	if dead:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	velocity.y -= gravity * delta
	_atk_cd = maxf(0.0, _atk_cd - delta)
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var to_p := Vector3.ZERO
	var dist := INF
	var player_alive: bool = _player != null and not _player.is_dead()
	if player_alive:
		to_p = _player.global_position - global_position
		to_p.y = 0.0
		dist = to_p.length()
	match _state:
		"idle":
			var target := Vector3.ZERO
			if player_alive and dist < detect_range:
				_face(to_p)
				if dist > attack_range * 0.8:
					target = to_p / dist * chase_speed
				elif _atk_cd <= 0.0:
					_begin_windup()
			else:
				target = _wander(delta)  # gak ada player? ngeluyur
			hv = hv.move_toward(target, 20.0 * delta)
		"windup":
			hv = hv.move_toward(Vector3.ZERO, 20.0 * delta)
			if player_alive:
				_face(to_p)
			_timer -= delta
			if _timer <= 0.0:
				_strike(to_p, dist, player_alive)
				_state = "idle"
				_atk_cd = attack_cooldown
		"stun":
			hv = hv.move_toward(Vector3.ZERO, 10.0 * delta)
			_timer -= delta
			if _timer <= 0.0:
				_state = "idle"
	velocity.x = hv.x
	velocity.z = hv.z
	move_and_slide()

## Ngeluyur santai: pilih arah acak, jalan dikit, diem dikit. Kejauhan dari titik spawn? Balik.
func _wander(delta: float) -> Vector3:
	_wander_timer -= delta
	var dari_rumah := global_position - _spawn
	dari_rumah.y = 0.0
	if dari_rumah.length() > jarak_wander:
		_wander_arah = -dari_rumah.normalized()  # pulang
	elif _wander_timer <= 0.0:
		_wander_timer = randf_range(1.5, 4.0)
		if randf() < 0.6:
			_wander_arah = Vector3(randf_range(-1.0, 1.0), 0.0,
					randf_range(-1.0, 1.0)).normalized()
		else:
			_wander_arah = Vector3.ZERO  # diem ngelamun dulu
	if _wander_arah.length() > 0.01:
		_face(_wander_arah)
		return _wander_arah * wander_speed
	return Vector3.ZERO

func _set_color_tween(to: Color, time: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_overlay, "albedo_color", to, time)

func _begin_windup() -> void:
	_atk_count += 1
	_heavy = heavy_every > 0 and _atk_count % heavy_every == 0
	_cur_windup = windup_time * (heavy_windup_mult if _heavy else 1.0)
	_state = "windup"
	_timer = _cur_windup
	# warna tubuh = warna indikator: KUNING (bisa parry/dodge) atau MERAH (hanya dodge)
	var tint := Color(1.0, 0.05, 0.05, 0.55) if _heavy else Color(1.0, 0.8, 0.1, 0.5)
	_set_color_tween(tint, _cur_windup)
	# menekuk (squash) sebelum melompat
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3(1.15, 0.8, 1.15) if not _heavy else Vector3(1.25, 0.7, 1.25), _cur_windup)
	_spawn_indicator()

func _strike(to_p: Vector3, dist: float, player_alive: bool) -> void:
	_set_color_tween(CLEAR, 0.25)
	_release_indicator()   # telegraph selesai: biarkan kilat putih "sekarang!" tampil lalu hilang sendiri
	velocity.y = 3.5  # slime melompat saat menyerang
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3(0.9, 1.25, 0.9), 0.08)
	tw.tween_property(_body, "scale", Vector3.ONE, 0.2)
	if not player_alive:
		return
	var forward := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	if dist <= attack_range + 0.5 and dist > 0.01 and forward.dot(to_p / dist) > 0.3:
		var dmg := int(round(attack_damage * (heavy_damage_mult if _heavy else 1.0)))
		_player.take_damage(dmg, global_position, 12.0 if _heavy else 8.0, not _heavy)


## Dipanggil oleh player saat PERFECT PARRY: serangan musuh terpental balik,
## slime kena stagger panjang (kalah duel). Bisa dipanggil kapan pun untuk
## menggagalkan serangan musuh secara paksa.
func stagger(long := 1.1) -> void:
	if dead:
		return
	_kill_indicator()
	_body.scale = Vector3.ONE
	_state = "stun"
	_timer = long
	_atk_cd = maxf(_atk_cd, 1.5)
	_overlay.albedo_color = Color(1.0, 1.0, 1.0, 0.8)
	_set_color_tween(CLEAR, 0.4)


## Pasang cahaya telegraph (light_indicator.tscn) di atas slime saat windup.
## Sistemnya universal: musuh baru tinggal panggil fungsi ini di awal windup.
func _spawn_indicator() -> void:
	_kill_indicator()
	var scene := load(LIGHT_INDICATOR_PATH) as PackedScene
	if scene == null:
		push_warning("[dummy] light_indicator.tscn tidak ditemukan")
		return
	var fx := scene.instantiate()
	fx.set("windup", _cur_windup)
	fx.set("parryable", not _heavy)   # kuning = bisa parry+dodge, merah = hanya dodge
	add_child(fx)
	_indicator = fx


## Serangan dilepas: lepas referensi saja, indikator menampilkan kilat putih lalu hilang sendiri.
func _release_indicator() -> void:
	_indicator = null


## Matikan indikator bila serangan batal (kena stagger/die).
func _kill_indicator() -> void:
	if _indicator and is_instance_valid(_indicator):
		_indicator.call("kill")
	_indicator = null

func take_damage(amount: int, from: Vector3, knock := 5.0) -> void:
	if dead:
		return
	hp = maxi(0, hp - amount)
	_update_label()
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		var push := away.normalized() * knock
		velocity.x += push.x
		velocity.z += push.z
	if _state == "windup":
		_body.scale = Vector3.ONE
		_kill_indicator()   # serangan digagalkan: telegraph padam
		_state = "stun"
		_timer = 0.35
		_overlay.albedo_color = Color(1.0, 1.0, 1.0, 0.8)
		_set_color_tween(CLEAR, 0.3)
	if hp <= 0:
		_die()

func _die() -> void:
	dead = true
	_kill_indicator()
	_label.visible = false
	_col.set_deferred("disabled", true)
	if _tween:
		_tween.kill()
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3(1.4, 0.05, 1.4), 0.25)  # menggepeng
	tw.tween_property(_body, "scale", Vector3(0.01, 0.01, 0.01), 0.15)
	tw.tween_interval(respawn_time)
	tw.tween_callback(_respawn)

func _respawn() -> void:
	global_position = _spawn
	velocity = Vector3.ZERO
	hp = max_hp
	dead = false
	_state = "idle"
	_atk_cd = 1.5
	_wander_arah = Vector3.ZERO
	_wander_timer = 0.0
	_overlay.albedo_color = CLEAR
	_body.scale = Vector3.ONE
	_col.disabled = false
	_label.visible = true
	_update_label()
