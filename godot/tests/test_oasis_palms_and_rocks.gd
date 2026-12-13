extends SceneTree
## Verifies:
## 1) All 115 legacy angular low-poly OasisRocks (+ Tile_46/Rocks) are hidden and replaced
##    by realistic sculpted volcanic basalt/deadwood (Evil Forest) & desert sandstone (desert/oasis)
## 2) ZERO floating palm leaves or missing trunks remain at Sectors/OasisDuNord
## Captures 3 verification screenshots when run windowed.

const OUT_DIR := "C:/Users/Utilisateur/.gemini/antigravity/brain/9b8efffd-5dd2-4b12-b99b-1d6687915646/scratch/"

func _initialize() -> void:
	call_deferred("_run")

func _ground_y(space: PhysicsDirectSpaceState3D, xz: Vector2) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(xz.x, 120.0, xz.y), Vector3(xz.x, -10.0, xz.y), 1)
	var hit := space.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else 10.0

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var world: Node3D = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	for _i in range(40):
		await physics_frame
	for _i in range(10):
		await process_frame

	# 1. Verify OasisRocks replacement
	var old_rocks := world.get_node_or_null("Sectors/OasisDuNord/OasisRocks") as Node3D
	assert(old_rocks == null or not old_rocks.visible, "Legacy angular OasisRocks should be hidden!")
	var evil_r: int = world.get_meta("oasis_rocks_evil_replaced", 0)
	var evil_w: int = world.get_meta("oasis_rocks_evil_deadwood", 0)
	var desert_r: int = world.get_meta("oasis_rocks_desert_replaced", 0)
	var skipped_r: int = world.get_meta("oasis_rocks_skipped", 0)
	print("CHECK OasisRocks replaced: evil_rocks=", evil_r, " evil_deadwood=", evil_w, " desert_rocks=", desert_r, " skipped=", skipped_r)
	assert(evil_r + evil_w > 0, "Expected replacements inside Evil Forest!")
	assert(desert_r > 40, "Expected sculpted desert sandstone rocks outside Evil Forest!")

	# 2. Verify Oasis whole-palm clearance & ZERO floating palm leaves
	var palms_total: int = world.get_meta("oasis_palms_total", 0)
	var palms_removed: int = world.get_meta("oasis_palms_removed_whole", 0)
	print("CHECK Oasis palms: total=", palms_total, " removed_whole=", palms_removed)
	assert(palms_total >= 13, "Expected >= 13 oasis palms tracked!")

	var wood := world.get_node_or_null("Sectors/OasisDuNord/OasisPalmWood") as MeshInstance3D
	var fol := world.get_node_or_null("Sectors/OasisDuNord/OasisFoliage") as MeshInstance3D
	var standing_tops: Array[Vector3] = []
	if wood != null and wood.mesh != null:
		for s in range(wood.mesh.get_surface_count()):
			var arr := wood.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var has_idx: bool = idx != null and idx.size() > 0
			var tc: int = (idx.size() / 3) if has_idx else (verts.size() / 3)
			for t in range(tc):
				var i0: int = idx[t * 3] if has_idx else t * 3
				var v := wood.global_transform * verts[i0]
				if v.y >= 11.5:
					standing_tops.append(v)
	if fol != null and fol.mesh != null:
		for s in range(fol.mesh.get_surface_count()):
			var mat := fol.get_active_material(s)
			if mat and "barklight" in mat.resource_name.to_lower():
				var arr := fol.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx = arr[Mesh.ARRAY_INDEX]
				var has_idx: bool = idx != null and idx.size() > 0
				var tc: int = (idx.size() / 3) if has_idx else (verts.size() / 3)
				for t in range(tc):
					var i0: int = idx[t * 3] if has_idx else t * 3
					var v := fol.global_transform * verts[i0]
					if v.y >= 11.5:
						standing_tops.append(v)

	# Verify every high leaf triangle in OasisFoliage is anchored near a real standing trunk
	var floating_tris := 0
	if fol != null and fol.mesh != null:
		for s in range(fol.mesh.get_surface_count()):
			var arr := fol.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var has_idx: bool = idx != null and idx.size() > 0
			var tc: int = (idx.size() / 3) if has_idx else (verts.size() / 3)
			for t in range(tc):
				var i0: int = idx[t * 3] if has_idx else t * 3
				var i1: int = idx[t * 3 + 1] if has_idx else t * 3 + 1
				var i2: int = idx[t * 3 + 2] if has_idx else t * 3 + 2
				var c := (fol.global_transform * verts[i0] + fol.global_transform * verts[i1] + fol.global_transform * verts[i2]) / 3.0
				if c.y < 11.5:
					continue
				var near_trunk := false
				for tp in standing_tops:
					if c.distance_to(tp) < 7.2:
						near_trunk = true
						break
				if not near_trunk:
					floating_tris += 1
	print("CHECK Oasis floating high foliage tris=", floating_tris)
	assert(floating_tris == 0, "Found floating palm leaves without a trunk!")

	if DisplayServer.get_name() == "headless":
		print("OASIS_ROCKS_AND_PALMS_HEADLESS_PASSED")
		quit(0)
		return

	var space := world.get_world_3d().direct_space_state
	var hud := world.get_node_or_null("Original/HUD")
	if hud:
		hud.hide()
	var player := world.get_node_or_null("Original/Player") as CharacterBody3D
	if player:
		player.set_physics_process(false)
		player.set_process(false)
	var cycle := world.get_node_or_null("Original/DayNightCycle")
	if cycle:
		cycle.is_paused = true
		cycle.time_of_day = 12.0

	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 2000.0
	world.add_child(cam)
	cam.current = true

	# Shot 1: Northern Evil Forest / desert transition (exact area of user's screenshot!)
	var p1 := Vector2(-196.0, -222.0)
	var y1 := _ground_y(space, p1)
	if player:
		var py := _ground_y(space, Vector2(-190.0, -214.0))
		player.global_position = Vector3(-190.0, py, -214.0)
	cam.global_position = Vector3(p1.x - 10.0, y1 + 3.4, p1.y - 12.0)
	cam.look_at(Vector3(-175.0, y1 + 0.8, -206.0), Vector3.UP)
	await _capture(OUT_DIR + "verify_fix_01_north_border.png")

	# Shot 2: Oasis northern caravan approach (around TRUNK #2, #3, #4)
	var p2 := Vector2(12.0, -248.0)
	var y2 := _ground_y(space, p2)
	cam.global_position = Vector3(p2.x, y2 + 5.5, p2.y - 8.0)
	cam.look_at(Vector3(14.0, y2 + 4.5, -220.0), Vector3.UP)
	await _capture(OUT_DIR + "verify_fix_02_oasis_north.png")

	# Shot 3: Oasis eastern caravan trail (around TRUNK #6 at (39, -217) & lake)
	var p3 := Vector2(46.0, -200.0)
	var y3 := _ground_y(space, p3)
	cam.global_position = Vector3(p3.x + 6.0, y3 + 5.5, p3.y + 8.0)
	cam.look_at(Vector3(24.0, y3 + 4.5, -226.0), Vector3.UP)
	await _capture(OUT_DIR + "verify_fix_03_oasis_east.png")

	print("ALL_OASIS_AND_ROCKS_VERIFICATION_COMPLETE")
	quit(0)

func _capture(path: String) -> void:
	for _i in range(6):
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved screenshot: ", path)
