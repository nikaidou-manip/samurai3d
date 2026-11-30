extends Node3D
## Spawner slime: munculin slime di posisi acak di sekitar node ini.

@export var scene_slime: PackedScene   # tarik scenes/dummy.tscn ke sini
@export var jumlah_min := 4            # jumlah slime minimum tiap mulai game
@export var jumlah_max := 8            # maksimum
@export var radius_spawn := 45.0       # jarak spawn terjauh dari node ini
@export var jarak_dari_player := 12.0  # jangan spawn kegedean deket player
@export var tinggi_raycast := 60.0     # ketinggian ray nyari tanah

func _ready() -> void:
	# tunggu 1 frame fisika biar collision tanah siap
	await get_tree().physics_frame
	_spawn_semua()

func _spawn_semua() -> void:
	if scene_slime == null:
		push_error("[slime spawner] Field Scene Slime masih kosong!")
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var jumlah := randi_range(jumlah_min, jumlah_max)
	var jadi := 0
	var nyoba := 0
	while jadi < jumlah and nyoba < jumlah * 10:
		nyoba += 1
		var coba := Vector3(
			global_position.x + randf_range(-radius_spawn, radius_spawn),
			global_position.y + tinggi_raycast,
			global_position.z + randf_range(-radius_spawn, radius_spawn))
		if player != null:
			var jarak := Vector2(coba.x - player.global_position.x,
					coba.z - player.global_position.z).length()
			if jarak < jarak_dari_player:
				continue
		var hasil := _cari_tanah(coba)
		if hasil.is_empty():
			continue
		var tanah := hasil["position"] as Vector3
		var slime: Node3D = scene_slime.instantiate()
		add_child(slime)
		slime.global_position = tanah + Vector3.UP * 0.3
		slime.set("_spawn", slime.global_position)  # biar respawn balik ke titik ini
		jadi += 1
	print("[slime spawner] Spawn ", jadi, " slime")

func _cari_tanah(dari: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
			dari, dari + Vector3(0, -tinggi_raycast * 2.0, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(query)
