extends SceneTree
## Run against the assembled world, including the real dialogue and save systems.
var failed := false

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failed = true

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var qm := root.get_node("QuestManager")
	var dm := root.get_node("DialogueManager")
	var progress := root.get_node("Progression")
	var saves := root.get_node("SaveManager")
	var world: Node = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for i in 12: await process_frame
	await physics_frame
	var npc := world.get_node("MaelorHerboriste")
	var actor := world.get_node("Original/Player")
	var sites := world.get_node("StreamBlooms")
	var bridge := world.get_node("PontRuisseau")
	var blocked := 0
	for plant in get_nodes_in_group("dream_fern"):
		if bridge.covers_plant(plant.global_position.x, plant.global_position.z):
			blocked += 1
	check(blocked == 0, "No harvest prompts under the bridge deck")
	blocked = 0
	# The dummy renderer does not retain MultiMesh transforms.
	var layers := ["FougeresDetaillees", "HerbesDetaillees", "StreamGrassTrial"]
	for layer in layers:
		if DisplayServer.get_name() == "headless": break
		for batch in world.get_node(layer).find_children("*", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = batch.multimesh
			var count := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for i in count:
				var p: Vector3 = batch.global_transform * mm.get_instance_transform(i).origin
				if bridge.covers_plant(p.x, p.z): blocked += 1
	if DisplayServer.get_name() != "headless":
		check(blocked == 0, "No plants under the bridge deck")
	var visible_roots := 0
	var active_shapes := 0
	for node in world.get_node("Original/EnvironmentArt/TreeVariants").get_children():
		if not "TEST_Wood_Racine" in str(node.name): continue
		if node.visible: visible_roots += 1
		for col in node.find_children("*", "CollisionShape3D", true, false):
			if not col.disabled and col.get_parent().collision_layer != 0:
				active_shapes += 1
				check(node.visible and col.shape.get_faces().size() == 240, "Grounded root collision matches its visible tree")
	check(visible_roots == 4 and active_shapes == 4, "Four root clusters and four active shapes")
	for site in sites.get_children():
		var p: Vector3 = site.global_position
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p - Vector3.UP, 1)
		var hit := root.get_world_3d().direct_space_state.intersect_ray(q)
		check(not hit.is_empty() and absf(hit.position.y - p.y) < 0.04, str(site.name) + " is on clear ground")
		check(site.action.is_empty() and not site.flowers.visible, "No interaction before the Echo")
	qm.complete_quest("echo_depths")
	await physics_frame
	await physics_frame
	actor.set_physics_process(false)
	actor.global_position = npc.global_position + Vector3.RIGHT
	npc.interact()
	check(dm.current_choices.size() == 2, "Maëlor offers an optional quest")
	dm.hide_dialogue()
	check(not npc.is_talking and not qm.is_quest_active("stream_bloom"), "Dismissal releases Maëlor")
	npc.interact()
	dm.choose(0)
	check(qm.is_quest_active("stream_bloom"), "Observation accepted")
	for id in ["lower", "upper"]:
		var site := sites.get_node(id)
		check(not site.can_interact(), "Cannot observe from afar")
		actor.global_position = site.global_position + Vector3.UP * 0.45
		site.interact()
		check(dm.is_open, "Read " + id)
		dm.hide_dialogue()
		check(qm.is_objective_completed("stream_bloom", id) and not site.can_interact(), "Record observation once")
	actor.global_position = npc.global_position + Vector3.RIGHT
	npc.interact()
	dm.hide_dialogue()
	check(qm.is_quest_completed("stream_bloom") and progress.experience == 45, "Report and earn 45 XP")
	npc.interact()
	dm.choose(0)
	check(qm.is_quest_active("home_seed") and sites.get_node("window").action.is_empty(), "Must find seed before planting")
	var lower := sites.get_node("lower")
	actor.global_position = lower.global_position + Vector3.UP * 0.45
	lower.interact()
	dm.hide_dialogue()
	check(qm.is_objective_completed("home_seed", "seed"), "Seed found")
	for id in ["window", "fence"]:
		var site := sites.get_node(id)
		actor.global_position = site.global_position + Vector3.UP * 0.45
		site.interact()
		dm.choose(1 if id == "window" else 0)
		if id == "window": check(qm.is_quest_active("home_seed"), "Can reconsider planting site")
	check(qm.is_quest_completed("home_seed") and progress.experience == 80, "Planting gives 35 XP")
	check(not sites.get_node("fence").can_interact(), "Cannot plant twice")
	if not failed:
		var path: String = saves.save_game("Stream test", "user://stream_test_%s.json" % Time.get_ticks_usec())
		check(not path.is_empty() and await saves.load_game_from_file(path), "Reload game")
		saves.delete_save(path)
		var restored := current_scene.get_node("StreamBlooms")
		check(restored.get_node("fence").flowers.visible and not restored.get_node("window").flowers.visible, "Correct bed in restored world")
		check(qm.is_quest_completed("home_seed") and progress.experience == 80, "No duplicate XP on load")
	current_scene.queue_free()
	for i in 4: await process_frame
	quit(1 if failed else 0)
