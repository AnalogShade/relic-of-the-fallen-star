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
	print("--- FLIGHT WIND AUDIO & VFX TESTS ---")

	var level := Node3D.new()
	root.add_child(level)
	current_scene = level

	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(100, 1, 100)
	collider.shape = shape
	floor_body.add_child(collider)
	level.add_child(floor_body)

	var actor = load("res://scenes/player.tscn").instantiate()
	actor.position = Vector3(0, 1.0, 0)
	level.add_child(actor)

	await frames(12)

	# 1. Initial grounded checks
	check(actor.flight_wind_player != null, "flight_wind_player initialized")
	check(actor.flight_wind_sound != null, "flight_wind_sound loaded")
	if actor.flight_wind_sound is AudioStreamWAV:
		var wav := actor.flight_wind_sound as AudioStreamWAV
		check(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, "flight_wind_sound uses LOOP_FORWARD")
		check(wav.loop_end > 10000, "flight_wind_sound loop_end configured (%d samples)" % wav.loop_end)
	check(actor.flight_wind_vfx != null, "flight_wind_vfx initialized")
	check(actor.flight_wind_vfx.shader_material != null and actor.flight_wind_vfx.shader_material.shader != null, "flight_wind_ribbon.gdshader loaded")

	var cam := actor.arm.get_node("Camera3D") as Camera3D
	check(not actor.flight_wind_vfx.multimesh_instance.visible, "wind ribbons hidden while grounded")
	check(not actor.flight_wind_player.playing, "flight wind audio silent while grounded")

	# 2. Simulate gliding high in the air
	actor.global_position = Vector3(0.0, 35.0, 0.0)
	actor.velocity = Vector3(0.0, -1.3, -8.4)
	actor.move_and_slide() # Update CharacterBody3D floor contact state
	actor.gliding = true
	for i in range(30):
		actor.gliding = true
		actor.velocity = Vector3(0.0, -1.3, -8.4)
		actor._process_flight_wind(0.03)

	var glide_state: Dictionary = actor.flight_wind_vfx.get_debug_state()
	check(glide_state["visible"], "wind ribbons visible during glide")
	check(float(glide_state["glide_weight"]) > 0.7, "glide_weight ramps up (%.2f)" % float(glide_state["glide_weight"]))
	check(float(glide_state["fall_weight"]) < 0.05, "fall_weight stays 0 during glide")
	check(actor.flight_wind_player.playing, "flight wind audio plays during glide")
	check(actor.flight_wind_player.volume_db > -20.0, "flight wind audio audible (%.1f dB)" % actor.flight_wind_player.volume_db)
	check(cam.fov > actor.base_camera_fov + 1.5, "camera FOV boosts during glide (%.2f vs %.2f)" % [cam.fov, actor.base_camera_fov])

	# Verify glide ribbon axis faces forward along camera (so leading tip travels toward camera)
	var rib_z: Vector3 = glide_state["flow_axis"]
	var cam_fwd := (-cam.global_basis.z).normalized()
	check(rib_z.dot(cam_fwd) > 0.85, "glide ribbons aligned toward camera (dot=%.2f)" % rib_z.dot(cam_fwd))
	if DisplayServer.get_name() != "headless":
		var sample_xform: Transform3D = actor.flight_wind_vfx.multimesh.get_instance_transform(0)
		check(sample_xform.basis.z.normalized().dot(cam_fwd) > 0.85, "GPU MultiMesh glide transform aligned toward camera")

	# 3. Simulate fast vertical fall
	actor.gliding = false
	for i in range(45):
		actor.gliding = false
		actor.velocity = Vector3(0.0, -18.5, 0.0)
		actor._process_flight_wind(0.03)

	var fall_state: Dictionary = actor.flight_wind_vfx.get_debug_state()
	check(fall_state["visible"], "wind ribbons visible during fast fall")
	check(float(fall_state["fall_weight"]) > 0.7, "fall_weight ramps up during fast fall (%.2f)" % float(fall_state["fall_weight"]))
	check(float(fall_state["glide_weight"]) < 0.05, "glide_weight fades out during fast fall")

	var fall_rib_z: Vector3 = fall_state["flow_axis"]
	check(fall_rib_z.dot(Vector3.DOWN) > 0.9, "fast fall ribbons oriented vertically upward (dot=%.2f)" % fall_rib_z.dot(Vector3.DOWN))
	if DisplayServer.get_name() != "headless":
		var fall_xform: Transform3D = actor.flight_wind_vfx.multimesh.get_instance_transform(0)
		check(fall_xform.basis.z.normalized().dot(Vector3.DOWN) > 0.9, "GPU MultiMesh fall transform oriented vertically upward")
	check(actor.flight_wind_player.playing, "flight wind audio plays during fast fall")

	# 4. Return to calm air / fade out completely
	for i in range(50):
		actor.gliding = false
		actor.velocity = Vector3.ZERO
		actor._process_flight_wind(0.03)

	var off_state: Dictionary = actor.flight_wind_vfx.get_debug_state()
	check(not off_state["visible"], "wind ribbons hide smoothly after flight ends")
	check(not actor.flight_wind_player.playing, "flight wind audio stops cleanly after fade-out")
	check(absf(cam.fov - actor.base_camera_fov) < 0.5, "camera FOV returns to base (%.2f)" % cam.fov)

	if failures.is_empty():
		print("ALL FLIGHT WIND TESTS PASSED")
		quit(0)
	else:
		print("FAILURES: ", failures)
		quit(1)
