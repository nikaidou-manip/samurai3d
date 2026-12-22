extends RefCounted
## VFX tipis serangan boss: tebasan melengkung dari tangan, garis angin, dan cincin angin.
## Semua dibangun lewat kode (tanpa mesh/tekstur) dan hilang sendiri dalam < 0.5 detik.
## Warna mengikuti jenis serangan: KUNING = bisa parry/dodge, MERAH = hanya dodge.

const SHADER := preload("res://shaders/boss_slash.gdshader")
const COL_PARRY := Color(1.0, 0.84, 0.28)
const COL_DODGE := Color(1.0, 0.24, 0.14)


static func color_for(parryable: bool) -> Color:
	return COL_PARRY if parryable else COL_DODGE


static func _material(color: Color, trail: float, progress: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("trail", trail)
	m.set_shader_parameter("progress", progress)
	m.set_shader_parameter("fade", 1.0)
	return m


static func _finish(holder: Node3D, mat: ShaderMaterial, sweep: float, life: float, expand_to := 0.0) -> void:
	var tw := holder.create_tween()
	if expand_to > 0.0:
		tw.set_parallel(true)
		tw.tween_property(holder, "scale", Vector3(expand_to, 1.0, expand_to), life).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "shader_parameter/fade", 0.0, life)
		tw.chain().tween_callback(holder.queue_free)
		return
	tw.tween_property(mat, "shader_parameter/progress", 1.2, sweep)
	tw.tween_property(mat, "shader_parameter/fade", 0.0, maxf(life - sweep, 0.05))
	tw.tween_callback(holder.queue_free)


## Tebasan melengkung TIPIS yang menghadap arah serangan (terlihat dari belakang player).
## center = pusat tebasan (biasanya posisi tangan), yaw = arah serang, tilt = kemiringan (derajat).
static func slash(parent: Node, center: Vector3, yaw: float, length: float, width: float,
		tilt_deg: float, color: Color, life := 0.34) -> void:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = center
	holder.rotation.y = yaw
	var mi := MeshInstance3D.new()
	mi.mesh = _slash_mesh(length, length * 0.16, width)
	mi.rotation.z = deg_to_rad(tilt_deg)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _material(color, 0.6, 0.0)
	mi.material_override = mat
	holder.add_child(mi)
	_finish(holder, mat, 0.13, life)


static func _slash_mesh(length: float, bulge: float, width: float, segs := 28) -> ArrayMesh:
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in segs + 1:
		var u := float(i) / float(segs)
		var x := (u - 0.5) * length
		var y := bulge * (1.0 - pow(2.0 * u - 1.0, 2.0))
		var dydu := -4.0 * bulge * (2.0 * u - 1.0)
		var n := Vector2(-dydu, length).normalized()
		var w := width * pow(maxf(sin(PI * u), 0.0), 0.6) + 0.004
		verts.append(Vector3(x - n.x * w * 0.5, y - n.y * w * 0.5, 0.0))
		verts.append(Vector3(x + n.x * w * 0.5, y + n.y * w * 0.5, 0.0))
		cols.append(Color(u, 0.0, 0.0, 1.0))
		cols.append(Color(u, 1.0, 0.0, 1.0))
	for i in segs:
		var k := i * 2
		idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	return _build(verts, cols, idx)


## Garis angin tipis (bentuk silang supaya terlihat dari segala arah) yang melesat searah serangan.
static func wind_streaks(parent: Node, origin: Vector3, dir: Vector3, count: int, length: float,
		spread: float, color: Color, life := 0.3) -> void:
	var d := Vector3(dir.x, 0.0, dir.z).normalized()
	if d.length() < 0.01:
		return
	var right := d.cross(Vector3.UP).normalized()
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = origin
	holder.rotation.y = atan2(-d.x, -d.z)
	var mat := _material(color.lerp(Color.WHITE, 0.35), 0.5, 0.0)
	for i in count:
		var mi := MeshInstance3D.new()
		var l := length * randf_range(0.7, 1.15)
		mi.mesh = _streak_mesh(l, randf_range(0.04, 0.07))
		mi.position = Vector3(randf_range(-spread, spread), randf_range(-spread * 0.45, spread * 0.45), -randf_range(0.0, 1.2))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = mat
		holder.add_child(mi)
	_finish(holder, mat, 0.2, life)


static func _streak_mesh(length: float, width: float, segs := 6) -> ArrayMesh:
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for plane in 2:
		var base := verts.size()
		for i in segs + 1:
			var u := float(i) / float(segs)
			var w := width * sin(PI * u) + 0.003
			var p := Vector3(0.0, 0.0, -u * length)
			var off := Vector3(w * 0.5, 0.0, 0.0) if plane == 0 else Vector3(0.0, w * 0.5, 0.0)
			verts.append(p - off)
			verts.append(p + off)
			cols.append(Color(u, 0.0, 0.0, 1.0))
			cols.append(Color(u, 1.0, 0.0, 1.0))
		for i in segs:
			var k := base + i * 2
			idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	return _build(verts, cols, idx)


## Cincin angin tipis di tanah yang melebar (serangan area / lompat banting).
static func wind_ring(parent: Node, center: Vector3, radius: float, width: float, color: Color, life := 0.4) -> void:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = center
	holder.scale = Vector3(0.35, 1.0, 0.35)
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh(radius, width)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _material(color, 1.0, 1.0)
	mi.material_override = mat
	holder.add_child(mi)
	_finish(holder, mat, 0.0, life, 1.0)


static func _ring_mesh(radius: float, width: float, segs := 56) -> ArrayMesh:
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in segs + 1:
		var a := TAU * float(i) / float(segs)
		var dir := Vector3(sin(a), 0.0, cos(a))
		verts.append(dir * (radius - width * 0.5))
		verts.append(dir * (radius + width * 0.5))
		cols.append(Color(1.0, 0.0, 0.0, 1.0))
		cols.append(Color(1.0, 1.0, 0.0, 1.0))
	for i in segs:
		var k := i * 2
		idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	return _build(verts, cols, idx)


static func _build(verts: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
