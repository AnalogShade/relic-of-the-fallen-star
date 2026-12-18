extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var travel := root.get_node("CabinTravel")
	var bag := root.get_node("Inventory")
	var depths := load("res://scenes/interiors/cave_depths.tscn").instantiate() as Node3D
	root.add_child(depths)
	current_scene = depths
	await physics_frame
	bag.equipment.append("first_echo")
	bag.collected["cave/first_echo"] = true
	var path: String = saves.save_game("Cave exit", "user://cave_exit_%s.json" % Time.get_ticks_usec())
	var loaded: bool = await saves.load_game(path)
	saves.delete_save(path)
	if not loaded:
		quit(1)
		return
	await travel.leave_subroom()
	var player := current_scene.get_node("Player") as CharacterBody3D
	player.restore_health(63.0)
	player.position = Vector3(0, 0.1, 1.5)
	current_scene.get_node("CaveExit").interact()
	while travel.busy:
		await process_frame
	if current_scene.scene_file_path != "res://scenes/world/open_world.tscn":
		push_error("Unexpected destination " + current_scene.scene_file_path)
		quit(1)
		return
	for i in 40:
		await physics_frame
	player = current_scene.get_node("Original/Player")
	var portal := current_scene.get_node("GrotteEntree/Portal") as Node3D
	var pos := portal.to_local(player.global_position)
	print("Cave exit local position ", pos, " grounded ", player.is_on_floor(), " HP ", player.health, " relic ", bag.has_fireball_relic())
	var ok: bool = pos.z > 0 and pos.length() < 4 and player.is_on_floor() and player.health == 63 and bag.has_fireball_relic() and not travel.inside
	quit(0 if ok else 1)
