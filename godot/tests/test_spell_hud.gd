extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok:
		failures += 1

func run() -> void:
	root.get_node("MusicManager").player.stop()
	var level := Node3D.new()
	root.add_child(level)
	current_scene = level
	var bag = root.get_node("Inventory")
	var player = load("res://scenes/player.tscn").instantiate()
	player.gravity = 0
	player.position.y = 5
	level.add_child(player)
	player.fireball_sounds.clear() # This test advances combat faster than audio playback.
	await process_frame
	var fire = player.fireball_hud
	var nova = player.nova_ability.hud
	check(not fire.visible and not nova.visible, "New game hides both slots")
	bag.add_item("first_echo")
	await process_frame
	await process_frame
	check(fire.visible and not nova.visible, "First relic only reveals fireball")
	bag.add_item("primordial_wave")
	await process_frame
	await process_frame
	check(nova.visible and nova.gem_states.size() == 1, "Nova has a single charge")
	check(fire.gem_states == [3, 3], "Fireball starts full")
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var screen := root.get_texture().get_image()
		screen.get_region(Rect2(0, screen.get_height() - 225, screen.get_width(), 225)).save_png(OS.get_environment("TEMP") + "/spell_preview.png")
	player.ranged_item = "first_echo"
	for shot in 2:
		check(player.start_fireball(), "Can cast shot %d" % (shot + 1))
		for frame in 80:
			await physics_frame
			if not player.is_attacking and player.fireball_cooldown <= 0:
				break
		check(player.fireball_charges == 1 - shot, "One charge per projectile")
	player.set_physics_process(false)
	check(not player.start_fireball(), "Third shot blocked")
	check(player.fireball_recharge_left < 1.1, "Second cast preserves first recharge")
	await process_frame
	await process_frame
	check(fire.clock_overlay.visible and fire.gem_states == [0, 0], "Empty slot counts down")
	bag.add_item("sleep_dart")
	bag.equipped = "sleep_dart"
	player.ranged_item = "sleep_dart"
	check(player.start_fireball(), "Darts remain usable at zero charges")
	player.cancel_claw()
	player._tick_fireball_charges(player.fireball_recharge_left + 0.01)
	check(player.fireball_charges == 1 and is_equal_approx(player.fireball_recharge_left, 2.49), "Sequential 2.5 second recharge")
	player._tick_fireball_charges(2.5)
	check(player.fireball_charges == 2 and player.fireball_recharge_left == 0, "Full recharge stops timer")
	bag.equipped = ""
	bag.equipment.clear()
	bag.stacks.clear()
	bag.changed.emit()
	await process_frame
	await process_frame
	check(not fire.visible and not nova.visible, "New game after unlocking clears slots")
	bag.stacks.append({"id": "first_echo", "quantity": 1})
	bag.changed.emit()
	await process_frame
	await process_frame
	check(fire.visible and not nova.visible, "Legacy stacked relic reveals fireball")
	level.queue_free()
	await process_frame
	quit(int(failures > 0))
