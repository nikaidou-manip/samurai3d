extends Node3D
## Dipasang di node `forest` (instance scene.gltf pine_forest_at_sunset) pada main.tscn.
##
## Saat game mulai, script ini menelusuri SEMUA mesh di bawah node ini lalu:
##   1. membuat collision pohon (silinder di batang) dan batu (convex hull), tanpa perlu
##      "Create Collision" satu per satu di editor;
##   2. memasang shader angin (shaders/foliage_wind.gdshader) pada material daun.
##
## Jenis mesh dikenali dari nama material / nama texture (branches, leaves, rock, grass, ...),
## lalu dari nama node. Tanah (terrain) sengaja dilewati karena sudah punya collision sendiri.
## Lihat hasilnya di Output saat game jalan (print_report), dan di editor nyalakan
## Debug > Visible Collision Shapes untuk melihat bentuk collision-nya.

enum Kind { NONE, GROUND, FOLIAGE, TRUNK, ROCK }

const WIND_SHADER := preload("res://shaders/foliage_wind.gdshader")

# Urutan pengecekan penting: texture daun ("...foliage_maple-bark-old...") juga mengandung kata
# "bark", jadi daun harus dicek lebih dulu daripada batang.
const FOLIAGE_WORDS: PackedStringArray = ["leaves", "leaf", "foliage", "needle"]
const TRUNK_WORDS: PackedStringArray = ["branches", "branch", "bark", "trunk"]
const ROCK_WORDS: PackedStringArray = ["rock", "stone", "boulder", "cliff"]
const GROUND_WORDS: PackedStringArray = ["ground", "terrain", "grass", "dirt", "soil", "mud", "moss"]

@export_group("Collision")
@export var generate_collision := true
## Layer fisika untuk collision baru. Player & musuh memakai mask 3 (layer 1 dan 2).
@export_flags_3d_physics var collision_layer_bits := 1
## Radius silinder = radius batang di mesh x nilai ini.
@export_range(0.3, 1.5, 0.05) var trunk_radius_scale := 0.9
@export var trunk_min_radius := 0.12
@export var trunk_max_radius := 2.5
## Tinggi maksimum silinder batang (meter). Bagian atas pohon yang tidak terjangkau tidak perlu collision.
@export var trunk_max_height := 6.0
## Batu yang ukurannya lebih besar dari ini (meter) memakai trimesh, bukan convex hull.
@export var rock_convex_max_size := 8.0
## true: semua batu pakai trimesh (lebih presisi untuk batu cekung, lebih berat).
@export var rock_use_trimesh := false
@export var rock_hull_max_points := 1200
## Kalau satu mesh ternyata gabungan banyak pohon (lebar > nilai ini), batangnya pakai trimesh.
@export var merged_mesh_extent := 20.0

@export_group("Wind (shader daun)")
@export var wind_enabled := true
@export var wind_strength := 0.12
@export var wind_speed := 1.2
@export var wind_direction := Vector2(1.0, 0.35)
## Tinggi (meter) di mana goyangan mencapai maksimum.
@export var wind_height_ref := 8.0

@export_group("Debug")
@export var print_report := true

var _trunk_body: StaticBody3D
var _trunk_shape_cache: Dictionary = {}   # "r|h" -> CylinderShape3D
var _trunk_info_cache: Dictionary = {}    # key -> TrunkInfo
var _rock_shape_cache: Dictionary = {}    # key -> Shape3D
var _wind_cache: Dictionary = {}          # Material -> ShaderMaterial
var _stats := {"trunks": 0, "trunks_trimesh": 0, "rocks": 0, "rocks_trimesh": 0,
		"foliage_surfaces": 0, "skipped_has_collision": 0}
var _unclassified: Dictionary = {}


class TrunkInfo:
	var valid := false
	var base := Vector3.ZERO   # titik dasar batang (koordinat lokal mesh)
	var radius := 0.0          # radius lokal
	var height := 0.0          # tinggi lokal
	var extent := 0.0          # lebar horizontal seluruh vertex (deteksi mesh gabungan)


func _ready() -> void:
	if generate_collision:
		_trunk_body = StaticBody3D.new()
		_trunk_body.name = "AutoTrunkCollision"
		_trunk_body.top_level = true          # transform dunia = identitas, apa pun induknya
		_trunk_body.collision_layer = collision_layer_bits
		_trunk_body.collision_mask = 0
		add_child(_trunk_body)

	# Kumpulkan dulu, baru proses, supaya body yang kita tambahkan tidak ikut tertelusuri.
	var meshes: Array[MeshInstance3D] = []
	var multis: Array[MultiMeshInstance3D] = []
	_collect(self, meshes, multis)
	for mi in meshes:
		_process_mesh_instance(mi)
	for mmi in multis:
		_process_multimesh(mmi)

	if print_report:
		_print_report(meshes.size(), multis.size())


