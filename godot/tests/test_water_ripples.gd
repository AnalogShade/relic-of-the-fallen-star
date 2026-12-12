extends SceneTree

var failures: Array[String] = []
var save_previews := false

func _initialize() -> void:
	save_previews = "--preview" in OS.get_cmdline_user_args()
	call_deferred("run_test")

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures.append(label)

func _step_frames(count: int) -> void:
	for _i in count:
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
	return {"max_slope": max_slope, "max_foam": max_foam, "nonzero": nonzero, "image": img}

func _save_shot(filename: String) -> void:
	if not save_previews or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var dir_path := "C:/Users/Utilisateur/.gemini/antigravity/brain/f749f620-d629-43dd-a2fb-c99867798bd2/scratch/"
	DirAccess.make_dir_recursive_absolute(dir_path)
	get_root().get_texture().get_image().save_png(dir_path + filename)

func _find_stream_point(p: Node) -> Vector3:
	for z in [45.0, 55.0, 65.0, 75.0, 30.0, 15.0, 0.0]:
		for x in [0.0, -2.0, 2.0, -4.0, 4.0, -6.0, 6.0]:
			var pt := Vector3(x, 0.0, z)
			var h: float = p.water_surface.height_at(pt)
			if is_finite(h):
				return Vector3(x, h, z)
	return Vector3.INF

func run_test() -> void:
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _step_frames(15)

	var p = world.get_node("Original/Player")
	var sim = p.get_node_or_null("WaterRippleSim")
	check(sim != null, "Player initializes WaterRippleSim")
	if sim == null:
		quit(1)
		return

	var pivot: Node3D = p.get_node("CameraPivot")
	var spring: SpringArm3D = pivot.get_node("SpringArm3D")

	# 1. OCEAN SWIMMING TEST (similar camera framing to user screenshot)
	var ocean_pt := Vector3(45.0, 0.0, 195.0)
	var ocean_h: float = p.water_surface.height_at(ocean_pt)
	check(is_finite(ocean_h), "Ocean surface detected at test point")
	p.global_position = Vector3(ocean_pt.x, ocean_h - p.float_depth, ocean_pt.z)
	p.velocity = Vector3.ZERO
	pivot.rotation = Vector3(-0.38, 0.4, 0.0)
	spring.spring_length = 4.6
	await _step_frames(45)
	check(p.swimming, "Anaelle swims in ocean")
	check(sim.step_count > 10, "WaterRippleSim steps actively in ocean")
	await _save_shot("preview_ocean_float.png")

	Input.action_press("move_forward")
	await _step_frames(85)
	var ocean_metrics := await _measure_ripple_activity(sim)
	await _save_shot("preview_ocean_swim.png")
	if save_previews and ocean_metrics.has("image"):
		var dir_path := "C:/Users/Utilisateur/.gemini/antigravity/brain/f749f620-d629-43dd-a2fb-c99867798bd2/scratch/"
		ocean_metrics.image.save_png(dir_path + "preview_ripple_normal_map.png")
	Input.action_release("move_forward")
	if DisplayServer.get_name() != "headless":
		print("OCEAN_METRICS: slope=%.3f foam=%.3f nonzero=%d" % [ocean_metrics.max_slope, ocean_metrics.max_foam, ocean_metrics.nonzero])
		check(ocean_metrics.max_slope > 0.12 and ocean_metrics.nonzero > 60, "Ocean swimming generates strong wake & normal ripples")

	# 2. LAKE SWIMMING TEST
	var lake_pt := Vector3(14.0, 0.0, -220.0)
	var lake_h: float = p.water_surface.height_at(lake_pt)
	if not is_finite(lake_h):
		lake_pt = Vector3(7.0, 0.0, -213.0)
		lake_h = p.water_surface.height_at(lake_pt)
	check(is_finite(lake_h), "Lake surface detected")
	p.global_position = Vector3(lake_pt.x, lake_h - p.float_depth, lake_pt.z)
	p.velocity = Vector3.ZERO
	pivot.rotation = Vector3(-0.52, -1.6, 0.0)
	spring.spring_length = 4.8
	var prev_mask := spring.collision_mask
	spring.collision_mask = 0
	await _step_frames(30)
	Input.action_press("move_forward")
	await _step_frames(80)
	var lake_metrics := await _measure_ripple_activity(sim)
	await _save_shot("preview_lake_swim.png")
	Input.action_release("move_forward")
	spring.collision_mask = prev_mask
	if DisplayServer.get_name() != "headless":
		print("LAKE_METRICS: slope=%.3f foam=%.3f nonzero=%d" % [lake_metrics.max_slope, lake_metrics.max_foam, lake_metrics.nonzero])
		check(lake_metrics.max_slope > 0.10 and lake_metrics.nonzero > 60, "Lake swimming generates strong wake & normal ripples")

	# 3. STREAM WADING / SWIMMING TEST
	var stream_pt := _find_stream_point(p)
	check(is_finite(stream_pt.x), "Stream surface detected")
	if is_finite(stream_pt.x):
		p.global_position = Vector3(stream_pt.x, stream_pt.y - 0.15, stream_pt.z)
		p.velocity = Vector3.ZERO
		pivot.rotation = Vector3(-0.48, 0.35, 0.0)
		spring.spring_length = 4.2
		await _step_frames(20)
		Input.action_press("move_forward")
		await _step_frames(55)
		var stream_metrics := await _measure_ripple_activity(sim)
		await _save_shot("preview_stream_wade.png")
		Input.action_release("move_forward")
		if DisplayServer.get_name() != "headless":
			print("STREAM_METRICS: slope=%.3f foam=%.3f nonzero=%d" % [stream_metrics.max_slope, stream_metrics.max_foam, stream_metrics.nonzero])
			check(stream_metrics.max_slope > 0.06 and stream_metrics.nonzero > 20, "Stream wading generates visible ripples")

	# 4. DRY LAND RESET & SLEEP CHECK
	sim.reset()
	check(sim.active_weight == 0.0, "Reset zeroes ripple active weight")

	print("WATER_RIPPLES_TEST_RESULT: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)
