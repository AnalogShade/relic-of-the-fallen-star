extends SceneTree

var failures: Array[String] = []
var actor
var level: Node3D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures.append(label)

func frames(n: int) -> void:
	for _i in n:
		await physics_frame
		await process_frame

func box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	body.position = pos
	level.add_child(body)
	return body

func spawn_bandit(pos: Vector3, label: String):
	var b = load("res://scenes/bandit.tscn").instantiate()
	b.name = label
	b.position = pos
	b.temperament = "equilibre"
	level.add_child(b)
	return b

func spawn_spider(pos: Vector3, label: String):
	var s = load("res://scenes/araignee.tscn").instantiate()
	s.name = label
	s.position = pos
	s.temperament = "equilibre"
	level.add_child(s)
	return s

func run() -> void:
	level = Node3D.new()
	root.add_child(level)
	current_scene = level
	box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))

	actor = load("res://scenes/player.tscn").instantiate()
	actor.position = Vector3(0, 0.425, 0)
	level.add_child(actor)
	await frames(15)

	var ap: AnimationPlayer = actor.get_node("Nael").animator
	check(ap.has_animation("Nael_Dive_Kick"), "Nael_Dive_Kick animation imported in nael.glb")
	if ap.has_animation("Nael_Dive_Kick"):
		var clip := ap.get_animation("Nael_Dive_Kick")
		check(is_equal_approx(clip.length, 25.0 / 30.0), "Nael_Dive_Kick length matches 26 frames at 30 FPS")
	for existing in ["Nael_Idle_Breathe", "Nael_Run", "Nael_FrontFlip_InPlace", "Nael_Claw", "esquive_front"]:
		check(ap.has_animation(existing), "Existing clip preserved: " + existing)

	check(actor.dive_kick != null, "DiveKick controller attached to player")
	check(actor.dive_kick.whoosh_sound != null, "Dive kick whoosh SFX loaded")
	check(actor.dive_kick.impact_sound != null, "Dive kick impact SFX loaded")

	# 1. Cannot dive kick while grounded or during first jump (before double jump)
	check(not actor.dive_kick.try_start(), "Cannot dive kick on floor")
	actor.velocity.y = actor.jump_speed
	actor.jumped_this_air = true
	actor.air_jump_used = false
	await frames(6)
	check(not actor.is_on_floor(), "Player airborne on single jump")
	check(not actor.dive_kick.try_start(), "Cannot dive kick before double jump")

	# 2. Trigger double jump (front flip) -> request_claw() triggers Dive Kick!
	var direct_bandit = spawn_bandit(Vector3(0.0, 0.0, -2.0), "DirectBandit")
	var aoe_bandit = spawn_bandit(Vector3(2.8, 0.0, -2.0), "AoeBandit")
	var far_bandit = spawn_bandit(Vector3(9.5, 0.0, -2.0), "FarBandit")
	var aoe_spider = spawn_spider(Vector3(-2.6, 0.0, -2.0), "AoeSpider")
	await frames(8)

	var direct_hp0: float = direct_bandit.health
	var aoe_hp0: float = aoe_bandit.health
	var far_hp0: float = far_bandit.health
	var spider_hp0: float = aoe_spider.health
	var direct_y0: float = direct_bandit.global_position.y
	var aoe_y0: float = aoe_bandit.global_position.y
	var spider_y0: float = aoe_spider.global_position.y
	var aoe_pos0: Vector3 = aoe_bandit.global_position

	# Place Nael mid-air in double jump above/behind DirectBandit looking toward -Z
	actor.global_position = Vector3(0.0, 3.6, -0.4)
	actor.pivot.rotation.y = 0.0
	actor.jumped_this_air = true
	actor.air_jump_used = true
	actor.velocity = Vector3(0.0, 4.0, 0.0)
	actor.get_node("Nael").play_air_jump()
	await frames(2)

	actor.request_claw()
	check(actor.dive_kick.active and actor.dive_kick.phase == "diving", "Double jump + attack click starts Dive Kick")
	check(ap.assigned_animation == "Nael_Dive_Kick", "Plays Nael_Dive_Kick animation")

	await frames(2)
	check(actor.velocity.y <= -18.0, "Nael plunges rapidly downward (vy=%.1f)" % actor.velocity.y)

	# Step through impact & airborne launch of enemies
	var direct_peak_y := direct_y0
	var aoe_peak_y := aoe_y0
	var spider_peak_y := spider_y0
	var direct_was_knockdown := false
	var aoe_was_knockdown := false
	var spider_was_knockdown := false
	var impact_point := Vector3.ZERO

	for _i in 45:
		await frames(1)
		if impact_point == Vector3.ZERO and actor.dive_kick.impact_triggered:
			impact_point = actor.global_position
		direct_peak_y = maxf(direct_peak_y, direct_bandit.global_position.y)
		aoe_peak_y = maxf(aoe_peak_y, aoe_bandit.global_position.y)
		spider_peak_y = maxf(spider_peak_y, aoe_spider.global_position.y)
		if direct_bandit.combat.phase == "knockdown":
			direct_was_knockdown = true
		if aoe_bandit.combat.phase == "knockdown":
			aoe_was_knockdown = true
		if aoe_spider.combat.phase == "knockdown":
			spider_was_knockdown = true

	check(actor.dive_kick.impact_triggered or not actor.dive_kick.active, "Dive kick impacted and finished cleanly")
	check(not actor.dive_kick.active, "Dive kick exits active state after landing recovery")
	check(direct_bandit.health < direct_hp0 - 30.0, "Direct target took heavy damage (%.1f -> %.1f)" % [direct_hp0, direct_bandit.health])
	check(direct_peak_y > direct_y0 + 0.45, "Direct target launched into the air (peak +%.2fm)" % (direct_peak_y - direct_y0))
	check(direct_was_knockdown, "Direct target entered knockdown/stun state")

	check(aoe_bandit.health < aoe_hp0 - 15.0, "Nearby AoE bandit took shockwave damage (%.1f -> %.1f)" % [aoe_hp0, aoe_bandit.health])
	check(aoe_peak_y > aoe_y0 + 0.3, "Nearby AoE bandit launched into the air (peak +%.2fm)" % (aoe_peak_y - aoe_y0))
	check(aoe_bandit.global_position.distance_to(aoe_pos0) > 1.2, "Nearby AoE bandit knocked flying outward (%.2fm)" % aoe_bandit.global_position.distance_to(aoe_pos0))
	check(aoe_was_knockdown, "Nearby AoE bandit entered knockdown/stun state")

	check(aoe_spider.health < spider_hp0 - 15.0, "Nearby AoE spider took shockwave damage (%.1f -> %.1f)" % [spider_hp0, aoe_spider.health])
	check(spider_peak_y > spider_y0 + 0.25, "Nearby AoE spider launched into the air (peak +%.2fm)" % (spider_peak_y - spider_y0))
	check(spider_was_knockdown, "Nearby AoE spider entered knockdown/stun state")

	check(is_equal_approx(far_bandit.health, far_hp0), "Out-of-range enemy completely unaffected")

	# Wait for knockdown stun to expire and verify clean upright recovery
	await frames(140)
	check(direct_bandit.combat.phase != "knockdown", "Direct bandit recovers from knockdown stun")
	check(absf(aoe_spider.visual.rotation.x) < 0.05, "Spider restores upright visual pitch after knockdown")

	print("TOTAL FAILURES: %d" % failures.size())
	quit(0 if failures.is_empty() else 1)
