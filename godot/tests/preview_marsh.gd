extends SceneTree


func _initialize():
	run.call_deferred()


func run():
	seed(473)
	set_meta("encounter_seed", 147)
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for i in 18:
		await process_frame
	var actor = world.get_node("Original/Player")
	var marsh = world.get_node("Marsh")
	actor.damage_invulnerability = 999
	for n in world.find_children("*", "CharacterBody3D", true, false):
		if n != actor:
			n.set_physics_process(false)
	var cycle = world.get_node("Original/DayNightCycle")
	cycle.is_paused = true
	cycle.time_of_day = 15.3
	var start = actor.global_position
	var views = [
		[-240, -149, 1.44],
		[-242, -149, 1.43],
		[-249, -149, 0.0],
		[-250, -139, 0.08],
		[-258, -153, -2.1],
		[-192, -112, 0.78],
		[-247, -146, 0.35],
		[-247.35, -151.7, 1.90],
		[-240, -149, 1.44]
	]
	for j in views.size():
		var v = views[j]
		actor.global_position = Vector3(v[0], 10.89, v[1])
		actor.velocity = Vector3.ZERO
		actor.pivot.rotation.y = v[2]
		actor.get_node("Nael").rotation.y = v[2] + PI
		marsh.rest = 2.0
		for i in 48:
			await process_frame
		if j == 5:
			actor.arm.rotation.x = -0.62
		if j >= 6:
			actor.arm.rotation.x = -0.37
		if j == 8:
			marsh.rest = 10.0
			cycle.time_of_day = 18.3
			var crossing = marsh.get_node("Crossing")
			for key in ["west", "north", "south", "west"]:
				crossing.use(key)
			for i in 180:
				await process_frame
		if j == 1 or j == 3:
			Input.action_press("move_forward")
			Input.action_press("sprint")
			for i in 47:
				await process_frame
		print(
			"VIEW ",
			j,
			" ",
			actor.global_position,
			" swim=",
			actor.swimming,
			" marsh=",
			actor.wading_marsh,
			" speed=",
			actor.velocity,
			" water=",
			actor.water_height
		)
		await snap(str(j))
		Input.action_release("move_forward")
		Input.action_release("sprint")
		if j == 1:
			marsh.rest = 0.0
			for i in 38:
				await process_frame
			await snap("warning")
			for i in 37:
				await process_frame
			await snap("attack")
	if "--profile" in OS.get_cmdline_user_args():
		await profile(marsh, actor, start)
	world.queue_free()
	await preload("res://tests/finish_audio.gd").drain(self)
	quit()


func snap(key):
	await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	img.save_jpg("user://shot" + key + ".jpg", 0.95)
	img.resize(800, 450, Image.INTERPOLATE_LANCZOS)
	img.save_jpg("user://small" + key + ".jpg", 0.92)


# Keep water contacts and simulation running. Only compare the cost of rendering the marsh.
func profile(marsh, actor, start):
	print("PROFILE ", root.size, " ", RenderingServer.get_video_adapter_name())
	marsh.rest = 120
	for rep in 2:
		actor.global_position = start
		actor.velocity = Vector3.ZERO
		for i in 55:
			await process_frame
		print("RETURN MiB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
		actor.global_position = Vector3(-240, 9.69, -149)
		actor.velocity = Vector3.ZERO
		for i in 55:
			await process_frame
		print("NEAR MiB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
		for shown in [rep == 0, rep != 0]:
			marsh.visible = shown
			for i in 20:
				await process_frame
			var times = []
			for i in 100:
				var begin = Time.get_ticks_usec()
				await process_frame
				times.append((Time.get_ticks_usec() - begin) / 1000.0)
			times.sort()
			print(
				(
					"MARSH visible=%s avg=%.2f p95=%.2f draws=%d"
					% [
						shown,
						times.reduce(func(x, y): return x + y) / 100.0,
						times[94],
						Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
					]
				)
			)
		marsh.show()
