extends SceneTree
## godot --fixed-fps 60 --disable-vsync --audio-driver Dummy --script res://tests/benchmark_world_routes.gd
## Use a temporary APPDATA on Windows to isolate saves and logs. Compare the
## same viewport size and renderer. Allow 25 frames after each teleport.
## Wall times include rendering. Physics is timed separately, once per tick.
## Append -- --approaches for continuous movement across model loading ranges.
class TickTimer extends Node:
	var start := 0
	var elapsed := 0
	func begin() -> void:
		start = Time.get_ticks_usec()
	func _physics_process(_delta: float) -> void:
		elapsed = Time.get_ticks_usec() - start

var timer := TickTimer.new()
var world: Node3D
var player: CharacterBody3D
var camera: Camera3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	seed(9821)
	Engine.max_fps = 0
	timer.process_physics_priority = 10000
	root.add_child(timer)
	physics_frame.connect(timer.begin)
	world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player = world.get_node("Original/Player")
	camera = Camera3D.new()
	world.add_child(camera)
	camera.far = 4000
	camera.current = true
	var cycle = world.get_node("Original/DayNightCycle")
	cycle.time_of_day = 12.0
	await process_frame
	cycle.set_process(false)
	for i in 45:
		await process_frame
	print("READY ", DisplayServer.get_name(), " ", root.size, " nodes=", get_node_count(), " enemies=",get_nodes_in_group("enemies").size())
	await route("pont", Vector3(-7,1.7,12), Vector3(-3,1.4,3))
	await route("berge", Vector3(2,3.9,-26),Vector3(10,1.5,-41))
	await route("camp", Vector3(12,1.8,-44),Vector3(17,2.5,-58))
	await route("col", Vector3(33,13,-151),Vector3(29,8,-179))
	await route("scorpions", Vector3(31,8,-177),Vector3(40,8,-182))
	await route("oasis", Vector3(22,7.5,-188), Vector3(0,7.5,-184))
	await route("desert", Vector3(184,9,12),Vector3(198,11,7))
	await route("fermette", Vector3(-132,11.4,19),Vector3(-148,11.3,18),Vector3(5,2.4,2))
	await route("plage", Vector3(0,2,126),Vector3(0,2,142),Vector3(0,2.4,-5))
	await route("retour", Vector3(12,1.8,-44),Vector3(17,2.5,-58))
	await route("retour_pont", Vector3(-7,1.7,12), Vector3(-3,1.4,3))
	await route("retour_berge", Vector3(2,3.9,-26),Vector3(10,1.5,-41))
	if "--approaches" in OS.get_cmdline_user_args():
		await route("approche_oasis", Vector3(17,2.5,-58), Vector3(32,9,-169), Vector3(0,2.4,5), 720)
		await route("approche_ferme", Vector3(-31,5,18), Vector3(-149,11,18), Vector3(5,2.4,2), 720)
	world.queue_free()
	await preload("res://tests/finish_audio.gd").drain(self)
	quit()

func route(label: String, a: Vector3, b: Vector3, offset := Vector3(0,2.4,5), count := 120) -> void:
	var times: Array[float] = []
	var ticks: Array[float] = []
	var triangles := 0.0
	var calls := 0.0
	var p95 := ceili(count * 0.95) - 1
	var worst := 0.0
	var slowest_point := a
	var over_budget := 0
	for i in range(-25, count):
		var pos := a.lerp(b, maxf(i,0.0)/(count-1.0))
		player.global_position = pos
		player.velocity = Vector3.ZERO
		player.damage_invulnerability = 1.0
		camera.global_position = pos + offset
		camera.look_at(pos + Vector3.UP)
		var start := Time.get_ticks_usec()
		await process_frame
		if i < 0: continue
		var ms := (Time.get_ticks_usec() - start) / 1000.0
		times.append(ms)
		if ms > 1000.0 / 60.0: over_budget += 1
		if ms > worst:
			worst = ms
			slowest_point = pos
		ticks.append(timer.elapsed/1000.0)
		triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	times.sort()
	ticks.sort()
	print("ROUTE %s mean=%.2f p95=%.2f max=%.2f over16=%d/%d tick=%.2f tick95=%.2f draws=%d tri=%d ram=%.1f vram=%.1f slowest=%s" % [
		label, times.reduce(func(x, y): return x + y)/count, times[p95], times[-1], over_budget, count, ticks.reduce(func(x, y): return x + y)/count, ticks[p95],
		calls/count,triangles/count, Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0, slowest_point])
