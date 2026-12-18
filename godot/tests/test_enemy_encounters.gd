extends SceneTree
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: errors += 1

func frames(count: int) -> void:
	for i in count: await physics_frame

func run() -> void:
	set_meta("encounter_seed", 147)
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var player = world.get_node("Original/Player")
	player.set_physics_process(false)
	var spawn: Vector3 = player.global_position
	await frames(5)
	var activity = world.get_node("EnemyActivity")
	var guards := get_nodes_in_group("camp_lookouts")
	var cover
	var spider
	var counts := {}
	for entry in activity.entries:
		var enemy = entry.actor
		counts[enemy.state] = counts.get(enemy.state,0)+1
		if enemy.state == "cover" and not cover: cover = enemy
		if enemy.state == "burrow" and not spider and enemy.global_position.x > -160: spider = enemy
	print("INITIAL ", counts)
	check(guards.size() == 3 and guards.all(func(g): return g.state == "camp" and g.combat.pose.rest == 1), "Three seated lookouts")
	check(counts.get("cover",0) > 0 and counts.get("scout",0) > 0 and counts.get("burrow",0) > 0, "Mixed forest encounters")
	check(cover.home.distance_to(Vector3(-30,1.59,-18)) > 1.0, "Ambush moved away from authoring point")
	var first := preload("res://scripts/enemy_encounters.gd").stream(cover).randi()
	set_meta("encounter_seed", 55)
	check(first != preload("res://scripts/enemy_encounters.gd").stream(cover).randi(),"Another launch changes the roll")
	var encounters = preload("res://scripts/enemy_encounters.gd")
	var alt = encounters._new_ground(cover, Vector3(-30,1.59,-18), player, 5.2, encounters.stream(cover))
	check(cover.home.distance_to(alt) > 0.5,"Two seeds produce distinct real positions on this trail")
	set_meta("encounter_seed", 147)
	var point := Vector3(21.3,2,-44.4)
	var hit = world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*4,point-Vector3.UP*4,1))
	player.global_position = hit.position + Vector3.UP * 0.425
	player.health = 500
	player.damage_invulnerability = 0.0
	activity.update_activity()
	await frames(18)
	check(guards.all(func(g): return g.combat.entrance.alert), "One sighting relayed across camp at 13 m")
	check(guards[0].combat.entrance.progress != guards[2].combat.entrance.progress,"Guards stand at different times")
	for i in 7:
		await frames(60)
		if i == 2: check(guards.all(func(g): return g.global_position.z > -55.3),"All guards clear the benches")
	check(player.health < 500,"The camp can reach Naël and strike")
	player.global_position = spawn
	await frames(840)
	check(guards.all(func(g): return g.state == "camp"),"Reseat after losing sight")
	check(guards.all(func(g): return g.combat.pose.rest == 1),"All seats reached after return")
	for e in [cover,spider]:
		player.global_position = e.global_position + Vector3(0,0.45,3)
		activity.update_activity()
		if e == spider:
			check(e.collision_layer == 0 and not e.is_in_group("enemies") and not e.visual.visible, "No invisible blocker or target")
		await frames(6)
		check(e.combat.entrance.alert and e.combat.phase.is_empty(),"Warning before emerging")
		await frames(56)
		check(e.is_in_group("enemies") and e.collision_layer == 4 and e.visual.visible and not e.combat.entrance.waiting,"Targetable and hunting")
		player.global_position = spawn
	world.queue_free()
	await process_frame
	print("ENCOUNTERS_RESULT: ",errors)
	quit(1 if errors else 0)
