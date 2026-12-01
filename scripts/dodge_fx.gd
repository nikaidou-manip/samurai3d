extends Node3D
## VFX "PERFECT DODGE": jejak partikel searah dash saat perfect dodge ke trigger.
## Berupa: kumpulan bola glow kecil yang tertinggal di jalur dash (trail),
## plus semburan konus di depan searah dash, plus lampu kecil.
## Node di-set yaw sesuai arah dash, jadi partikel selalu searah dash.

@export var duration := 0.45
@export var color := Color(0.55, 0.85, 1.0, 1.0)   ## biru es / cyan
@export var scale_all := 1.0

@export var yaw_deg := 0.0   ## arah hadap (diisi dari arah dash)

var _t := 0.0
var _light: OmniLight3D
var _particles: GPUParticles3D


func _ready() -> void:
	rotation.y = deg_to_rad(yaw_deg)

	_light = OmniLight3D.new()
	_light.position = Vector3(0, 1.0 * scale_all, 0)
	_light.light_color = color
	_light.light_energy = 2.5
	_light.omni_range = 3.0
	add_child(_light)

	# partikel trail: bola kecil keluar dari sepanjang sumbu dash ke belakang,
	# jatuh pelan, memudar -- seperti afterimage berpartikel.
	_particles = GPUParticles3D.new()
	_particles.amount = 36
	_particles.one_shot = true
	_particles.explosiveness = 1.0
	_particles.visibility_aabb = AABB(Vector3(-1.0, 0.0, -1.0), Vector3(2.0, 3.0, 6.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.2, 0.5, 1.8) * scale_all  # memanjang searah dash (Z lokal)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0, 1.5, 0)   # mengambang naik pelan (bukan jatuh)
	pm.scale_min = 0.4
	pm.scale_max = 0.9
	_particles.process_material = pm
	_particles.draw_pass_1 = _puff_mesh()
	add_child(_particles)

	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	var f := clampf(_t / duration, 0.0, 1.0)
	_light.light_energy = 2.5 * (1.0 - f)
	if _t >= duration + 0.6:  # kasih waktu partikel habis
		queue_free()


## Bola glow lembut untuk partikel jejak.
func _puff_mesh() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.09 * scale_all
	mesh.height = 0.18 * scale_all
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.7)
	mesh.material = mat
	return mesh