# --------------------------------------------------------------------------- penelusuran

func _collect(n: Node, meshes: Array[MeshInstance3D], multis: Array[MultiMeshInstance3D]) -> void:
	for c in n.get_children():
		if c == _trunk_body:
			continue
		if c is MeshInstance3D:
			meshes.append(c)
		elif c is MultiMeshInstance3D:
			multis.append(c)
		_collect(c, meshes, multis)


func _process_mesh_instance(mi: MeshInstance3D) -> void:
	var mesh := mi.mesh
	if mesh == null:
		return

	# surface -> jenis
	var by_kind := {Kind.FOLIAGE: [], Kind.TRUNK: [], Kind.ROCK: []}
	var has_any := false
	for s in mesh.get_surface_count():
		var kind := _classify(mi, mesh, s, mi.get_active_material(s))
		if by_kind.has(kind):
			by_kind[kind].append(s)
			has_any = true
		elif kind == Kind.NONE:
			_unclassified[_node_label(mi)] = true

	if not has_any:
		return

	if wind_enabled:
		for s in by_kind[Kind.FOLIAGE]:
			_apply_wind(mi, s)

	if not generate_collision:
		return
	if _has_collision(mi):
		_stats.skipped_has_collision += 1
		return

	if not by_kind[Kind.TRUNK].is_empty():
		_make_trunk_collision(mesh, by_kind[Kind.TRUNK], mi.global_transform, mi)
	if not by_kind[Kind.ROCK].is_empty():
		_make_rock_collision(mi, mesh, by_kind[Kind.ROCK], Transform3D.IDENTITY)


func _process_multimesh(mmi: MultiMeshInstance3D) -> void:
	var mm := mmi.multimesh
	if mm == null or mm.mesh == null:
		return
	var mesh := mm.mesh
	var by_kind := {Kind.FOLIAGE: [], Kind.TRUNK: [], Kind.ROCK: []}
	for s in mesh.get_surface_count():
		var kind := _classify(mmi, mesh, s, mesh.surface_get_material(s))
		if by_kind.has(kind):
			by_kind[kind].append(s)
	if wind_enabled and mesh is ArrayMesh:
		for s in by_kind[Kind.FOLIAGE]:
			var src := mesh.surface_get_material(s)
			if src != null:
				(mesh as ArrayMesh).surface_set_material(s, _wind_material(src))
				_stats.foliage_surfaces += 1
	if not generate_collision or _has_collision(mmi):
		return
	for i in mm.instance_count:
		var local_xf := mm.get_instance_transform(i)
		if not by_kind[Kind.TRUNK].is_empty():
			_make_trunk_collision(mesh, by_kind[Kind.TRUNK], mmi.global_transform * local_xf, mmi)
		if not by_kind[Kind.ROCK].is_empty():
			_make_rock_collision(mmi, mesh, by_kind[Kind.ROCK], local_xf)


func _has_collision(n: Node) -> bool:
	for c in n.get_children():
		if c is CollisionObject3D:
			return true
	return false


# --------------------------------------------------------------------------- klasifikasi

func _classify(node: Node, mesh: Mesh, surf: int, mat: Material) -> Kind:
	# 1) dari material / texture (paling bisa dipercaya)
	var k := _kind_from_text(_material_text(mat))
	if k != Kind.NONE:
		return k
	# 2) dari nama surface / mesh / node dan dua induknya
	var t: String = mesh.resource_name.to_lower() + " " + node.name.to_lower()
	if mesh is ArrayMesh:
		t += " " + (mesh as ArrayMesh).surface_get_name(surf).to_lower()
	var p := node.get_parent()
	for i in 2:
		if p == null:
			break
		t += " " + p.name.to_lower()
		p = p.get_parent()
	return _kind_from_text(t)


func _kind_from_text(t: String) -> Kind:
	if t.strip_edges().is_empty():
		return Kind.NONE
	if _has_word(t, FOLIAGE_WORDS):
		return Kind.FOLIAGE
	if _has_word(t, TRUNK_WORDS):
		return Kind.TRUNK
	if _has_word(t, ROCK_WORDS):
		return Kind.ROCK
	if _has_word(t, GROUND_WORDS):
		return Kind.GROUND
	return Kind.NONE


func _has_word(t: String, words: PackedStringArray) -> bool:
	for w in words:
		if t.contains(w):
			return true
	return false


func _material_text(mat: Material) -> String:
	if mat == null:
		return ""
	var t := mat.resource_name.to_lower()
	if mat is BaseMaterial3D:
		var tex := (mat as BaseMaterial3D).albedo_texture
		if tex != null:
			t += " " + tex.resource_path.get_file().to_lower() + " " + tex.resource_name.to_lower()
	return t


