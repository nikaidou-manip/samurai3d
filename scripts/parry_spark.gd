extends Node3D
## VFX "PERFECT PARRY": percikan/ledakan kecil di depan player saat parry sukses.
## Terdiri dari: cincin flash yang melebar searah hadapan, garis-garis percikan
## radial pendek, partikel kecil meledak keluar, dan lampu kilat.
## Fokus visual di depan (arah parry) seperti dua pedang bertabrakan.

@export var duration := 0.4
@export var color := Color(1.0, 0.97, 0.75, 1.0)   ## emas terang
@export var scale_all := 1.0

var _t := 0.0
var _flash_ring: MeshInstance3D
var _light: OmniLight3D
var _particles: GPUParticles3D
var _ring_mat: StandardMaterial3D
var _sparks: Array[MeshInstance3D] = []


func _ready() -> void:
	rotation.y = deg_to_rad(yaw_deg)

	# cincin flash: quad glow radial, horizontal, melebar ke arah hadapan
	_flash_ring = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.4, 1.4) * scale_all
	_flash_ring.mesh = quad
	_flash_ring.position = Vector3(0, 1.1 * scale_all, 0.5 * scale_all)
	_flash_ring.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	_flash_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mat = _glow_mat()
	_flash_ring.material_override = _ring_mat
	add_child(_flash_ring)

	# garis percikan: quads kecil memancar radial (seperti bunga api)
	for i in 10:
		var ang := TAU * i / 10.0
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.55, 0.055) * scale_all
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, 1.1 * scale_all, 0.5 * scale_all)
		mi.rotation = Vector3(PI / 2.0, ang, 0.0)  # flat, arah radial
		var m := _glow_mat()
		m.albedo_color = color
		mi.material_override = m
		add_child(mi)
		_sparks.append(mi)

	_light = OmniLight3D.new()
	_light.position = Vector3(0, 1.1 * scale_all, 0.6 * scale_all)
	_light.light_color = color
	_light.light_energy = 5.0
	_light.omni_range = 3.5
	add_child(_light)

	_particles = _make_particles()
	add_child(_particles)

	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	var f := clampf(_t / duration, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - f, 2.5)  # melebar cepat lalu melambat
	# cincin flash melebar
	var s := 0.4 + 1.1 * eased
	_flash_ring.scale = Vector3(s, s, 1.0)
	_ring_mat.albedo_color = Color(color.r, color.g, color.b, 1.0 - f)
	# garis percikan memancar keluar + memudar
	for i in _sparks.size():
		var ang := TAU * i / float(_sparks.size())
		var r := 0.25 + 0.85 * eased
		var mi := _sparks[i]
		var mat := mi.material_override as StandardMaterial3D
		mat.albedo_color = Color(color.r, color.g, color.b, (1.0 - f) * 0.8)
		mi.scale = Vector3(1.0, 1.0 - 0.5 * f, 1.0)
		mi.position = Vector3(0, 1.1 * scale_all, 0.5 * scale_all) + Vector3(sin(ang), 0, cos(ang)) * r * scale_all
	_light.light_energy = 5.0 * (1.0 - f)
	if _t >= duration + 0.1:
		queue_free()


@export var yaw_deg := 0.0  ## arah hadap (diisi dari player.facing)

func _glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _spark_tex()
	m.albedo_color = color
	return m


## Tekstur percikan lembut (glow radial) dibuat dari GradientTexture2D.
func _spark_tex() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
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


## Partikel kecil (bola glow) meledak keluar dari titik parry lalu padam.
func _make_particles() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 24
	p.one_shot = true
	p.explosiveness = 1.0
	p.visibility_aabb = AABB(Vector3(-2.0, -1.0, -2.0), Vector3(4.0, 4.0, 4.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.12
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 2.5
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -4, 0)
	pm.scale_min = 0.3
	pm.scale_max = 0.5
	p.process_material = pm
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	mesh.material = mat
	p.draw_pass_1 = mesh
	return p
