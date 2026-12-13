extends SceneTree
## Compare local queries with the original exhaustive searches on actual map data.
const TRAILS = preload("res://scripts/forest_trails.gd")
const CARAVAN = preload("res://scripts/caravane_route_clearance.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _run() -> void:
	var world := load("res://scenes/world/open_world.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	for i in 8:
		await process_frame
	var river := world.get_node("StreamAudioEmitter")
	var fishing := world.get_node("StreamFishing")
	var rng := RandomNumberGenerator.new()
	rng.seed = 29172
	for segment in TRAILS.SEGMENTS:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		for offset: float in [0.0, 2.2, 3.85, 4.1]:
			var p := a.lerp(b, rng.randf()) + (b - a).orthogonal().normalized() * offset
			check(TRAILS.local_distance(p) == minf(4.0, TRAILS.distance_to_path(p)), "Trail at " + str(p))
			check(CARAVAN._grid.local_distance(p) == minf(4.0, CARAVAN.distance_to_loop(p)), "Caravan at " + str(p))
	for i in 96:
		var p: Vector3 = river.water_points[rng.randi_range(0, river.water_points.size() - 1)]
		p += Vector3(rng.randf_range(-18, 18), rng.randf_range(-1, 8), rng.randf_range(-18, 18))
		var best := INF
		var closest := Vector3.ZERO
		for point: Vector3 in river.water_points:
			var d := p.distance_squared_to(point)
			if d < best:
				closest = point
				best = d
		check(river._find_closest_point(p) == closest, "River audio at " + str(p))
	# Every reachable cast must be present in original order, even when the
	# nearest one is obstructed. Ray tests are unchanged.
	for i in 32:
		var p: Vector3 = fishing.water_points[rng.randi_range(0, fishing.water_points.size() - 1)]
		p += Vector3(rng.randf_range(-3, 3), 0.2, rng.randf_range(-3, 3))
		var key := Vector2i(floori(p.x / fishing.CELL), floori(p.z / fishing.CELL))
		var expected := PackedVector3Array()
		var actual := PackedVector3Array()
		for point: Vector3 in fishing.water_points:
			if p.distance_squared_to(point) < fishing.CAST_REACH * fishing.CAST_REACH:
				expected.append(point)
		for point: Vector3 in fishing._cast_cells.get(key, []):
			if p.distance_squared_to(point) < fishing.CAST_REACH * fishing.CAST_REACH:
				actual.append(point)
		check(expected == actual, "Fishing at " + str(p))
	var patches := world.get_node("CampGround") as Node3D
	var original := world.get_node("Sectors/Tile_02_vallee_des_sources/Art/Terrain") as MeshInstance3D
	var faces := original.mesh.get_faces()
	var remaining := {}
	for i in range(0, faces.size(), 3):
		var tri := [faces[i], faces[i+1], faces[i+2]]
		remaining[tri] = remaining.get(tri, 0) + 1
	for patch: MeshInstance3D in patches.get_children():
		check(patch.global_transform == original.global_transform, "Patch transform")
		check(patch.material_override == original.material_override, "Patch material")
		faces = patch.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var tri := [faces[i], faces[i+1], faces[i+2]]
			remaining[tri] = remaining.get(tri, 0) - 1
	check(remaining.values().all(func(count): return count == 0), "All terrain triangles, once each")
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.current = true
	var caravan := world.get_node("CaravaneCircuit")
	for p in [Vector3(16, 4, -53), Vector3(0, 4, 124), Vector3(16, 4, -53)]:
		camera.global_position = p
		for i in 3:
			await process_frame
		check(patches.visible == (p.z < 0.0) and patches.visible != original.visible, "Camp terrain handoff")
		for layer in ["wheels", "hooves"]:
			var sound: AudioStreamPlayer3D = caravan.get_audio_players()[layer]
			check(sound.stream_paused == (p.z > 0.0), "Distant audio " + layer)
	print("WORLD_LOCALITY failures=", failures)
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)
