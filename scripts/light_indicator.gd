extends Node3D
## Telegraph serangan musuh: GARIS TIPIS PANJANG HORIZONTAL bercahaya.
## - Tipis, GAK tebel: tinggi garis cuma beberapa sentimeter, konstan.
## - Panjang ke samping (horizontal), makin dekat waktu serangan makin
##   PENDEK (menyusut dari kedua ujung ke tengah),
## - WARNA: merah kalem -> merah pekat menyala mendekati strike,
## - denyut terang makin ngebut menjelang strike,
## - saat serangan jatuh: kilat putih sekejap lalu hilang.
## Menghadap kamera (billboard sumbu Y), jadi garis selalu tampak horizontal.
## Cara pakai (lihat dummy.gd _spawn_indicator): instantiate
## scenes/light_indicator.tscn, set `windup` sesuai windup musuh.
## Untuk musuh GEDE (bos): set `size_scale` 2.0-3.0 dari skrip musuhnya.

@export var windup := 0.7                          ## durasi windup (samakan dgn windup musuh)
@export var color_start := Color(0.62, 0.16, 0.10, 1.0)   ## merah kalem (awal indikator)
@export var color_end := Color(1.0, 0.02, 0.0, 1.0)       ## merah pekat menyala (momen strike)
@export var line_height := 1.7                      ## tinggi garis dari kaki musuh (meter)
@export var line_length := 4.2                      ## panjang garis awal sebelum menyusut (meter)
@export var line_width := 0.06                      ## KETEBALAN garis (meter) -- TIPIS, jangan dibikin tebel
@export var shrink_frac := 0.94                     ## berapa banyak panjang yang menyusut (0.94 = sisa 6%)
@export var flash_time := 0.18                      ## lama kilat putih saat serangan dilepas
@export var light_peak := 3.5                      ## energi lampu maksimum saat windup penuh
@export var size_scale := 1.0                       ## pengali ukuran SEMUANYA (bos giant: 2.0-3.0)

var _t := 0.0
var _dying := false
var _flashed := false
var _blade: MeshInstance3D
var _glow: MeshInstance3D
var _light: OmniLight3D
var _blade_mat: StandardMaterial3D
var _glow_material: StandardMaterial3D


func _ready() -> void:
	var s := size_scale
	# garis utama TIPIS panjang horizontal (bilah lancip dua ujung)
	_blade_mat = _glow_mat()
	_blade = _make_line(line_length * s, line_width * s, _blade_mat)
	_blade.name = "Blade"
	_blade.position = Vector3(0, line_height * s, 0)
	add_child(_blade)

	# garis glow tipis di belakang (duplikat 3x lebih tebal, transparan rendah):
	# cuma bikin garis keliatan menyala, GAK bikin tebel
	_glow_material = _glow_mat()
	_glow = _make_line(line_length * s, line_width * s * 3.0, _glow_material)
	_glow.name = "Glow"
	_glow.position = _blade.position
	add_child(_glow)

	_light = OmniLight3D.new()
	_light.position = _blade.position
	_light.light_color = color_start
	_light.light_energy = 0.0
	_light.omni_range = 4.0 * s
	add_child(_light)


func _process(delta: float) -> void:
	if _dying:
		return
	_t += delta
	var dur := maxf(windup, 0.01)
	if _t < dur:
		var p := _t / dur
		var e := pow(p, 1.25)          # menyusut makin cepat menjelang strike
		var shrink := 1.0 - shrink_frac * e   # panjang 100% -> sisa 6% (makin PENDEK)
		var beat := 0.5 + 0.5 * sin(_t * TAU * (1.5 + 10.0 * p))   # denyut makin ngebut
		var col := color_start.lerp(color_end, p)   # merah kalem -> merah pekat
		# PANJANG menyusut ke tengah; KETEBALAN tetap (1.0) -- garis tipis tapi
		# makin pendek, bukan makin tebel.
		_blade.scale = Vector3(shrink, 1.0, 1.0)
		_glow.scale = Vector3(shrink, 1.0, 1.0)
		_blade_mat.albedo_color = Color(col.r, col.g, col.b, (0.45 + 0.55 * p) * (0.55 + 0.45 * beat))
		_glow_material.albedo_color = Color(col.r, col.g, col.b, (0.08 + 0.22 * p) * (0.45 + 0.55 * beat))
		_light.light_color = col
		_light.light_energy = (0.3 + light_peak * p) * (0.5 + 0.5 * beat)
	elif _t < dur + flash_time:
		if not _flashed:   # sekali di awal fase kilat: garis "meledik" panjang lagi
			_flashed = true
			_blade.scale = Vector3(1.35, 1.0, 1.0)
			_glow.scale = Vector3(1.35, 1.0, 1.0)
			_light.light_color = Color.WHITE
		var f := 1.0 - (_t - dur) / flash_time
		_blade_mat.albedo_color = Color(1.0, 1.0, 0.95, f)
		_glow_material.albedo_color = Color(1.0, 1.0, 0.95, f * 0.5)
		_light.light_energy = 8.0 * f
	else:
		queue_free()


## Dipanggil musuh kalau serangan batal (kena stagger / mati): cahaya padam cepat.
func kill() -> void:
	if _dying:
		return
	_dying = true
	var tw := create_tween()
	tw.tween_property(_blade_mat, "albedo_color:a", 0.0, 0.15)
	tw.parallel().tween_property(_glow_material, "albedo_color:a", 0.0, 0.15)
	tw.parallel().tween_property(_light, "light_energy", 0.0, 0.15)
	tw.tween_callback(queue_free)


## Bilah lancip dua ujung (belah ketupat pipih memanjang) dibangun lewat
## SurfaceTool -- tanpa file mesh eksternal. Flat menghadap +Z, lalu material
## billboard FIXED_Y memutar yaw-nya ke kamera (garis selalu tampak horizontal).
func _make_line(L: float, w: float, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip_l := Vector3(-L * 0.5, 0.0, 0.0)    # ujung lancip kiri
	var top := Vector3(0.0, w * 0.5, 0.0)        # atas tengah
	var tip_r := Vector3(L * 0.5, 0.0, 0.0)     # ujung lancip kanan
	var bot := Vector3(0.0, -w * 0.5, 0.0)      # bawah tengah
	# dua segitiga membentuk belah ketupat memanjang (tipis & panjang)
	for tri in [[tip_l, top, tip_r], [tip_l, tip_r, bot]]:
		st.add_vertex(tri[0])
		st.add_vertex(tri[1])
		st.add_vertex(tri[2])
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	return mi


func _glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = color_start
	return m
