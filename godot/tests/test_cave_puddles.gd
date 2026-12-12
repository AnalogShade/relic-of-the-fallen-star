extends SceneTree
## Verifies dynamic translucent cave puddles, WaterSurface indexing, real-time GPU
## WaterRippleSim wave generation when walking in puddles, and non-swimming wading depth.

var failures: Array[String] = []
var checks := 0
var save_previews := false

func _initialize() -> void:
	save_previews = "--preview" in OS.get_cmdline_user_args()
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures.append(label)

func frames(n: int) -> void:
	for _i in n:
		await physics_frame

func _measure_ripple_activity(sim: Node) -> Dictionary:
	if DisplayServer.get_name() == "headless":
		return {"max_slope": 0.0, "max_foam": 0.0, "nonzero": 0}
	await RenderingServer.frame_post_draw
	var img: Image = sim.vp_normal.get_texture().get_image()
	var max_slope := 0.0
	var max_foam := 0.0
	var nonzero := 0
	for y in range(48, 208, 2):
		for x in range(48, 208, 2):
			var c := img.get_pixel(x, y)
			var sx := absf(c.r * 2.0 - 1.0)
			var sz := absf(c.g * 2.0 - 1.0)
			var slope := maxf(sx, sz)
			if slope > 0.03:
				nonzero += 1
			max_slope = maxf(max_slope, slope)
			max_foam = maxf(max_foam, c.a)
	return {"max_slope": max_slope, "max_foam": max_foam, "nonzero": nonzero}

func _snap(filename: String) -> void:
	if not save_previews or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var dir_path := "C:/Users/Utilisateur/.gemini/antigravity/brain/ddc5f7d4-c4eb-4953-98de-3dbdee824e4e/scratch/"
	DirAccess.make_dir_recursive_absolute(dir_path)
	root.get_viewport().get_texture().get_image().save_png(dir_path + filename)
	print("SAVED_SHOT: ", dir_path + filename)

func _run() -> void:
	var cave: Node3D = load("res://scenes/interiors/cave_depths.tscn").instantiate()
	root.add_child(cave)
	current_scene = cave
	await frames(25)

	var arch := cave.get_node("Architecture")
	var water_nodes := arch.find_children("Water_Flaque*", "MeshInstance3D", true, false)
	check(water_nodes.size() == 6, "All 6 room Water_Flaque groups present (%d)" % water_nodes.size())

	var puddles_ctrl := cave.get_node_or_null("CavePuddles")
	check(puddles_ctrl != null, "CavePuddles controller attached")

	var player: CharacterBody3D = cave.get_node("Player")
	var sim: Node = player.get_node_or_null("WaterRippleSim")
	check(sim != null, "Player WaterRippleSim active in cave_depths")
	check(player.water_surface.surfaces.size() == 6, "WaterSurface indexed all 6 puddle groups (%d)" % player.water_surface.surfaces.size())

	# Check exact water detection inside Seuil puddle (Blender 26, 37 -> Godot 26, -37)
	var h_seuil: float = player.water_surface.height_at(Vector3(26.0, 8.5, -37.0))
	check(is_finite(h_seuil) and absf(h_seuil - 8.055) < 0.02, "Seuil puddle detected at ankle depth (y=%.3f)" % h_seuil)

	# Shot 1: Overview from spawn looking right at the translucent Seuil puddle + ramp
	await _snap("puddle_01_spawn_view.png")

	# Walk Nael straight into the Seuil puddle and stride through it!
	player.position = Vector3(24.8, 8.43, -36.5)
	player.velocity = Vector3.ZERO
	player.pivot.rotation.y = -2.1
	player.arm.rotation.x = -0.52
	player.arm.spring_length = 4.2
	await frames(10)

	Input.action_press("move_forward")
	await frames(48)
	check(is_finite(player.water_height), "Player detects puddle water_height while wading")
	check(not player.swimming, "Shallow puddle does not trigger swimming")
	check(sim.step_count > 5, "WaterRippleSim actively steps in cave puddle (steps=%d)" % sim.step_count)
	var metrics := await _measure_ripple_activity(sim)
	await _snap("puddle_02_walking_ripples.png")
	Input.action_release("move_forward")

	if DisplayServer.get_name() != "headless":
		print("CAVE_PUDDLE_METRICS: slope=%.3f foam=%.3f nonzero=%d" % [metrics.max_slope, metrics.max_foam, metrics.nonzero])
		check(metrics.max_slope > 0.08 and metrics.nonzero > 40, "Walking in cave puddle generates strong GPU normal-map ripples")

	# Shot 3: Vasques puddle with golems, translucent water, mist & red abyss glow
	player.position = Vector3(-17.8, -4.55, 27.6)
	player.velocity = Vector3.ZERO
	player.pivot.rotation.y = -0.95
	player.arm.rotation.x = -0.45
	player.arm.spring_length = 5.2
	await frames(15)
	Input.action_press("move_forward")
	await frames(32)
	await _snap("puddle_03_vasques_ripples.png")
	Input.action_release("move_forward")

	print("CAVE_PUDDLES_TEST ", checks, " checks / ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