func _node_label(n: Node) -> String:
	var parent := n.get_parent()
	return (parent.name + "/" if parent else "") + n.name


# --------------------------------------------------------------------------- collision batang

func _make_trunk_collision(mesh: Mesh, surfs: Array, xf: Transform3D, parent_for_trimesh: Node3D) -> void:
	var up_local := (xf.basis.inverse() * Vector3.UP).normalized()
	var key := "%d|%s|%d,%d,%d" % [mesh.get_instance_id(), str(surfs), roundi(up_local.x * 100.0), roundi(up_local.y * 100.0), roundi(up_local.z * 100.0)]
	var info: TrunkInfo = _trunk_info_cache.get(key)
	if info == null:
		info = _compute_trunk_info(mesh, surfs, up_local)
		_trunk_info_cache[key] = info
	if not info.valid:
		return

	var sc := xf.basis.get_scale().abs()
	var s := (sc.x + sc.y + sc.z) / 3.0

	# Mesh gabungan (banyak pohon jadi satu): silinder tunggal tidak cocok -> trimesh batang saja.
	if info.extent * s > merged_mesh_extent:
		if parent_for_trimesh is MeshInstance3D:
			_make_trimesh_body(parent_for_trimesh, mesh, surfs, Transform3D.IDENTITY, "AutoTrunkTrimesh")
			_stats.trunks_trimesh += 1
		return

	var radius := clampf(info.radius * s * trunk_radius_scale, trunk_min_radius, trunk_max_radius)
	var height := clampf(info.height * s, 0.5, trunk_max_height)
	var base_world := xf * info.base
	var center := base_world + Vector3.UP * (height * 0.5)

	var skey := "%.2f|%.1f" % [radius, height]
	var shape: CylinderShape3D = _trunk_shape_cache.get(skey)
	if shape == null:
		shape = CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		_trunk_shape_cache[skey] = shape

	var cs := CollisionShape3D.new()
	cs.shape = shape
	_trunk_body.add_child(cs)
	cs.global_position = center
	_stats.trunks += 1


func _compute_trunk_info(mesh: Mesh, surfs: Array, up: Vector3) -> TrunkInfo:
	var info := TrunkInfo.new()
	var pts := PackedVector3Array()
	for s in surfs:
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arr := mesh.surface_get_arrays(s)
		var v: Variant = arr[Mesh.ARRAY_VERTEX]
		if v is PackedVector3Array:
			pts.append_array(v)
	var n := pts.size()
	if n < 3:
		return info

	var hs := PackedFloat32Array()
	hs.resize(n)
	var h_min := INF
	var h_max := -INF
	var centroid_w := Vector3.ZERO
	for i in n:
		var h := pts[i].dot(up)
		hs[i] = h
		h_min = minf(h_min, h)
		h_max = maxf(h_max, h)
		centroid_w += pts[i] - up * h
	centroid_w /= float(n)

	var extent := 0.0
	for i in n:
		extent = maxf(extent, ((pts[i] - up * hs[i]) - centroid_w).length())

	var rng := h_max - h_min
	if rng <= 0.0001:
		return info

	# ambil irisan paling bawah (dasar batang) untuk mengukur pusat & radius
	var frac := 0.10
	var sum_w := Vector3.ZERO
	var cnt := 0
	var thr := h_min + rng * frac
	while cnt < 6 and frac <= 0.5:
		thr = h_min + rng * frac
		sum_w = Vector3.ZERO
		cnt = 0
		for i in n:
			if hs[i] <= thr:
				sum_w += pts[i] - up * hs[i]
				cnt += 1
		frac += 0.1
	if cnt < 3:
		return info
	var center_w := sum_w / float(cnt)
	var sum_r := 0.0
	for i in n:
		if hs[i] <= thr:
			sum_r += ((pts[i] - up * hs[i]) - center_w).length()

	info.valid = true
	info.base = center_w + up * h_min
	info.radius = sum_r / float(cnt)
	info.height = rng
	info.extent = extent
	return info


# --------------------------------------------------------------------------- collision batu

