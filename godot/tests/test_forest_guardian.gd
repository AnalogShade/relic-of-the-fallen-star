extends SceneTree
## Run with --headless --script res://tests/test_forest_guardian.gd.
const QUEST := "forest_guardian"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless" or not "--capture" in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://guardian-" + label + ".png")

func run() -> void:
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await frames(5)
	var player = world.get_node("Original/Player")
	var forest = world.get_node("ForetMalefique")
	var quests = root.get_node("QuestManager")
	var dialogue = root.get_node("DialogueManager")
	var cycle = world.get_node("Original/DayNightCycle")
	cycle.is_paused = true
	cycle.time_of_day = 12.0
	player.set_physics_process(false)
	player.get_node("Nael").set_process(false)
	player.get_node("Nael").animator.play("Nael_Idle_Breathe")
	player.pivot.rotation.y = 0.52
	player.get_node("Nael").rotation.y = 0.52 + PI
	var start = player.global_position
	check(forest.brood_count >= 18, "Broods populate on terrain")
	check(not quests.is_quest_active(QUEST), "Quest stays dormant outside forest")
	var bag = root.get_node("Inventory")
	# The entrance must always be open. Let the real pack defeat an unarmed
	# level-one player, then use the actual Nova against the same hunters.
	var trail := Vector3(-201, 11, -118)
	var query := PhysicsRayQueryParameters3D.create(trail + Vector3.UP * 15, trail - Vector3.UP * 15, 1)
	var floor_hit = world.get_world_3d().direct_space_state.intersect_ray(query)
	trail = floor_hit.position + Vector3.UP * 0.05
	player.global_position = trail
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	await frames(3)
	check(player.global_position.distance_to(trail) < 1.0 and quests.is_quest_active(QUEST), "Level one enters freely without either spell")
	var hunters = forest.get_node("Broods").find_children("Couvee_4_*", "CharacterBody3D", false, false)
	check(hunters.size() >= 4, "Hunters guard the trail from the castle")
	for tick in 120:
		await create_timer(0.1).timeout
		if player.global_position.distance_to(start) < 3.0: break
	check(player.global_position.distance_to(start) < 3.0, "Actual attacks overwhelm an undefended player and cause normal respawn")
	player.set_physics_process(false)
	player.global_position = trail
	player.damage_invulnerability = 0.0
	bag.add_item("first_echo")
	bag.add_item("primordial_wave")
	await frames(2)
	check(player.nova_ability.try_cast(), "Nova is usable after collecting the lake shard")
	await create_timer(0.8).timeout
	var defeated := 0
	for hunter in hunters:
		if not is_instance_valid(hunter) or hunter.health <= 0.0: defeated += 1
	check(defeated >= 3, "One Nova clears multiple trail hunters")
	player.damage_invulnerability = 0.0
	player.health = player.max_health
	player.global_position = forest.CLEARING + Vector3(4, 0, 7)
	await frames(3)
	check(quests.is_quest_active(QUEST) and not forest.guardian, "Flying into the clearing cannot skip spiders")
	var birds = world.get_node("ForestBirdsAmbience")
	birds.player = player
	check(birds._forest_is_silent(), "Ambient birds fall silent under the shard's influence")
	var spiders = forest.get_node("Araignees")
	var east = spiders.get_node("Araignee_Gardienne_Est")
	east.take_damage(9999, player.global_position, "fireball")
	check(east.health == east.max_health, "Shell blocks damage before nova")
	spiders.get_node("Araignee_Rodeuse_01").take_damage(9999, player.global_position)
	check(forest.remaining.size() == 3, "Roamers do not count as leaders")
	for id in ["north", "east"]:
		forest.remaining[id].take_damage(9999, player.global_position, "nova")
	await frames(2)
	check(forest.remaining.size() == 1 and not forest.guardian, "Two different leaders are insufficient")
	var partial = quests.save_to_dict()
	forest.remaining.matriarch.take_damage(9999, player.global_position, "nova")
	await frames(4)
	var boss = forest.guardian
	check(boss != null and boss.is_in_group("enemies"), "Third leader releases guardian")
	if not boss:
		quit(1)
		return
	await capture("chase")
	check(boss.fighting(), "Guardian engages on approach")
	boss.take_damage(90, player.global_position)
	player.global_position = start
	await frames(2)
	check(not boss.fighting() and boss.health == boss.max_health, "Retreat resets the fight")
	boss.take_damage(9999, player.global_position)
	check(boss.health == boss.max_health, "No sniping from outside the arena")
	player.global_position = forest.CLEARING + Vector3(1.8, 0, 1.8)
	var before = player.health
	await create_timer(1.0).timeout
	check(boss.is_on_floor() and boss.animator.current_animation == "Triple_Combo_Attack", "Grounded combo")
	check(player.health < before, "Combo hits the player")
	player.get_node("Nael").rotation.y = PI * 1.25
	player.apply_claw_hit()
	check(boss.health < boss.max_health, "Player claw can reach the guardian capsule")
	await create_timer(0.85).timeout
	await capture("combo")
	check(boss.get_node("Warning").visible, "Ground strike warns before impact")
	await create_timer(0.8).timeout
	check(boss.strike == 3 and not boss.get_node("Warning").visible, "Third strike consumes warning")
	boss.take_damage(9999, player.global_position, "nova")
	boss.take_damage(9999, player.global_position, "claw")
	check(boss.health == boss.YIELD_HEALTH and not boss.is_in_group("enemies"), "Overkill and repeated hits cannot kill guardian")
	check(not dialogue.is_open and quests.is_objective_completed(QUEST, "weaken"), "Wound saved before speech")
	var wounded = quests.save_to_dict()
	await create_timer(3.25).timeout
	check(dialogue.is_open and dialogue.current_pages.size() == 5 and boss.animator.current_animation in ["SpeakLeft", "SpeakRight"], "Dialogue follows the fall")
	var skeleton: Skeleton3D = boss.find_children("*", "Skeleton3D", true, false)[0]
	var head: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("headfront")).origin
	var neck: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_Neck")).origin
	var foot: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_LeftFoot")).origin
	check(absf(boss.to_local(neck).y - boss.to_local(foot).y) < 1.1 and boss.to_local(foot).z - boss.to_local(neck).z > 2.8, "Guardian lies stretched out on his back")
	check((head - neck).dot(boss.global_basis.x) * boss.to_local(player.global_position).x > 0.0, "Head turns toward Naël")
	await capture("rest")
	for i in 4: dialogue._on_next_pressed()
	check(boss.has_node("Birdsong"), "Birdsong returns on the last page")
	dialogue._on_next_pressed()
	check(quests.is_quest_completed(QUEST) and not dialogue.is_open, "Story completes")
	check(not birds._forest_is_silent(), "Regular birdsong resumes after the dialogue")
	await frames(2)
	check(player.get_node("CameraPivot/SpringArm3D/Camera3D").current, "Gameplay camera restored")
	var finished = quests.save_to_dict()
	root.get_node("MusicManager").stop_music()
	world.queue_free()
	await frames(2)
	# Rebuild the forest at each save boundary, including a save during the fall.
	for snapshot in [partial, wounded, finished]:
		quests.load_from_dict(JSON.parse_string(JSON.stringify(snapshot)))
		var restored = load("res://scenes/world/foret_malefique.tscn").instantiate()
		root.add_child(restored)
		current_scene = restored
		await frames(2)
		if snapshot == partial:
			check(restored.remaining.keys() == ["matriarch"] and not restored.guardian, "Only unfinished brood returns")
		else:
			var resting = restored.guardian
			check(resting and not resting.is_in_group("enemies") and resting.animator.current_animation == "Rest", "Peaceful guardian restored")
			check(quests.is_quest_completed(QUEST) == (snapshot == finished), "Dialogue completion persists independently")
		restored.queue_free()
		await frames(2)
	print("FOREST_GUARDIAN_RESULT: ", failures, " failures")
	quit(failures)
