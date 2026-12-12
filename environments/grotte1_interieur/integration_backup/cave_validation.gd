extends Node3D
var failures: Array[String] = []
var checks := 0
var world: Node3D
var travel: Node
var bag: Node

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures.append(message)

func frames(n: int) -> void:
	for i in range(n): await get_tree().physics_frame

func press_f() -> void:
	Input.action_press("interact")
	await frames(3)
	Input.action_release("interact")
	await frames(3)

func settle() -> void:
	for i in range(180):
		await get_tree().create_timer(0.02).timeout
		if not travel.busy: return
	check(false, "Travel timeout")

func capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/" + filename + ".png")

func _ready() -> void:
	travel = get_node("/root/CabinTravel")
	bag = get_node("/root/Inventory")
	world = load("res://scenes/world/open_world.tscn").instantiate()
	get_tree().root.call_deferred("add_child", world)
	await frames(15)
	get_tree().current_scene = world
	var world_id := world.get_instance_id()
	var player: CharacterBody3D = world.get_node("Original/Player")
	var cave: Node3D = world.get_node("GrotteEntree")
	player.global_position = cave.to_global(Vector3(0, 1.0, 4.0))
	player.velocity = Vector3.ZERO
	player.pivot.rotation.y = cave.rotation.y
	await frames(35)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.global_position = cave.to_global(Vector3(0, 4, 7))
	camera.look_at(cave.to_global(Vector3(0, 2.0, -1)))
	camera.current = true
	await frames(3)
	await capture("cave_exterior")
	camera.queue_free()
	player.get_node("CameraPivot/SpringArm3D/Camera3D").make_current()
	await press_f()
	check(not travel.inside, "F away from threshold does not enter")
	Input.action_press("move_forward")
	await frames(190)
	for i in player.get_slide_collision_count():
		print("APPROACH COLLIDER: ", player.get_slide_collision(i).get_collider().get_path())
	Input.action_release("move_forward")
	await frames(10)
	print("EXTERIOR WALK POSITION: ", cave.to_local(player.global_position))
	check(cave.get_node("Portal").can_interact(), "Walk from mushroom clearing to the entrance")
	player.global_position = cave.to_global(Vector3(0, 2.0, -1.0))
	player.velocity = Vector3.ZERO
	await frames(45)
	check(player.is_on_floor(), "Exterior approach is grounded")
	var portal := cave.get_node("Portal")
	check(portal.can_interact(), "Threshold reachable from the approach")
	var origin := cave.to_global(Vector3(0, 2.0, -1.0))
	var end := cave.to_global(Vector3(0, 2.0, -4.0))
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, end, 1))
	check(not hit.is_empty(), "Black threshold blocks passage")
	await capture("cave_entrance_prompt")
	var outside_position := player.global_position
	await press_f()
	await settle()
	check(travel.inside and travel.room != null, "F enters the independent cave scene")
	if travel.room == null:
		finish()
		return
	var room: Node3D = travel.room
	check(room.scene_file_path == "res://scenes/interiors/cave_room.tscn", "Correct destination")
	var actor: CharacterBody3D = room.get_node("Player")
	await frames(35)
	check(actor.is_on_floor(), "Interior spawn stands on Blender floor")
	await capture("cave_interior_gameplay")
	Input.action_press("move_forward")
	await frames(200)
	Input.action_release("move_forward")
	await frames(12)
	print("CAVE WALK POSITION: ", actor.position, " floor=", actor.is_on_floor())
	check(actor.position.z < -4 and actor.is_on_floor(), "Walk down the cave without falling or being blocked")
	actor.position = Vector3(0, 0.05, -9.0)
	actor.velocity = Vector3.ZERO
	await frames(25)
	var chest := room.get_node("EchoChest")
	check(chest.can_interact(), "Chest is reachable")
	await capture("cave_chest_closed")
	await press_f()
	await get_tree().create_timer(0.95).timeout
	check(chest.opened and not chest.animating and chest.relic.visible, "F opens the lid and reveals the relic")
	check(not bag.equipment.has("first_echo"), "Opening does not automatically collect the relic")
	await capture("cave_chest_open")
	var detail := Camera3D.new()
	room.add_child(detail)
	detail.position = Vector3(2.8, 2.4, -7.0)
	detail.look_at(Vector3(0, 1.0, -10.7))
	detail.current = true
	actor.hide()
	await frames(3)
	await capture("cave_chest_detail")
	actor.show()
	actor.get_node("CameraPivot/SpringArm3D/Camera3D").make_current()
	detail.queue_free()
	# Opening persists even when leaving before taking the item.
	actor.position = Vector3(0, 0.05, 1.6)
	actor.velocity = Vector3.ZERO
	await frames(15)
	await press_f()
	await settle()
	check(not travel.inside, "F exits to forest")
	check(world.get_instance_id() == world_id and world.is_inside_tree(), "Same forest instance restored")
	check(player.global_position.distance_to(outside_position) < 0.2, "Return preserves the outside position")
	await press_f()
	await settle()
	room = travel.room
	if room == null:
		check(false, "Re-entry works")
		finish()
		return
	actor = room.get_node("Player")
	chest = room.get_node("EchoChest")
	check(chest.opened and chest.relic.visible, "Unclaimed relic and opened lid survive re-entry")
	actor.position = Vector3(0, 0.05, -9.0)
	actor.velocity = Vector3.ZERO
	await frames(15)
	# Full equipment must leave the treasure available.
	bag.equipment.assign(["a", "b", "c", "d", "e", "f"])
	await press_f()
	check(not bag.collected.has("cave/first_echo") and chest.relic.visible, "Full equipment does not destroy the relic")
	bag.equipment.clear()
	await press_f()
	check(bag.equipment.has("first_echo") and not chest.relic.visible, "Second F adds relic to equipment")
	await press_f()
	check(bag.equipment.count("first_echo") == 1, "Cannot duplicate treasure")
	bag.toggle_equipment("first_echo")
	check(bag.equipped == "first_echo", "Relic can be equipped")
	bag.set_open(true)
	bag.ui.show_details("first_echo")
	await frames(3)
	await capture("cave_relic_inventory")
	bag.set_open(false)
	actor.position = Vector3(0, 0.05, 1.6)
	actor.velocity = Vector3.ZERO
	await frames(15)
	await press_f()
	await settle()
	await press_f()
	await settle()
	check(travel.room != null and travel.room.get_node("EchoChest").opened and not travel.room.get_node("EchoChest").relic.visible, "Empty chest persists after another visit")
	check(bag.equipped == "first_echo", "Equipped relic survives travel")
	finish()

func finish() -> void:
	FileAccess.open("res://tests/cave_validation_report.json", FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures}, "\t"))
	print("CAVE RESULT: ", checks, " checks, ", failures.size(), " failures")
	get_tree().quit(0 if failures.is_empty() else 1)