func _make_rock_collision(parent: Node3D, mesh: Mesh, surfs: Array, local_xf: Transform3D) -> void:
	var key := "%d|%s" % [mesh.get_instance_id(), str(surfs)]
	var shape: Shape3D = _rock_shape_cache.get(key)
	var used_trimesh := false
	if shape == null:
		var pts := _surface_points(mesh, surfs)
		if pts.size() < 4:
			return
		var aabb := AABB(pts[0], Vector3.ZERO)
		for p in pts:
			aabb = aabb.expand(p)
		var world_size := aabb.size.length() * parent.global_transform.basis.get_scale().abs().x
		if rock_use_trimesh or world_size > rock_convex_max_size:
			var faces := _surface_faces(mesh, surfs)
			if faces.size() < 3:
				return
			var tri := ConcavePolygonShape3D.new()
			tri.set_faces(faces)
			shape = tri
			used_trimesh = true
		else:
			var hull := ConvexPolygonShape3D.new()
			hull.points = _subsample(pts, rock_hull_max_points)
			shape = hull
		_rock_shape_cache[key] = shape
	else:
		used_trimesh = shape is ConcavePolygonShape3D

	var body := StaticBody3D.new()
	body.name = "AutoRockBody"
	body.collision_layer = collision_layer_bits
	body.collision_mask = 0
	body.transform = local_xf
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	_stats.rocks += 1
	if used_trimesh:
		_stats.rocks_trimesh += 1


func _make_trimesh_body(parent: Node3D, mesh: Mesh, surfs: Array, xf: Transform3D, body_name: String) -> void:
	var key := "tri|%d|%s" % [mesh.get_instance_id(), str(surfs)]
	var shape: Shape3D = _rock_shape_cache.get(key)
	if shape == null:
		var faces := _surface_faces(mesh, surfs)
		if faces.size() < 3:
			return
		var tri := ConcavePolygonShape3D.new()
		tri.set_faces(faces)
		shape = tri
		_rock_shape_cache[key] = shape
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = collision_layer_bits
	body.collision_mask = 0
	body.transform = xf
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)


# --------------------------------------------------------------------------- util geometri

func _surface_points(mesh: Mesh, surfs: Array) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for s in surfs:
		var arr := mesh.surface_get_arrays(s)
		var v: Variant = arr[Mesh.ARRAY_VERTEX]
		if v is PackedVector3Array:
			pts.append_array(v)
	return pts


func _surface_faces(mesh: Mesh, surfs: Array) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for s in surfs:
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arr := mesh.surface_get_arrays(s)
		var v: Variant = arr[Mesh.ARRAY_VERTEX]
		if not (v is PackedVector3Array):
			continue
		var verts: PackedVector3Array = v
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			for i in (idx as PackedInt32Array):
				faces.append(verts[i])
		else:
			faces.append_array(verts)
	return faces


func _subsample(pts: PackedVector3Array, max_points: int) -> PackedVector3Array:
	if pts.size() <= max_points:
		return pts
	var out := PackedVector3Array()
	var step := float(pts.size()) / float(max_points)
	var f := 0.0
	while int(f) < pts.size():
		out.append(pts[int(f)])
		f += step
	return out


# --------------------------------------------------------------------------- shader angin

func _apply_wind(mi: MeshInstance3D, surf: int) -> void:
	var src := mi.get_active_material(surf)
	if src == null or src is ShaderMaterial:
		return
	mi.set_surface_override_material(surf, _wind_material(src))
	_stats.foliage_surfaces += 1


func _wind_material(src: Material) -> ShaderMaterial:
	if _wind_cache.has(src):
		return _wind_cache[src]
	if src is ShaderMaterial:
		return src
	var sm := ShaderMaterial.new()
	sm.shader = WIND_SHADER
	if src is BaseMaterial3D:
		var b := src as BaseMaterial3D
		sm.set_shader_parameter("albedo_texture", b.albedo_texture)
		sm.set_shader_parameter("albedo_color", b.albedo_color)
		sm.set_shader_parameter("roughness", b.roughness)
		if b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			sm.set_shader_parameter("alpha_cutoff", b.alpha_scissor_threshold)
	sm.set_shader_parameter("wind_strength", wind_strength)
	sm.set_shader_parameter("wind_speed", wind_speed)
	sm.set_shader_parameter("wind_direction", wind_direction)
	sm.set_shader_parameter("height_ref", wind_height_ref)
	_wind_cache[src] = sm
	return sm


# --------------------------------------------------------------------------- laporan

func _print_report(mesh_count: int, multi_count: int) -> void:
	print("[ForestSetup] mesh=%d multimesh=%d | collision batang=%d (trimesh=%d), batu=%d (trimesh=%d), dilewati(sudah punya collision)=%d | permukaan daun ber-shader=%d" % [
			mesh_count, multi_count, _stats.trunks, _stats.trunks_trimesh, _stats.rocks, _stats.rocks_trimesh,
			_stats.skipped_has_collision, _stats.foliage_surfaces])
	if not _unclassified.is_empty():
		var names: Array = _unclassified.keys()
		names.sort()
		print("[ForestSetup] mesh tak dikenali (tanpa collision): ", names.slice(0, 10), " ... total ", names.size())
