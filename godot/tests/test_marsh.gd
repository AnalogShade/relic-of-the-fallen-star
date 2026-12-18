extends SceneTree
## Run with a fresh APPDATA, --fixed-fps 60 and --audio-driver Dummy.
const M = preload("res://scripts/marsh_shape.gd")
const Route = preload("res://scripts/caravane_route_clearance.gd")
var errors := 0
var player
var marsh
var world


func _initialize():
	run.call_deferred()


func frames(n):
	for i in n:
		await physics_frame
		await process_frame


func check(ok, label):
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		errors += 1


func place(point):
	player.global_position = point
	player.velocity = Vector3.ZERO


func visit(site):
	place(site.global_position + Vector3(0.78, 0.44, 0))
	check(site.can_interact(), "Can interact with " + site.key + " " + site.action)
	site.interact()
	root.get_node("DialogueManager").hide_dialogue()


func run():
	seed(473)
	set_meta("encounter_seed", 147)
	world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await frames(16)
	player = world.get_node("Original/Player")
	marsh = world.get_node("Marsh")
	var start = player.global_position
	for n in world.find_children("*", "CharacterBody3D", true, false):
		if n != player:
			n.set_physics_process(false)
	check(not marsh.detail, "Distant details unloaded")
	var clearance = INF
	for vertex in marsh.get_node("bank").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		clearance = minf(clearance, Route.distance_to_loop(Vector2(vertex.x, vertex.z)))
	check(clearance > 4, "Bank clearance from caravan route %.2f m" % clearance)
	for pool in M.POOLS:
		var center = Vector3(pool.x, pool.y, pool.z)
		var height = player.water_surface.height_at(center)
		check(Route.distance_to_loop(Vector2(pool.x, pool.z)) > pool.w * 1.11 + 1.9, "Puddle off caravan track")
		var query = PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.25, center - Vector3.UP * 0.4, 1)
		var hit = player.get_world_3d().direct_space_state.intersect_ray(query)
		check(
			is_equal_approx(height, pool.y) and not hit.is_empty() and hit.position.y < height,
			"Shallow puddle " + str(pool)
		)
	marsh.rest = 20
	place(Vector3(-250, 10.89, -139))
	player.pivot.rotation.y = 0.08
	await frames(48)
	var steps = player.water_footsteps.splash_count
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await frames(52)
	check(player.wading_marsh and not player.swimming and player.is_on_floor(), "Walk on bottom")
	check(absf(player.velocity.length() - 1.6) < 0.06, "Sprint capped")
	check(player.water_footsteps.splash_count > steps, "Moving splashes")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var crossing = marsh.get_node("Crossing")
	var sites = crossing.sites
	check(marsh.detail and crossing.model, "Near details loaded")
	place(Vector3(-243, 10.7, -149))
	await frames(45)
	player.pivot.rotation.y = atan2(6, 2)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 265:
		await frames(1)
		if sites.soline.can_interact() and not player.wading_marsh:
			break
	check(
		sites.soline.can_interact() and not player.wading_marsh,
		"Walk onto Soline's island from east " + str(player.global_position)
	)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	for site in sites.values():
		place(site.global_position + Vector3.UP * 0.52)
		await frames(20)
		check(
			not player.wading_marsh and player.is_on_floor() and site.can_interact(),
			"Dry accessible island " + site.key
		)
	player.pivot.rotation.y = 0.08
	place(Vector3(-240, 10.7, -149))
	await frames(45)
	player.damage_invulnerability = 0
	var hp = player.health
	marsh.rest = 0
	await frames(9)
	var hunter = marsh.active_hunter
	check(hunter and not hunter.model.visible and player.health == hp, "Hidden warning")
	await frames(73)
	check(player.health < hp and hunter and hunter.model.visible, "Bite")
	await frames(65)
	var bitten = player.health
	marsh.rest = 0
	await frames(7)
	Input.action_press("move_forward")
	await frames(75)
	Input.action_release("move_forward")
	check(player.health == bitten, "Walk out of telegraph")
	await frames(62)
	place(Vector3(-240, 10.7, -149))
	await frames(45)
	marsh.rest = 0
	await frames(55)
	player.apply_claw_hit()
	await frames(22)
	check(
		hunter and hunter.health <= 0 and not marsh.active_hunter and player.health == bitten,
		"Claw interrupts ambush"
	)
	var xp = root.get_node("Progression").experience
	var quests = root.get_node("QuestManager")
	visit(sites.soline)
	check(quests.is_quest_active("marsh_rescue"), "Rescue starts")
	visit(sites.west)
	check(not sites.west.get_node("Knife").visible, "Knife taken")
	for key in ["north", "west", "south"]:
		visit(sites[key])
	visit(sites.soline)
	visit(sites.soline)
	check(
		quests.is_quest_completed("marsh_rescue") and quests.is_quest_completed("marsh_lights"),
		"Both quests completed"
	)
	check(root.get_node("Progression").experience == xp + 100, "Rewards once")
	var saves = root.get_node("SaveManager")
	var file = saves.save_game("Marsh", "user://marsh.json")
	place(start)
	await frames(22)
	check(not marsh.detail and not crossing.model, "Details unloaded again")
	check(await saves.load_game(file), "Reload")
	await frames(18)
	world = current_scene
	crossing = world.get_node("Marsh/Crossing")
	check(
		(
			not crossing.bindings.visible
			and crossing.sites.west.get_node("Glow").visible
			and crossing.sites.north.action.is_empty()
			and crossing.sites.soline.action == "thanks"
		),
		"Quest props restored"
	)
	world.queue_free()
	await preload("res://tests/finish_audio.gd").drain(self)
	print("MARSH FAILURES ", errors)
	quit(1 if errors else 0)
