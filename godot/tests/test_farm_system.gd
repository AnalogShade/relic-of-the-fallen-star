extends SceneTree
## Headless verification of the castle plains farmhouse, Éline quest, wheat harvesting,
## stone millstone grinding into flour, and unlocked farmhouse interior.

func _fail(msg: String) -> void:
	printerr("FAIL: " + msg)
	quit(1)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world_scene := load("res://scenes/world/open_world.tscn") as PackedScene
	if world_scene == null:
		_fail("Could not load open_world.tscn")
		return
	var world := world_scene.instantiate()
	root.add_child(world)
	current_scene = world

	# Wait a few physics frames for open_world._configure_world and fermette_chateau._build_when_ready
	for _i in range(6):
		await physics_frame
		await process_frame

	var farm := world.find_child("FermetteChateau", true, false) as Node3D
	if farm == null:
		_fail("FermetteChateau not found in open_world")
		return

	var house := farm.get_node_or_null("FarmhouseExterior") as Node3D
	var portal := house.get_node_or_null("FarmhousePortal") if house else null
	var mill := farm.get_node_or_null("MillStation") as Node3D
	var wheat_mm := farm.get_node_or_null("WheatFieldMultiMesh") as MultiMeshInstance3D
	var harvest_grp := farm.get_node_or_null("HarvestableWheat") as Node3D
	var farmer := farm.get_node_or_null("ElineFermiere") as CharacterBody3D

	if house == null or portal == null or mill == null or wheat_mm == null or harvest_grp == null or farmer == null:
		_fail("Missing core farmhouse children: house=%s portal=%s mill=%s mm=%s harvest=%s farmer=%s" % [
			house != null, portal != null, mill != null, wheat_mm != null, harvest_grp != null, farmer != null
		])
		return

	print("OK: FarmhouseExterior at ", house.global_position)
	print("OK: MillStation at ", mill.global_position, " wheel=", mill.wheel != null)
	print("OK: WheatFieldMultiMesh instances=", wheat_mm.multimesh.instance_count)
	print("OK: HarvestableWheat count=", harvest_grp.get_child_count())


	if wheat_mm.multimesh.instance_count < 300:
		_fail("Expected >= 300 wheat tufts, got %d" % wheat_mm.multimesh.instance_count)
		return
	if harvest_grp.get_child_count() < 10:
		_fail("Expected >= 10 harvestable wheat sheaves, got %d" % harvest_grp.get_child_count())
		return
	if mill.wheel == null:
		_fail("MillstoneWheel not bound on MillStation")
		return
	if farmer.animator != null:
		_fail("Farmer model was loaded at the distant forest spawn")
		return
	# The NPC's mesh and animation clips stream in on approach.
	var player := get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		_fail("Player not found")
		return
	player.global_position = Vector3(-154.0, 11.4, -3.0)
	await physics_frame
	await process_frame
	if farmer.walk_clip == &"" or farmer.idle_clip == &"":
		_fail("Farmer missing Walk/Idle animations: walk=%s idle=%s" % [farmer.walk_clip, farmer.idle_clip])
		return
	print("OK: ElineFermiere at ", farmer.global_position, " walk=", farmer.walk_clip, " idle=", farmer.idle_clip)
	var idle_anim: Animation = farmer.animator.get_animation(farmer.idle_clip)
	var walk_anim: Animation = farmer.animator.get_animation(farmer.walk_clip)
	if absf(idle_anim.length - walk_anim.length) < 0.25:
		_fail("Farmer_Idle (%.3fs) appears duplicated from Farmer_Walk (%.3fs)" % [idle_anim.length, walk_anim.length])
		return
	# Verify Farmer_Idle explicitly keeps legs stationary rather than walking in place
	var checked_leg := false
	for t in range(idle_anim.get_track_count()):
		var tp := str(idle_anim.track_get_path(t))
		if "LeftUpLeg" in tp or "RightUpLeg" in tp:
			checked_leg = true
			var kcount := idle_anim.track_get_key_count(t)
			if kcount >= 2:
				var q0: Quaternion = idle_anim.track_get_key_value(t, 0)
				var qmid: Quaternion = idle_anim.track_get_key_value(t, kcount / 2)
				if q0.angle_to(qmid) > 0.08:
					_fail("Farmer_Idle leg track %s swings too much (%.3f rad) - would walk in place!" % [tp, q0.angle_to(qmid)])
					return
	if not checked_leg:
		_fail("Farmer_Idle missing leg tracks (would freeze legs mid-stride after walking)")
		return
	print("OK: Farmer_Idle (%.2fs) is distinct from Farmer_Walk (%.2fs) with grounded legs" % [idle_anim.length, walk_anim.length])

	# Verify full gameplay loop
	var inv := root.get_node("/root/Inventory")
	var qm := root.get_node("/root/QuestManager")
	var dm := root.get_node("/root/DialogueManager")

	# 1. Portal locked before quest
	if portal.FARMER.is_farmhouse_unlocked():
		_fail("Farmhouse should be locked before quest")
		return
	print("OK: Farmhouse locked before quest -> ", portal.interaction_text())

	# 1b. Verify Éline patrols smoothly in the open courtyard without hitting walls or walking in place
	player.global_position = Vector3(-154.0, 11.4, -3.0)
	var start_pos := farmer.global_position
	farmer.pause_timer = 0.0
	var wall_hits := 0
	var walk_while_still := 0
	for _step in range(180): # ~3 seconds of physics
		player.velocity = Vector3.ZERO
		var prev_p := farmer.global_position
		await physics_frame
		var moved_xz := Vector2(farmer.global_position.x - prev_p.x, farmer.global_position.z - prev_p.z).length()
		for ci in range(farmer.get_slide_collision_count()):
			if absf(farmer.get_slide_collision(ci).get_normal().y) < 0.7:
				wall_hits += 1
		if farmer.animator.current_animation == farmer.walk_clip and farmer.animator.speed_scale > 0.05 and moved_xz < 0.002:
			walk_while_still += 1
	var travel_dist := Vector2(farmer.global_position.x - start_pos.x, farmer.global_position.z - start_pos.z).length()
	if travel_dist < 1.2 or farmer.stuck_timer > 0.25 or wall_hits > 0 or walk_while_still > 0:
		_fail("Éline should patrol smoothly without hitting walls or walking in place (travel=%.2f stuck=%.2f wall_hits=%d walk_still=%d)" % [
			travel_dist, farmer.stuck_timer, wall_hits, walk_while_still
		])
		return
	print("OK: Éline patrolled %.2f m cleanly in open courtyard (wall_hits=%d walk_still=%d)" % [travel_dist, wall_hits, walk_while_still])

	# 1c. Verify Éline stops walking (switches to Idle) instead of walking in place if boxed in by an obstacle
	var blocker := StaticBody3D.new()
	blocker.name = "TestBlockerBox"
	blocker.collision_layer = 1
	blocker.collision_mask = 1
	for offset in [Vector3(0.75, 0.8, 0.0), Vector3(-0.75, 0.8, 0.0), Vector3(0.0, 0.8, 0.75), Vector3(0.0, 0.8, -0.75)]:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.5, 1.8, 0.25) if absf(offset.z) > 0.1 else Vector3(0.25, 1.8, 1.5)
		cs.shape = bx
		cs.position = offset
		blocker.add_child(cs)
	blocker.position = farmer.global_position
	farm.add_child(blocker)
	farmer.pause_timer = 0.0
	var blocked_walk_frames := 0
	for _step in range(30):
		player.velocity = Vector3.ZERO
		await physics_frame
		if farmer.animator.current_animation == farmer.walk_clip and farmer.animator.speed_scale > 0.05:
			blocked_walk_frames += 1
	blocker.queue_free()
	await physics_frame
	if blocked_walk_frames > 1:
		_fail("Éline walked in place while boxed in (%d frames in Farmer_Walk)" % blocked_walk_frames)
		return
	print("OK: Éline immediately stops walking (Farmer_Idle) when boxed in (walk_frames=%d)" % blocked_walk_frames)

	# 2. Talk to Éline to start quest + verify live FR/EN switching in Astral Dialogue UI
	var loc := root.get_node("/root/Localization")
	var orig_lang: String = loc.get_language()
	loc.set_language("fr")
	player.global_position = farmer.global_position + Vector3(0.0, 0.0, 1.4)
	await physics_frame
	if not farmer.can_interact():
		_fail("Player should be able to interact with Éline")
		return
	farmer.interact()
	if not dm.is_open:
		_fail("Dialogue should open when talking to Éline")
		return
	if dm.speaker_label.text != "ÉLINE LA FERMIÈRE" or not ("ouvrage" in dm.rich_text.text):
		_fail("FR dialogue text mismatch: speaker=%s text=%s" % [dm.speaker_label.text, dm.rich_text.text])
		return
	loc.set_language("en")
	await process_frame
	if dm.speaker_label.text != "ÉLINE THE FARMER" or not ("hands full" in dm.rich_text.text) or dm.next_btn.text != "Next  ▶  [ Space ]":
		_fail("EN live dialogue switch failed: speaker=%s btn=%s text=%s" % [dm.speaker_label.text, dm.next_btn.text, dm.rich_text.text])
		return
	loc.set_language(orig_lang)
	await process_frame
	print("OK: Astral Dialogue UI switches FR <-> EN live!")
	# Advance dialogue pages to close and trigger callback
	var guard := 0
	while dm.is_open and guard < 10:
		dm.next_btn.pressed.emit()
		guard += 1
	if not qm.is_quest_active("wheat_harvest"):
		_fail("Quest wheat_harvest should be active after intro dialogue")
		return
	print("OK: Quest wheat_harvest started!")

	# 3. Harvest 6 wheat sheaves
	for i in range(6):
		var sheaf := harvest_grp.get_child(i) as Node3D
		player.global_position = sheaf.global_position + Vector3(0.0, 0.2, 0.8)
		await physics_frame
		if not sheaf.can_interact():
			_fail("Sheaf %d should be interactable" % i)
			return
		sheaf.interact()
		if not sheaf.is_harvested():
			_fail("Sheaf %d should be marked harvested" % i)
			return
	if inv.get_item_count("wheat") != 6:
		_fail("Expected 6 wheat in inventory, got %d" % inv.get_item_count("wheat"))
		return
	if not qm.is_objective_completed("wheat_harvest", 1):
		_fail("Objective 1 (harvest_wheat) should be completed after 6 sheaves")
		return
	print("OK: Harvested 6 wheat sheaves, objective 1 completed!")

	# 4. Return to Éline -> complete quest, receive bonus wheat, unlock farmhouse
	player.global_position = farmer.global_position + Vector3(0.0, 0.0, 1.4)
	await physics_frame
	farmer.interact()
	guard = 0
	while dm.is_open and guard < 10:
		dm.next_btn.pressed.emit()
		guard += 1
	if not qm.is_quest_completed("wheat_harvest"):
		_fail("Quest wheat_harvest should be completed after returning to Éline")
		return
	if inv.get_item_count("wheat") != 10:
		_fail("Expected 10 wheat (6 harvested + 4 reward), got %d" % inv.get_item_count("wheat"))
		return
	if not portal.FARMER.is_farmhouse_unlocked():
		_fail("Farmhouse should be unlocked after quest completion")
		return
	print("OK: Quest completed! Wheat=10, Farmhouse unlocked -> ", portal.interaction_text())

	# 5. Grind wheat at the millstone -> 2 wheat -> 1 flour
	player.global_position = mill.global_position + Vector3(0.0, 0.2, 1.5)
	await physics_frame
	if not mill.can_interact():
		_fail("MillStation should be interactable")
		return
	mill.interact()
	if not mill.grinding:
		_fail("MillStation should start grinding")
		return
	# Fast-forward grind completion
	mill._process(2.5)
	if inv.get_item_count("wheat") != 8 or inv.get_item_count("flour") != 1:
		_fail("Expected wheat=8, flour=1 after milling; got wheat=%d flour=%d" % [
			inv.get_item_count("wheat"), inv.get_item_count("flour")
		])
		return
	print("OK: Millstone ground 2 wheat into 1 flour! (wheat=8, flour=1)")

	# 6. Verify interior scene loads cleanly
	var room_scene := load("res://scenes/interiors/farmhouse_room.tscn") as PackedScene
	if room_scene == null:
		_fail("Could not load farmhouse_room.tscn")
		return
	var room := room_scene.instantiate()
	root.add_child(room)
	await physics_frame
	if room.get_node_or_null("FarmhouseExit") == null:
		_fail("FarmhouseExit missing in farmhouse_room.tscn")
		return
	print("OK: farmhouse_room.tscn loaded cleanly with exit portal!")

	player.global_position = Vector3.ZERO
	for i in 3:
		await process_frame
	if farmer.animator != null or farmer.visual.model != null:
		_fail("Farmer model was not released after leaving the farm")
		return
	player.global_position = Vector3(-154, 11.4, -3)
	await physics_frame
	await process_frame
	if not farmer.animator or not portal.FARMER.is_farmhouse_unlocked():
		_fail("Returning to the farm lost the farmer or quest state")
		return
	print("ALL FARM SYSTEM TESTS PASSED!")
	quit(0)
