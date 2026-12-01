extends Node3D
## Telegraph serangan musuh ala ZENLESS ZONE ZERO: satu GARIS LANCIP horizontal
## memanjang di ketinggian musuh. Makin dekat waktu serangan, garis makin
## MENYEMPIT KE TENGAH (menyusut dari kedua ujung sampai nyaris jadi titik),
## warna bergeser kuning -> merah, denyut makin cepat; saat serangan jatuh:
## kilat putih sekejap lalu hilang. Menghadap kamera (billboard sumbu Y).
## Cara pakai sama seperti sebelumnya (lihat dummy.gd _begin_windup):
## instantiate scenes/light_indicator.tscn, set `windup` sesuai windup musuh.
## Sistemnya universal: enemy baru tinggal panggil di awal windup-nya.

@export var windup := 0.7                         ## durasi windup (samakan dgn windup musuh)
@export var color_start := Color(1.0, 0.85, 0.2, 1.0)   ## kuning terang (awal warning ala ZZZ)
@export var color_end := Color(1.0, 0.12, 0.05, 1.0)    ## merah menyala (momen bahaya)
@export var line_height := 1.6                    ## tinggi garis dari kaki musuh (meter)
@export var line_length := 2.6                    ## panjang garis awal sebelum menyusut (meter)
@export var line_width := 0.22                    ## lebar badan garis di bagian tengah (meter)
@export var shrink_frac := 0.94                   ## berapa banyak panjang yang menyusut (0.94 = sisa 6%)
@export var flash_time := 0.18                    ## lama kilat putih saat serangan dilepas
@export var light_peak := 3.0                     ## energi lampu maksimum saat windup penuh

var _t := 0.0
var _dying := false
var _flashed := false
var _blade: MeshInstance3D
var _core: MeshInstance3D
var _light: OmniLight3D
var _blade_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D


func _ready() -> void:
	# garis utama (bilah lancip dua ujung), menghadap kamera lewat billboard
	_blade_mat = _glow_mat()
	_blade = _make_line(line_length, line_width, _blade_mat)
	_blade.position = Vector3(0, line_height, 0)
	add_child(_blade)

	# inti putih tipis di dalam garis (hot core biar terbaca sebagai "slash line")
	_core_mat = _glow_mat()
	_core_mat.albedo_color = Color.WHITE
	_core = _make_line(line_length, line_width * 0.45, _core_mat)
	_core.position = _blade.position
	add_child(_core)

	_light = OmniLight3D.new()
	_light.position = Vector3(0, line_height, 0)
	_light.light_color = color_start
	_light.light_energy = 0.0
	_light.omni_range = 4.0
	add_child(_light)


func _process(delta: float) -> void:
	if _dying:
		return
	_t += delta
	var dur := maxf(windup, 0.01)
	if _t < dur:
		var p := _t / dur
		var e := pow(p, 1.25)          # menyusut makin cepat menjelang strike
		var shrink := 1.0 - shrink_frac * e   # 1.0 -> sisa tipis di tengah
		var beat := 0.5 + 0.5 * sin(_t * TAU * (1.5 + 10.0 * p))   # denyut makin ngebut
		var col := color_start.lerp(color_end, p)
		_blade.scale = Vector3(shrink, 1.0 - 0.45 * e, 1.0)
		_core.scale = _blade.scale
		_blade_mat.albedo_color = Color(col.r, col.g, col.b, (0.5 + 0.5 * p) * (0.55 + 0.45 * beat))
		_core_mat.albedo_color = Color(1.0, 1.0, 1.0, (0.35 + 0.55 * p) * (0.55 + 0.45 * beat))
		_light.light_color = col
		_light.light_energy = (0.2 + light_peak * p) * (0.5 + 0.5 * beat)
	elif _t < dur + flash_time:
		if not _flashed:   # sekali di awal fase kilat: garis "meledik" penuh
			_flashed = true
			_blade.scale = Vector3(1.35, 1.6, 1.0)
			_core.scale = Vector3(1.35, 1.6, 1.0)
			_light.light_color = Color.WHITE
		var f := 1.0 - (_t - dur) / flash_time
		_blade_mat.albedo_color = Color(1.0, 1.0, 0.95, f)
		_core_mat.albedo_color = Color(1.0, 1.0, 1.0, f)
		_light.light_energy = 6.0 * f
	else:
		queue_free()


## Dipanggil musuh kalau serangan batal (kena stagger / mati): cahaya padam cepat.
func kill() -> void:
	if _dying:
		return
	_dying = true
	var tw := create_tween()
	tw.tween_property(_blade_mat, "albedo_color:a", 0.0, 0.15)
	tw.parallel().tween_property(_core_mat, "albedo_color:a", 0.0, 0.15)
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
	# dua segitiga membentuk belah ketupat memanjang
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
