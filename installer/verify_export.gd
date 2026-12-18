extends SceneTree

var failures := 0

func check(value: bool, message: String) -> void:
	print(("PASS: " if value else "FAIL: ") + message)
	if not value:
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. Verify MCP dev runtime is NOT included in the exported release
	check(root.get_node_or_null("MCPRuntime") == null, "MCPRuntime autoload stripped from release")

	# 2. Verify configured main scene (main_menu.tscn) exists and loads
	var main_scene_path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	check(main_scene_path == "res://scenes/main_menu.tscn", "Main scene configured to main_menu.tscn: " + main_scene_path)
	check(change_scene_to_file(main_scene_path) == OK, "Main menu loads from packaged PCK")
	for i in range(10):
		await process_frame

	# 3. Verify open world scene loads, player spawns and moves
	var world_path := "res://scenes/world/open_world.tscn"
	check(change_scene_to_file(world_path) == OK, "Open world loads from packaged PCK")
	for i in range(60):
		await physics_frame
	for node_path in ["Marsh", "ForetMalefique/Thicket", "Earthbeats", "NacreObservatory"]:
		check(current_scene != null and current_scene.has_node(node_path), "World content loaded: " + node_path)
	for resource_path in [
		"res://assets/environment/marsh/bank.res",
		"res://assets/environment/marsh/surface.res",
		"res://assets/environment/marsh/wood.res",
		"res://assets/environment/marsh/rushes.res",
		"res://assets/audio/music/colosse_de_braise.ogg",
		"res://scenes/ember_colossus.tscn",
		"res://assets/enemies/nacre/Astrolabe.glb",
		"res://assets/environment/earthbeats/windfall.glb",
	]:
		check(ResourceLoader.exists(resource_path), "Packaged resource: " + resource_path)
	var player := get_first_node_in_group("player") as CharacterBody3D
	check(player != null, "Player exists in open_world")
	if player:
		var before := player.global_position
		Input.action_press("move_forward")
		for i in range(25):
			await physics_frame
		Input.action_release("move_forward")
		check(player.global_position.distance_to(before) > 0.1, "Player movement works")

	# 4. Verify core autoloads (Inventory, MusicManager, SaveManager)
	var bag := root.get_node_or_null("Inventory")
	check(bag != null, "Inventory autoload available")
	if bag:
		bag.set_open(true)
		check(bag.is_open, "Inventory opens")
		bag.set_open(false)

	var music := root.get_node_or_null("MusicManager")
	check(music != null, "MusicManager autoload available")

	var save_mgr := root.get_node_or_null("SaveManager")
	check(save_mgr != null, "SaveManager autoload available")

	var loc := root.get_node_or_null("Localization")
	check(loc != null, "Localization autoload available")

	# 5. Verify interior scenes exist and instantiate cleanly
	for path in [
		"res://scenes/interiors/cabin_room.tscn",
		"res://scenes/interiors/farmhouse_room.tscn",
		"res://scenes/interiors/cave_room.tscn",
		"res://scenes/interiors/cave_depths.tscn",
	]:
		var scene = load(path)
		check(scene is PackedScene, "Interior scene packaged: " + path)
		if scene:
			var instance = scene.instantiate()
			check(instance != null, "Interior instantiates: " + path)
			instance.free()

	print("EXPORT VERIFICATION FAILURES: ", failures)
	unload_current_scene()
	for child in root.get_children():
		child.queue_free()
	for i in range(5):
		await process_frame
	quit(0 if failures == 0 else 1)
