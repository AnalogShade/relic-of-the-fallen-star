extends SceneTree
## Automated geometry/layout validation + 5 in-game verification screenshots
## for the Diablo IV Evil Forest (Forêt Maléfique) overhaul.

const ZONE = preload("res://scripts/corrupted_forest_zone.gd")
const TRAILS = preload("res://scripts/forest_trails.gd")
const CARAVAN = preload("res://scripts/caravane_route_clearance.gd")

const OUT_DIR := "C:/Users/Utilisateur/.gemini/antigravity/brain/9b8efffd-5dd2-4b12-b99b-1d6687915646/scratch/"

func _initialize() -> void:
	call_deferred("_run")

func _ground_y(space: PhysicsDirectSpaceState3D, xz: Vector2) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(xz.x, 120.0, xz.y), Vector3(xz.x, -10.0, xz.y), 1)
	var hit := space.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else 12.0

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var world: Node3D = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)

	for _i in range(45):
		await physics_frame
	for _i in range(15):
		await process_frame

	# --- Automated assertions ---
	var cleanup_ok: bool = world.get_meta("corrupted_forest_cleanup_applied", false)
	var purged_meshes: int = world.get_meta("corrupted_forest_purged_meshes", 0)
	var purged_inst: int = world.get_meta("corrupted_forest_purged_instances", 0)
	var conv_rocks: int = world.get_meta("corrupted_forest_converted_rocks", 0)
	print("CHECK cleanup_applied=", cleanup_ok, " purged_meshes=", purged_meshes, " purged_instances=", purged_inst, " converted_rocks=", conv_rocks)
	assert(cleanup_ok, "corrupted_forest_cleanup was not applied!")
	assert(purged_meshes > 0, "Expected living tree/foliage meshes to be purged in Evil Forest!")

	var mist := world.get_node_or_null("CorruptedForestMist")
	assert(mist != null and mist.get_child_count() >= 10, "Expected localized CorruptedForestMist pockets!")
	print("CHECK mist_pockets=", mist.get_child_count())

	var foret := world.get_node_or_null("ForetMalefique")
	assert(foret != null, "ForetMalefique missing!")
	var bad_grass := 0
	var bad_trail := 0
	var checked_solids := 0
	for grp_name in ["ArbresMacabres", "SapinsCorrompus", "ArbustesMorts", "SouchesEtTroncs", "RochesMalefiques"]:
		var grp := foret.get_node_or_null(grp_name)
		if grp == null:
			continue
		for item in grp.get_children():
			if item is Node3D and item.visible:
				checked_solids += 1
				var p2 := Vector2(item.global_position.x, item.global_position.z)
				if ZONE.corruption_mask(p2) < 0.45:
					bad_grass += 1
				var td := minf(TRAILS.distance_to_path(p2), CARAVAN.distance_to_loop(p2))
				if td < 4.0:
					bad_trail += 1
	print("CHECK solids=", checked_solids, " bad_grass=", bad_grass, " bad_trail=", bad_trail)
	assert(checked_solids >= 100, "Expected >= 100 solid Evil Forest props!")
	assert(bad_grass == 0, "Found dead trees/rocks on bright green grass!")
	assert(bad_trail == 0, "Found solid obstacles blocking the Evil Forest trail!")

	# Skip screenshots in headless mode (no Vulkan renderer)
	if DisplayServer.get_name() == "headless":
		print("HEADLESS_CHECKS_PASSED")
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
	cam.fov = 60.0
	cam.far = 2000.0
	world.add_child(cam)
	cam.current = true

	# Find an ember monolith and a leaf pile for close-up Shot 4
	var sample_rock_pos := Vector3(-189.0, 12.0, -116.5)
	var grp_roches := foret.get_node_or_null("RochesMalefiques")
	if grp_roches and grp_roches.get_child_count() > 0:
		sample_rock_pos = (grp_roches.get_child(0) as Node3D).global_position
	var sample_leaf_pos := Vector3(-196.0, 12.0, -114.0)
	var grp_leaves := foret.get_node_or_null("FeuillesMortes")
	if grp_leaves:
		for lf in grp_leaves.get_children():
			if "tas_feuilles" in str(lf.name):
				sample_leaf_pos = (lf as Node3D).global_position
				break

	# Shot 1: Trail entrance — green grass -> withered border -> dark PBR soil & first dead trees (zero green trees!)
	var p1 := Vector2(-178.0, -82.0)
	var t1 := Vector2(-196.0, -116.0)
	var y1 := _ground_y(space, p1)
	if player:
		var py := _ground_y(space, Vector2(-186.0, -96.0))
		player.global_position = Vector3(-186.0, py, -96.0)
	cam.global_position = Vector3(p1.x, y1 + 3.8, p1.y)
	cam.look_at(Vector3(t1.x, _ground_y(space, t1) + 2.2, t1.y), Vector3.UP)
	await _capture(OUT_DIR + "verify_01_entrance.png")

	# Shot 2: Nael standing right inside a localized ankle-height mist pocket near the entrance trail
	var p_nael := Vector2(-192.0, -104.0)
	var yn := _ground_y(space, p_nael)
	if player:
		player.global_position = Vector3(p_nael.x, yn, p_nael.y)
		player.rotation.y = 0.4
	cam.global_position = Vector3(p_nael.x + 3.6, yn + 1.55, p_nael.y + 4.4)
	cam.look_at(Vector3(p_nael.x, yn + 0.75, p_nael.y - 1.2), Vector3.UP)
	await _capture(OUT_DIR + "verify_02_nael_mist.png")

	# Shot 3: Deep Evil Forest clear trail corridor (space to walk, varied dead trees, dark rocks, localized mist)
	var p3 := Vector2(-208.0, -130.0)
	var t3 := Vector2(-220.0, -168.0)
	var y3 := _ground_y(space, p3)
	if player:
		var py3 := _ground_y(space, Vector2(-212.0, -142.0))
		player.global_position = Vector3(-212.0, py3, -142.0)
	cam.global_position = Vector3(p3.x + 1.2, y3 + 3.2, p3.y + 2.0)
	cam.look_at(Vector3(t3.x, _ground_y(space, t3) + 2.2, t3.y), Vector3.UP)
	await _capture(OUT_DIR + "verify_03_deep_trail.png")

	# Shot 4: Close-up on ember-fissured volcanic rock & realistic dead leaves
	cam.global_position = sample_rock_pos + Vector3(3.8, 2.3, 4.2)
	cam.look_at(sample_rock_pos + Vector3(0.0, 1.1, 0.0), Vector3.UP)
	await _capture(OUT_DIR + "verify_04_ember_rock.png")

	# Shot 4b: Close-up on realistic dead leaves pile
	cam.global_position = sample_leaf_pos + Vector3(2.2, 1.8, 2.4)
	cam.look_at(sample_leaf_pos + Vector3(0.0, 0.12, 0.0), Vector3.UP)
	await _capture(OUT_DIR + "verify_04b_dead_leaves.png")

	# Shot 5: Dusk/twilight shot showing incandescent ember fissures & warm halo glowing into the ankle mist
	if cycle:
		cycle.time_of_day = 20.1
	for _i in range(10):
		await process_frame
	cam.global_position = Vector3(p3.x + 1.2, y3 + 2.8, p3.y + 2.0)
	cam.look_at(Vector3(t3.x, _ground_y(space, t3) + 1.8, t3.y), Vector3.UP)
	await _capture(OUT_DIR + "verify_05_dusk_glow.png")

	print("ALL_FORET_MALEFIQUE_VERIFICATION_COMPLETE")
	quit(0)

func _capture(path: String) -> void:
	for _i in range(6):
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved screenshot: ", path)
