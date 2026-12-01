extends Node3D
## Indikator cahaya serangan musuh (telegraph) ala game action modern (ZZZ-style):
## dipasang ke musuh yang sedang windup supaya pemain tahu serangan mau mendarat.
## - cincin cahaya di atas musuh: berdenyut makin cepat + makin terang,
## - cincin area di tanah: menyusut mendekati musuh (sinyal waktu serangan),
## - lampu (OmniLight3D) ikut berdenyut,
## - kilat terang tepat saat windup habis = momen serangan jatuh.
## Cara pakai (lihat dummy.gd _begin_windup): instantiate scenes/light_indicator.tscn,
## set `windup` supaya sinkron dengan windup musuh, add_child ke musuh.
## Sistemnya universal: enemy baru tinggal panggil di awal windup-nya.

@export var windup := 0.7                        ## durasi windup (samakan dgn windup musuh)
@export var color := Color(1.0, 0.2, 0.12, 1.0)   ## merah menyala (telegraph serangan)
@export var ring_height := 1.9                    ## tinggi cincin atas dari kaki musuh (meter)
@export var ring_radius := 1.35                   ## radius awal cincin tanah (area bahaya)
@export var flash_time := 0.22                    ## lama kilat saat serangan dilepas
@export var light_peak := 3.0                     ## energi lampu maksimum saat windup penuh

var _t := 0.0
var _dying := false
var _ring: MeshInstance3D
var _ground: MeshInstance3D
var _light: OmniLight3D
var _ring_mat: StandardMaterial3D
var _ground_mat: StandardMaterial3D


func _ready() -> void:
	# cincin atas: quad glow radial, billboard Y-fixed biar terlihat dari kamera
	_ring = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	_ring.mesh = quad
	_ring.position = Vector3(0, ring_height, 0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mat = _glow_mat(false)
	_ring.material_override = _ring_mat
	add_child(_ring)

	# cincin tanah: quad flat dengan tekstur ring radial (area serangan)
	_ground = MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(ring_radius * 2.0, ring_radius * 2.0)
	_ground.mesh = gq
	_ground.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	_ground.position = Vector3(0, 0.04, 0)
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_mat = _glow_mat(true)
	_ground.material_override = _ground_mat
	add_child(_ground)

	_light = OmniLight3D.new()
	_light.position = Vector3(0, ring_height * 0.55, 0)
	_light.light_color = color
	_light.light_energy = 0.0
	_light.omni_range = 4.0
	add_child(_light)


func _process(delta: float) -> void:
	if _dying:
		return
	_t += delta
	if _t < windup:
		var p := _t / windup
		# denyut makin cepat seiring windup (seperti detak jantung)
		var beat := 0.5 + 0.5 * sin(_t * TAU * (1.5 + 9.0 * p))
		_ring_mat.albedo_color = Color(color.r, color.g, color.b, lerpf(0.3, 1.0, p) * (0.35 + 0.65 * beat))
		_light.light_energy = (0.25 + light_peak * p) * (0.45 + 0.55 * beat)
		var s := 0.65 + 0.35 * p + 0.1 * beat
		_ring.scale = Vector3(s, s, s)
		# cincin tanah menyusut mendekati ukuran musuh: pemain bisa baca waktu serangan
		var g := lerpf(1.0, 0.42, p)
		_ground.scale = Vector3(g, g, 1.0)
		_ground_mat.albedo_color = Color(color.r, color.g, color.b, 0.25 + 0.45 * p * beat)
	elif _t < windup + flash_time:
		if _light.light_energy < 5.0:  # sekali di awal fase kilat
			_light.light_energy = 7.0
			_ring.scale = Vector3(1.5, 1.5, 1.5)
			_ground.scale = Vector3(0.55, 0.55, 1.0)
		var f := 1.0 - (_t - windup) / flash_time
		_ring_mat.albedo_color = Color(color.r, color.g, color.b, f)
		_ground_mat.albedo_color = Color(1.0, 0.9, 0.7, f * 0.9)
		_light.light_energy = 7.0 * f
	else:
		queue_free()


## Dipanggil musuh kalau serangan batal (kena stagger / mati): cahaya padam cepat.
func kill() -> void:
	if _dying:
		return
	_dying = true
	var tw := create_tween()
	tw.tween_property(_ring_mat, "albedo_color:a", 0.0, 0.15)
	tw.parallel().tween_property(_ground_mat, "albedo_color:a", 0.0, 0.15)
	tw.parallel().tween_property(_light, "light_energy", 0.0, 0.15)
	tw.tween_callback(queue_free)


func _glow_mat(ring: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _radial_tex(ring)
	m.albedo_color = color
	if not ring:  # cincin atas menghadap kamera (berputar di sumbu Y saja)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	return m


## Glow radial (untuk cincin atas) atau ring lembut (untuk cincin tanah),
## dibangun dari GradientTexture2D -- tanpa file tekstur eksternal.
func _radial_tex(ring: bool) -> GradientTexture2D:
	var grad := Gradient.new()
	if ring:
		grad.offsets = PackedFloat32Array([0.0, 0.52, 0.66, 0.82, 1.0])
		grad.colors = PackedColorArray([
			Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(1, 1, 1, 1),
			Color(1, 1, 1, 0.35), Color(0, 0, 0, 0)])
	else:
		grad.offsets = PackedFloat32Array([0.0, 0.66, 0.9, 1.0])
		grad.colors = PackedColorArray([
			Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.12), Color(0, 0, 0, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128
	tex.height = 128
	return tex
