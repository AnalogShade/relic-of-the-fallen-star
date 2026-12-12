extends SceneTree
## Run with godot --headless -s res://tests/test_level_up.gd
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ") + description)

func spawn(kind: String, where: Vector3, properties := {}):
	var enemy = load("res://scenes/%s.tscn" % kind).instantiate()
	enemy.position = where
	if kind == "bandit": enemy.corpse_lifetime = 0.1
	for key in properties: enemy.set(key, properties[key])
	current_scene.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.combat.set_process(false)
	return enemy

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var player = load("res://scenes/player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	var camera: Camera3D = player.arm.get_node("Camera3D")
	camera.h_offset = 0.07
	var xp = root.get_node("Progression")
	xp.load_from_dict({"level": 2, "attributes": {"vitality": 2}})
	player.restore_health(1.0)
	xp.add_experience(260)
	check(player.health == 1 and not player.has_node("LevelUpBurst"), "Load and partial XP do not heal or trigger a wave")

	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.position = Vector3(1.5, 0.6, 0)
	wall.add_child(collider)
	world.add_child(wall)
	var blocked = spawn("bandit", Vector3(3, 0, 0))
	var far = spawn("bandit", Vector3(0, 0, 4.2))
	var above = spawn("bandit", Vector3(0, 3, 0))
	var elite = spawn("golem", Vector3(-2, 0, 0), {"golem_type": "grand"})
	var matriarch = spawn("araignee", Vector3(-3, 0, -2), {"spider_scale": 3.4, "max_health": 280.0})
	var armored = spawn("araignee", Vector3(-1, 0, 2), {"corrupted_carapace": true})
	var bandit = spawn("bandit", Vector3(0, 0, -1))
	var spider = spawn("araignee", Vector3(0, 0, -2))
	var golem = spawn("golem", Vector3(0, 0, -3))
	for i in 5:
		spawn("golem", Vector3(0.2 * (i - 2), 0, -2.5))
	spawn("bandit", Vector3(0, 0, 2))
	spawn("bandit", Vector3(0, 0, 4))
	var source = spawn("bandit", Vector3(-1, 0, 0))
	var removed = spawn("bandit", Vector3(0, 0, 3.7))
	await physics_frame
	source.take_damage(150.0, Vector3.ZERO)
	check(player.health == 61 and xp.level == 3, "Immediate heal uses 50% of maximum including vitality")
	var burst = player.get_node("LevelUpBurst")
	var banner = player.find_child("LevelUpBanner", true, false)
	check(burst.sound.bus == "SFX" and burst.sound.playing, "Level sound plays on the effects bus")
	check(banner.visible and banner.mouse_filter == Control.MOUSE_FILTER_IGNORE and "3" in banner.detail.text, "Banner announces the new level without intercepting input")
	check(bandit.health > 0, "Damage waits for the expanding front")
	removed.free()
	var newcomer = spawn("bandit", Vector3(0, 0, 3.5))
	await physics_frame
	await physics_frame
	paused = true
	var age: float = burst.elapsed
	await process_frame
	await process_frame
	check(burst.elapsed == age, "Pause freezes the effect")
	paused = false
	player.position = Vector3(0.6, 0, 0)
	await create_timer(0.65).timeout
	check(burst.wave.global_position.x == 0 and burst.global_position.x == player.position.x, "Wave stays in place while aura follows the player")
	check(bandit.health == 0 and spider.health == 0 and not is_instance_valid(golem), "Ordinary enemies die through their normal handlers")
	check(blocked.health == 100 and far.health == 100 and above.health == 100, "Walls, floors and range protect other enemies")
	check(newcomer.health == 100, "A new encounter cannot be hit by a previous encounter's wave")
	check(armored.corrupted_carapace and armored.health == armored.max_health, "Only the primordial nova can break a shell")
	check(burst.targets.is_empty(), "No pending wave targets remain after expansion")
	check(elite.health == 157.5 and matriarch.health == 252, "Great golem and exposed matriarch each take one limited hit")
	check(xp.level == 4 and xp.experience == 10 and player.health == 120, "Chain rewards grant XP once and healing caps at full health")
	check(banner.points == 4 and "4" in banner.detail.text and burst.elapsed > 0.5, "Chain levels merge without restarting the wave")
	check(is_equal_approx(camera.h_offset, 0.07), "Camera offset restored")
	xp.add_experience(1)
	check(banner.points == 4 and banner.visible, "Further XP cannot erase the banner")
	player.restore_health(1.0)
	player.fireball_aiming = true
	xp.add_experience(1889)
	check(player.health == 120 and xp.level == 6 and banner.points == 8, "Two levels in one award grant both heals and all points")
	await physics_frame
	await physics_frame
	check(is_equal_approx(camera.h_offset, 0.07) and camera.v_offset == 0.0, "Aiming suppresses camera shake")
	await create_timer(3.3).timeout
	check(not is_instance_valid(banner) and not player.has_node("LevelUpBurst"), "Effects and banner clean themselves up")
	world.remove_child(player)
	player.health = 12
	xp.add_experience(xp.experience_required())
	check(player.health == 12 and not player.has_node("LevelUpBurst") and not player.find_child("LevelUpBanner", true, false), "Parked outdoor player ignores indoor rewards")
	player.free()
	print("LEVEL_UP_RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
