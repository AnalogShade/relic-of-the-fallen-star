extends SceneTree

var failures := 0

func check(value: bool, message: String) -> void:
	print(("PASS: " if value else "FAIL: ") + message)
	if not value:
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main_scene_path: String = ProjectSettings.get_setting("application/run/main_scene", "res://experiments/arbres_20261014/playable_world.tscn")
	check(change_scene_to_file(main_scene_path) == OK, "Main scene loads from executable: " + main_scene_path)
	for i in range(90): await physics_frame
	var player := get_first_node_in_group("player") as CharacterBody3D
	check(player != null, "Player exists")
	if player:
		var before := player.global_position
		Input.action_press("move_forward")
		for i in range(30): await physics_frame
		Input.action_release("move_forward")
		check(player.global_position.distance_to(before) > 0.1, "Player movement works")
	var bag := root.get_node("Inventory")
	bag.set_open(true)
	check(bag.is_open, "Inventory opens")
	bag.set_open(false)
	check(root.get_node("MusicManager").is_playing(), "Packaged music plays")
	for path in ["res://scenes/interiors/cabin_room.tscn", "res://scenes/interiors/cave_room.tscn"]:
		var scene = load(path)
		check(scene is PackedScene, "Interior resource available: " + path)
		if scene:
			var instance = scene.instantiate()
			check(instance != null, "Interior instantiates")
			instance.free()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var dest := OS.get_environment("RELIC_BUILD_SCREENSHOT")
		if not dest.is_empty():
			check(root.get_texture().get_image().save_png(dest) == OK, "Rendered screenshot saved")
	print("EXPORT VERIFICATION FAILURES: ", failures)
	# Let scene nodes and their audio players release their resources before exiting.
	unload_current_scene()
	for child in root.get_children(): child.queue_free()
	for i in range(5): await process_frame
	quit(0 if failures == 0 else 1)
