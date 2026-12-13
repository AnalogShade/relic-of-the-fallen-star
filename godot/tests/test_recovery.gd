extends SceneTree

var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func visit(count: int, hp: float) -> void:
	var player := get_first_node_in_group("player")
	player.set_physics_process(false)
	check(player.health == hp, "Transferred HP in " + current_scene.name)
	check(is_equal_approx(player.regen_remaining, 2.0), "Transferred delay")
	var plants := get_nodes_in_group("healing_aloe")
	check(plants.size() == count, "Plant count in " + current_scene.name)
	var origin: Vector3 = player.position
	for plant in plants:
		var pos: Vector3 = plant.global_position
		var ray := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.4, pos - Vector3.UP, 1)
		var hit: Dictionary = plant.get_world_3d().direct_space_state.intersect_ray(ray)
		check(not hit.is_empty() and absf(hit.position.y - pos.y + 0.3) < 0.12, "Ground at " + str(pos) + str(hit.get("position")))
		player.global_position = pos + Vector3.RIGHT * 0.7 - Vector3.UP * 0.3
		check(plant.can_interact(), "Reachable at " + str(pos))
		player.health = player.max_health
		check(plant.can_interact(), "Can gather at full health")
		player.health = hp
	if plants:
		var aloe = plants.back()
		var bag := root.get_node("Inventory")
		player.health = player.max_health
		player.global_position = aloe.global_position - Vector3.UP * 0.3 + Vector3.RIGHT * 0.4
		bag._physics_process(0.0)
		print(current_scene.name, " target=", bag.target, " prompt=", bag.ui.prompt.text)
		check(bag.target == aloe and bag.ui.prompt.text == "F  ·  " + aloe.interaction_text(), "Aloe prompt in " + current_scene.name)
		Input.action_press("interact")
		bag._physics_process(0.0)
		Input.action_release("interact")
		check(not aloe.visible, "Gather via interact in " + current_scene.name)
		aloe.interact()
		check(not aloe.visible and bag.get_item_count("aloe") == 1, "Single harvest")
		check(not bag.consume_item("aloe") and bag.get_item_count("aloe") == 1, "No waste at full health")
		player.health = hp
		bag.set_open(true)
		for slot in bag.ui.resources.get_children():
			if slot.get_meta("id", "") == "aloe":
				bag.ui._inspect(slot)
				check(bag.ui.preview.texture != null and not bag.ui.action.disabled, "Aloe icon and action")
				bag.ui.action.pressed.emit()
				break
		bag.set_open(false)
		check(player.health == hp + 8 and bag.get_item_count("aloe") == 0, "Heal from inventory")
	player.position = origin

func run() -> void:
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for i in 5: await physics_frame
	var player := get_first_node_in_group("player")
	player.restore_health(30)
	player._tick_regeneration(7.9)
	check(player.health == 30, "Initial delay")
	player.damage_invulnerability = 0
	check(player.take_damage(10, player.global_position + Vector3.RIGHT), "Damage accepted")
	player._tick_regeneration(7.9)
	check(player.health == 20, "Damage resets delay")
	player._tick_regeneration(0.1)
	check(player.health == 21, "First point")
	player._tick_regeneration(3)
	check(player.health == 22, "Second point")
	player._tick_regeneration(1)
	player.set_physics_process(false)
	await process_frame
	visit(6, 22)
	var travel := root.get_node("CabinTravel")
	await travel.enter_cabin(world.get_node("GrotteEntree"), "res://scenes/interiors/cave_room.tscn")
	visit(2, 30)
	await travel.enter_subroom("res://scenes/interiors/cave_depths.tscn")
	visit(7, 38)
	await travel.leave_subroom()
	check(get_first_node_in_group("player").health == 46, "Return to entrance")
	await travel.leave_cabin()
	check(player.health == 46, "Return to forest")
	player.health = player.max_health - 0.5
	player._tick_regeneration(2)
	check(player.health == player.max_health, "Cap")
	var aloe := get_first_node_in_group("healing_aloe")
	player.global_position = aloe.global_position + Vector3.RIGHT * 0.7
	player.health -= 2
	aloe.respawn_time = 0.1
	aloe.interact()
	check(player.health == player.max_health - 2, "Harvest without healing")
	check(root.get_node("Inventory").consume_item("aloe"), "Consume near full health")
	check(player.health == player.max_health and not aloe.visible, "Partial heal")
	await create_timer(0.2).timeout
	player.health -= 1
	check(aloe.can_interact(), "Regrowth")
	print("FAIL" if failed else "PASS", " recovery")
	quit(1 if failed else 0)
