extends SceneTree
## Isolated APPDATA, --fixed-fps 60 --disable-vsync --audio-driver Dummy.
## Pass -- --baseline to measure the same world without the thicket.
var space
var world


func _initialize():
	run.call_deferred()


func floor_at(p):
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 28, p.y), Vector3(p.x, 0, p.y), 1))


func run():
	Engine.max_fps = 0
	seed(473)
	set_meta("encounter_seed", 147)
	world = load("res://scenes/world/open_world.tscn").instantiate()
	if "--baseline" in OS.get_cmdline_user_args():
		world.set_meta("baking_thicket", true)
	root.add_child(world)
	current_scene = world
	for i in 18:
		await process_frame
	space = world.get_world_3d().direct_space_state

	var hero = world.get_node("Original/Player")
	hero.damage_invulnerability = 999
	hero.set_physics_process(false)
	var cycle = world.get_node("Original/DayNightCycle")
	cycle.is_paused = true
	cycle.time_of_day = 12
	for n in world.find_children("*", "CharacterBody3D", true, false):
		if n.name.begins_with("Couvee_") or n.name.begins_with("Araignee_"):
			n.set_physics_process(false)
	print("BENCH ", root.size, " ", RenderingServer.get_video_adapter_name())
	memory("start")
	var views = [
		[-188, -96, 0.55],
		[-198, -112, 0.52],
		[-221, -173, 0.24],
		[-216, -204, -0.42],
		[-180, -146, 0.13],
		[-176, -146, 0.4],
		[-244, -182, 0.5],
		[-7, 12, 0.0]
	]
	for j in views.size():
		var v = views[j]
		var hit = floor_at(Vector2(v[0], v[1]))
		hero.global_position = hit.position + Vector3.UP * 0.04
		hero.pivot.rotation.y = v[2]
		hero.get_node("Nael").rotation.y = v[2] + PI
		for i in 45:
			await process_frame
		var times = []
		for i in 100:
			var start = Time.get_ticks_usec()
			await process_frame
			times.append((Time.get_ticks_usec() - start) / 1000.0)
		times.sort()
		print(
			(
				"RESULT %s avg=%.2f p95=%.2f max=%.2f draws=%d tri=%d ram=%.1f vram=%.1f"
				% [
					j,
					times.reduce(func(x, y): return x + y) / times.size(),
					times[94],
					times.back(),
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
					Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
					Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
				]
			)
		)
		memory(str(j))
		await RenderingServer.frame_post_draw
		var img = root.get_texture().get_image()
		img.save_jpg("user://shot%d.jpg" % j, 0.94)
		img.resize(800, 450, Image.INTERPOLATE_LANCZOS)
		img.save_jpg("user://small%d.jpg" % j, 0.9)
	# No waiting during the approach. Cross cell and root activation distances twice.
	for rep in 2:
		var frames = []
		var worst = 0
		for i in 540:
			var t = float(i) / 539
			var p = Vector3(-132, 11, -44).lerp(Vector3(-200, 10.9, -115), t)
			hero.global_position = p
			hero.pivot.rotation.y = 0.55
			var start = Time.get_ticks_usec()
			await process_frame
			frames.append((Time.get_ticks_usec() - start) / 1000.0)
			if frames[i] > frames[worst]:
				worst = i
		frames.sort()
		print(
			"APPROACH ",
			rep,
			(
				" avg=%.2f p95=%.2f max=%.2f worst=%d >16=%d"
				% [
					frames.reduce(func(x, y): return x + y) / 540,
					frames[512],
					frames.back(),
					worst,
					frames.filter(func(v): return v > 16.67).size()
				]
			)
		)
		hero.global_position = Vector3(-7, 1.7, 12)
		for i in 40:
			await process_frame
		memory("return")
	world.queue_free()
	await preload("res://tests/finish_audio.gd").drain(self)
	quit()


func memory(label):
	print(
		(
			"MEM %s texture=%.2f buffer=%.2f vram=%.2f"
			% [
				label,
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
			]
		)
	)
