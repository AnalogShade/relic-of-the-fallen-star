extends SceneTree
## Real world, player, journal, dialogue and disk saves. Run with --fixed-fps 60.
var failures := 0
var earned := 0
var p
var qm
var dm
var obs

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1

func frames(count: int) -> void:
	for i in count: await physics_frame

func arrive(at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = at
	await frames(26)

func reload_world() -> void:
	var saves := root.get_node("SaveManager")
	var path: String = saves.save_game("Nacre test", "user://nacre_test_%s.json" % Time.get_ticks_usec())
	check(not path.is_empty() and await saves.load_game_from_file(path), "Save and load the world")
	saves.delete_save(path)
	obs = current_scene.get_node("NacreObservatory")
	p = current_scene.get_node("Original/Player")
	await frames(26)

func run() -> void:
	qm = root.get_node("QuestManager")
	dm = root.get_node("DialogueManager")
	root.get_node("Progression").experience_gained.connect(func(value, _levels): earned += value)
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for i in 15: await process_frame
	p = world.get_node("Original/Player")
	obs = world.get_node("NacreObservatory")
	await arrive(Vector3(-32, 1.25, 131))
	obs.bay.interact()
	check(dm.is_open and obs.beasts.is_empty() and not qm.is_quest_active("nacre_tide"), "Dormant before the Echo")
	dm.hide_dialogue()
	qm.complete_quest("echo_depths")
	await frames(26)
	check(qm.is_quest_active("nacre_tide") and obs.beasts.size() == 2, "Discover the bay")
	check(obs.compass.visible and obs.stairs.size() == 224, "Coast bearing and mountain path are available")
	check(obs._stairs_waypoint(obs.stairs[110], obs.SUMMIT, false) == obs.stairs[121], "Follow the winding stairway up")
	check(obs._stairs_waypoint(obs.stairs[110], obs.BAYSIDE, true) == obs.stairs[99], "Follow the winding stairway down")
	check(not obs.tower.can_interact(), "No remote interaction")
	await arrive(Vector3(-15, 3.15, 125.3))
	await frames(9)
	var before_dodge: float = p.health
	p.damage_invulnerability = 0.0
	check(p.dodge.start("move_right"), "Side dodge within the windup")
	await frames(61)
	check(p.health == before_dodge, "The locked snap misses the dodge")
	await arrive(Vector3(-32, 1.25, 131))
	# Reset the encounter before testing a stationary hit.
	await arrive(Vector3(-31, 3, 48))
	await arrive(Vector3(-32, 1.25, 131))
	var crab = obs.beasts.crab
	var ray = obs.beasts.ray
	for beast in [crab, ray]:
		var bones = beast.visual.find_children("*","Skeleton3D",true,false)[0]
		check(bones.get_bone_count() >= 25 and beast.animator.get_animation_list().size() == 5, beast.kind + " rig & animations")
		print(beast.kind, " position ",beast.global_position, " floor ",beast.get_floor_normal(), " state ",beast.state)
	await arrive(Vector3(-15, 3.15, 125.3))
	check(crab.state == crab.State.SNAP and not crab.hit_done, "Windup precedes hit")
	var clock: float = crab.clock
	qm.set_journal_open(true)
	await frames(20)
	check(qm.is_journal_open and crab.clock == clock, "Combat suspended while reading the journal")
	qm.set_journal_open(false)
	p.damage_invulnerability = 0.0
	var hp: float = p.health
	await frames(37)
	check(p.health == hp - 19, "One snap deals 19")
	await frames(42)
	check(p.health == hp - 19, "No repeated hit")
	p.get_node("Nael").rotation.y = 0
	p.global_position = crab.global_position + Vector3(0,0.2,-1.6)
	p.apply_claw_hit()
	check(crab.health < crab.max_health, "Regular melee reaches the crab")
	crab.take_damage(999, p.global_position)
	crab.take_damage(999, p.global_position)
	check(earned == 55 and qm.is_objective_completed("nacre_tide","crab") and obs.bay.hands[0].visible and not obs.bay.hands[1].visible, "Single gold hand, single reward")
	await arrive(Vector3(-32, 3, 48))
	check(obs.beasts.is_empty(), "Unload when leaving the beach")
	await arrive(Vector3(-52, 2.95, 121.5))
	check(not obs.beasts.has("crab") and obs.beasts.has("ray"), "Only the remaining encounter returns")
	ray = obs.beasts.ray
	check(ray.state == ray.State.GATHER, "Aerial windup")
	hp = p.health
	p.damage_invulnerability = 0.0
	await frames(92)
	print("Ray after dive ",ray.state," player ",p.global_position," ray ",ray.global_position)
	check(p.health == hp - 24 and ray.state == ray.State.REST, "One dive deals 24 then rests")
	p.global_position = ray.global_position + Vector3(0,-0.6,-1.4)
	p.get_node("Nael").rotation.y = 0
	p.apply_claw_hit()
	check(ray.health < ray.max_health, "Grounded opening for melee")
	ray.take_damage(999, p.global_position)
	check(earned == 125 and obs.bay.marker.visible, "Both hands restored")
	await arrive(Vector3(-32,1.25,131))
	var cam := root.get_camera_3d()
	obs.bay.interact()
	check(dm.current_choices.size() == 2 and root.get_camera_3d() == obs.puzzle_camera, "Enter the dial view")
	dm.choose(1)
	dm.hide_dialogue()
	check(root.get_camera_3d() == cam and obs._angle(1) == 1 and qm.is_quest_active("nacre_tide"), "Dismiss and keep partial solution")
	await reload_world()
	check(earned == 125 and obs._both() and obs._angle(1) == 1 and obs.beasts.is_empty(), "Saved puzzle, no respawn or duplicate XP")
	obs.bay.interact()
	dm.choose(0)
	dm.choose(1)
	check(qm.is_quest_completed("nacre_tide") and qm.is_quest_active("watch_signal") and earned == 205, "Align both hands and start the watch")
	dm.hide_dialogue()
	await arrive(Vector3(64,44.55,-72))
	print("Summit ",p.global_position," tower ",obs.tower.global_position)
	obs.tower.interact()
	check(dm.is_open and obs.tower.marker.visible and p.is_on_floor(), "Tower log is accessible")
	dm.hide_dialogue()
	check(not qm.is_objective_completed("watch_signal","summit"), "Closing the log early leaves the page")
	obs.tower.interact()
	dm._on_next_pressed()
	dm.choose(0)
	check(qm.is_objective_completed("watch_signal","summit"), "Take the page")
	var npc = current_scene.get_node("MaelorHerboriste")
	await arrive(npc.global_position + Vector3(1,0.25,0))
	npc.interact()
	check(dm.is_open and dm.current_pages.size() == 3, "Report takes priority over flowers")
	dm.hide_dialogue()
	check(qm.is_quest_active("watch_signal") and not npc.is_talking and earned == 205, "Closing the report leaves the story available")
	npc.interact()
	dm._on_next_pressed()
	dm._on_next_pressed()
	dm.choose(0)
	check(qm.is_quest_completed("watch_signal") and earned == 305 and not npc.is_talking, "Report grants the seal once")
	npc.interact()
	check(dm.current_choices.size() == 2, "Previous Maëlor quest remains available")
	dm.hide_dialogue()
	await arrive(Vector3(64,44.55,-72))
	p.damage_invulnerability = 0.3
	obs.tower.interact()
	dm.choose(0)
	check(obs.tower.can_interact(), "Recent damage blocks travel")
	await frames(22)
	obs.tower.interact()
	dm.choose(0)
	print("After choice ",p.global_position)
	await frames(43)
	print("Bay arrival ", p.global_position)
	check(obs.bay.can_interact() and p.is_on_floor(), "Arrive safely by the sea")
	check(obs.residents != null and obs.residents.get_child_count() == 2 and obs.residents.find_children("*","CollisionObject3D",true,false).is_empty(), "Freed animals return without colliders")
	obs.bay.interact()
	dm.choose(0)
	await frames(43)
	check(obs.tower.can_interact() and p.is_on_floor(), "Return safely to the tower")
	check(not obs.residents and not obs.is_processing(), "No distant ambient animation")
	await reload_world()
	check(qm.is_quest_completed("watch_signal") and obs.bay.light.visible and obs.tower.light.visible and earned == 305, "Permanent route after load")
	current_scene.queue_free()
	for i in 16: await process_frame
	print("NACRE FAILURES ", failures)
	quit(1 if failures else 0)
