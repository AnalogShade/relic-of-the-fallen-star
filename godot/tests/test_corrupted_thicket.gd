extends SceneTree
## Use a fresh APPDATA and --headless --fixed-fps 60.
var errors := 0
var world
var player
var forest
var thicket


func _initialize():
	run.call_deferred()


func check(condition, label):
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		errors += 1


func frames(n):
	for i in n:
		await physics_frame
		await process_frame


func run():
	seed(473)
	set_meta("encounter_seed", 147)
	world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await frames(12)
	player = world.get_node("Original/Player")
	forest = world.get_node("ForetMalefique")
	thicket = forest.get_node("Thicket")
	player.set_physics_process(false)
	player.damage_invulnerability = 999
	for n in world.find_children("*", "CharacterBody3D", true, false):
		if n.name.begins_with("Couvee_") or n.name.begins_with("Araignee_"):
			n.set_physics_process(false)
	check(thicket.gates.size() == 3 and thicket.batches.is_empty(), "Three seals, no streamed batches at spawn")
	var start = player.global_position
	var layout = load("res://assets/environment/thicket/layout.res")
	var trunks = layout.get_meta("trunks")
	var route = world.get_node("CaravaneCircuit")
	var nearest := INF
	var nearest_gate := INF
	for i in ceili(route.get_route_length() * 2):
		var point = route._sample_wrapped(i * 0.5)
		if point.x > -120 or point.z > -75:
			continue
		for t in trunks:
			nearest = minf(nearest, Vector2(point.x - t.x, point.z - t.z).length() - snappedf(t.w, 0.1))
		for gate in thicket.gates:
			var q = gate.to_local(point)
			nearest_gate = minf(nearest_gate, Vector2(maxf(0, absf(q.x) - 3.85), maxf(0, absf(q.z) - 0.81)).length())
	check(
		nearest > 3.85 and nearest_gate > 3.85,
		"Actual caravan spline every 50 cm, free space to trunks %.2f m, seals %.2f m" % [nearest, nearest_gate]
	)
	var space = world.get_world_3d().direct_space_state
	var saves = root.get_node("SaveManager")
	var file = ""
	for key in ["matriarch", "east", "north"]:
		var gate = thicket.get_node(key)
		var id = str(gate.name)
		var z = gate.global_basis.z
		var center = gate.global_position
		var front = center + z * 2
		var back = center - z * 2
		player.global_position = front
		player.get_node("Nael").rotation.y = gate.rotation.y + PI
		await frames(16)
		check(
			gate.visual and gate.visual.mesh.get_surface_count() == 2 and thicket.batches.size() > 0,
			"Visible red roots " + id
		)
		var ray = PhysicsRayQueryParameters3D.create(front + Vector3.UP, back + Vector3.UP, 1)
		var hit = space.intersect_ray(ray)
		check(hit.get("collider") == gate, "Blocks before impact " + id)
		player.get_node("Nael").rotation.y = gate.rotation.y
		player.apply_claw_hit()
		check(not gate.opened, "Turning away cannot destroy roots " + id)
		player.get_node("Nael").rotation.y = gate.rotation.y + PI
		player.apply_claw_hit()
		await frames(64)
		check(
			gate.opened and gate.collision_layer == 0 and not gate.visual and space.intersect_ray(ray).is_empty(),
			"Claw opens from outside " + id
		)
		player.global_position = front + Vector3.UP * 0.65
		for step in 80:
			await physics_frame
			player.velocity = -z * 3.6 + Vector3.DOWN * 2.8
			player.move_and_slide()
		player.velocity = Vector3.ZERO
		print("CROSS ", id, " ", gate.to_local(player.global_position))
		check(gate.to_local(player.global_position).z < -1.5, "Player walks through " + id)
		player.global_position = gate.leader.global_position
		for i in 100:
			gate.update_range(player.global_position)
		check(gate.opened, "Does not grow back in the arena " + id)
		# A body in the opening also prevents regrowth after retreat.
		var blocker = StaticBody3D.new()
		blocker.collision_layer = 4
		var collider = CollisionShape3D.new()
		collider.shape = SphereShape3D.new()
		blocker.add_child(collider)
		world.add_child(blocker)
		blocker.global_position = center + Vector3.UP
		player.global_position = start
		await frames(18)
		check(gate.opened, "Never closes on a creature " + id)
		blocker.queue_free()
		await frames(18)
		check(not gate.opened and gate.collision_layer == 1, "Regrows on full retreat " + id)
		player.global_position = back
		player.get_node("Nael").rotation.y = gate.rotation.y
		await frames(16)
		player.apply_claw_hit()
		await frames(64)
		check(gate.opened, "Claw opens from inside " + id)
		player.global_position = start
		await frames(18)
		if id == "east":
			player.global_position = front + Vector3.UP * 0.45
			await frames(16)
			var axe = load("res://scripts/world_axe.gd").new()
			world.add_child(axe)
			axe.shooter = player
			axe.global_position = front + Vector3.UP
			axe.velocity = -z * 16.0
			axe.flight = true
			await frames(60)
			check(gate.opened and not axe.flight, "A thrown axe opens the seal")
			axe.queue_free()
			player.global_position = start
			await frames(18)
		player.global_position = center + z * 4 + Vector3.UP * 0.44
		await frames(16)
		if id == "east":
			var nova = load("res://scripts/spells/primordial_nova.gd").new()
			world.add_child(nova)
			nova.global_position = player.global_position
		else:
			player.fireball_target_locked = true
			player.fireball_target = center + Vector3.UP
			var line = PhysicsRayQueryParameters3D.create(
				player.global_position + Vector3.UP, player.fireball_target, 5
			)
			check(space.intersect_ray(line).get("collider") == gate, "Clear sight of the heart " + id)
			player.spawn_fireball()
		await frames(84)
		check(gate.opened, "Real spell opens " + id)
		if id == "north":
			player.global_position = center + Vector3.UP * 0.45
			file = saves.save_game("Thicket", "user://thicket.json")
		player.global_position = start
		await frames(20)
		if id == "north":
			continue
		gate.leader.take_damage(9999, front, "nova")
		await frames(6)
		check(not thicket.has_node(id) and not forest.remaining.has(id), "Permanent release " + id)
	check(thicket.batches.is_empty(), "Unload visual batches on return")
	check(await saves.load_game(file), "Load saved in the open passage")
	await frames(18)
	world = current_scene
	thicket = world.get_node("ForetMalefique/Thicket")
	check(not thicket.has_node("east") and thicket.has_node("north"), "Rebuild respects previously defeated leader")
	var restored = thicket.get_node("north")
	check(
		(
			restored.opened
			and restored.collision_layer == 0
			and restored.global_position.distance_to(world.get_node("Original/Player").global_position) < 2
		),
		"No seal on player after load"
	)
	world.queue_free()
	await preload("res://tests/finish_audio.gd").drain(self)
	print("THICKET FAILURES ", errors)
	quit(1 if errors else 0)
