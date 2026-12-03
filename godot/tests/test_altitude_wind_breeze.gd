extends SceneTree

var failures: Array[String] = []

func check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS: ", msg)
	else:
		print("FAIL: ", msg)
		failures.append(msg)

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame

func run() -> void:
	print("--- ALTITUDE WIND BREEZE TESTS ---")

	var level := Node3D.new()
	root.add_child(level)
	current_scene = level

	var actor = load("res://scenes/player.tscn").instantiate()
	actor.position = Vector3(0.0, 2.0, 0.0)
	level.add_child(actor)

	var breeze = preload("res://scripts/altitude_wind_breeze.gd").new()
	breeze.name = "AltitudeWindBreeze"
	level.add_child(breeze)

	await frames(8)
	actor.set_physics_process(false)
	actor.set_process(false)
	breeze.set_process(false)

	check(breeze.breeze_sound != null, "breeze_sound loaded")
	check(breeze.shader_material != null and breeze.shader_material.shader != null, "breeze ribbon shader loaded")

	# 1. Lowland forest floor: always calm
	actor.global_position = Vector3(0.0, 2.0, 0.0)
	for i in range(80):
		breeze.step(0.1)
	var low_state: Dictionary = breeze.get_debug_state()
	check(float(low_state["zone_factor"]) == 0.0, "valley floor has zero altitude wind zone_factor")
	check(not low_state["visible"], "breeze ribbons hidden in valley floor")
	check(not low_state["audio_playing"], "breeze audio silent in valley floor")

	# 2. Mountain pass between the two flanks toward the oasis (X=20, Y=11.2, Z=-130)
	var pass_pos := Vector3(20.0, 11.2, -130.0)
	actor.global_position = pass_pos
	var pass_factor: float = breeze.compute_zone_factor(pass_pos)
	check(pass_factor >= 0.65, "oasis mountain pass has strong breeze factor (%.2f)" % pass_factor)

	# Advance until first intermittent gust peaks
	var saw_gust := false
	var peak_intensity := 0.0
	var peak_db := -80.0
	for i in range(90):
		breeze.step(0.1)
		var st: Dictionary = breeze.get_debug_state()
		if st["gust_active"] and st["visible"] and float(st["intensity"]) > 0.2:
			saw_gust = true
			peak_intensity = maxf(peak_intensity, float(st["intensity"]))
			if st["audio_playing"]:
				peak_db = maxf(peak_db, float(st["audio_db"]))
	check(saw_gust, "intermittent gust triggers in oasis mountain pass (peak=%.2f)" % peak_intensity)
	check(peak_db > -35.0 and peak_db <= -12.0, "breeze audio stays soft and airy (peak=%.1f dB)" % peak_db)

	# Verify gust naturally ends and enters a calm pause (intermittent behavior)
	var returned_to_calm := false
	for i in range(80):
		breeze.step(0.1)
		var st: Dictionary = breeze.get_debug_state()
		if not st["gust_active"] and not st["visible"]:
			returned_to_calm = true
			break
	check(returned_to_calm, "gust fades cleanly back to calm pause")

	# 3. Vigie mountain stairs at high altitude (X=62.1, Y=27.0, Z=-97.5)
	var vigie_pos := Vector3(62.1, 27.0, -97.5)
	actor.global_position = vigie_pos
	var vigie_factor: float = breeze.compute_zone_factor(vigie_pos)
	check(vigie_factor >= 0.95, "high Vigie mountain stairs reach full altitude factor (%.2f)" % vigie_factor)

	# 4. Suppresses smoothly when player is actively gliding (no clash with FlightWindVFX)
	breeze.trigger_gust_now(vigie_pos, 0.9)
	for i in range(15):
		breeze.step(0.1)
	check(breeze.get_debug_state()["visible"], "gust visible on mountain stairs before gliding")
	actor.flight_wind_intensity = 1.0
	for i in range(30):
		breeze.step(0.1)
	var suppressed_state: Dictionary = breeze.get_debug_state()
	check(not suppressed_state["visible"], "altitude breeze hides smoothly while player glides")
	check(not suppressed_state["audio_playing"], "altitude breeze audio yields while player glides")

	if failures.is_empty():
		print("ALL ALTITUDE BREEZE TESTS PASSED")
		quit(0)
	else:
		print("FAILURES: ", failures)
		quit(1)
