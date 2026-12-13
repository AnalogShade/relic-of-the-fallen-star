extends SceneTree
## Check every gameplay clip against the equipped player. Optionally pass a
## JSON destination after -- to create editable 30 fps reference actions.
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var player: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var model := player.get_node("Nael")
	model.set_process(false)
	var rig: Skeleton3D = model.get_node("Armature/Skeleton3D")
	var animator: AnimationPlayer = model.get_node("AnimationPlayer")
	var args := OS.get_cmdline_user_args()
	var clips := {}
	var motion := rig.get_node("CapeMotion")
	for part in ["char1", "Cape"]:
		var mesh: MeshInstance3D = rig.get_node(part)
		check(mesh.skin != null and mesh.get_node(mesh.skeleton) == rig, "Unbound " + part)
	var names := animator.get_animation_list()
	check(names.size() >= 27, "Missing gameplay clips")
	for clip in names:
		var animation := animator.get_animation(clip)
		for i in animation.get_track_count():
			var path := animation.track_get_path(i)
			check(path.get_concatenated_names() == "Armature/Skeleton3D" and rig.find_bone(path.get_subname(0)) >= 0, "Unbound %s %s" % [clip, path])
		rig.reset_bone_poses()
		animator.play(clip, 0.0)
		# Sample the same modifier for Blender previews. The deployed GLB keeps
		# the original tracks, so live motion is never applied twice.
		if not args.is_empty():
			var speed: float = {"Nael_Walk":2.16, "Nael_Run":5.0, "Nael_Glide":8.4, "Nael_Swim":3.0}.get(clip, 0.0)
			player.velocity = Vector3(0, -6 if clip == "Nael_Fall" else 0, speed)
			player.gliding = clip == "Nael_Glide"
			player.swimming = clip in ["Nael_Swim", "Nael_Float"]
			player.rest_state = "seated" if "Seated" in clip else ""
			motion.phase = 0.0
			for step in 45:
				motion._process(1.0/60.0)
		var frames := []
		for frame in range(roundi(animation.length * 30.0) + 1):
			animator.seek(minf(animation.length, frame / 30.0), true)
			if not args.is_empty():
				motion._process(1.0/60.0)
				motion._process(1.0/60.0)
				motion._process_modification()
			var pose := {}
			for i in rig.get_bone_count():
				var bone := rig.get_bone_name(i)
				var local := rig.get_bone_rest(i).affine_inverse() * rig.get_bone_pose(i)
				check(local.is_finite(), "Invalid pose in %s on %s" % [clip, bone])
				if not args.is_empty():
					var q := local.basis.get_rotation_quaternion()
					pose[bone] = [local.origin.x, local.origin.y, local.origin.z, q.w, q.x, q.y, q.z]
			frames.append(pose)
		clips[clip] = frames
		print(clip, " ", frames.size(), " frames")
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(clips))
		file.close()
	animator.play("Nael_Glide", 0.0)
	player.rest_state = ""
	player.swimming = false
	player.gliding = true
	player.velocity = Vector3(0, -1.3, 8.4)
	var start: float = motion.pitch[4]
	var variation := 0.0
	var asymmetry := 0.0
	for frame in 90:
		await process_frame
		variation = maxf(variation, absf(motion.pitch[4] - start))
		asymmetry = maxf(asymmetry, absf(motion.pitch[4] - motion.pitch[14]))
	check(variation > 0.1 and asymmetry > 0.1, "Glide should ripple across the hem")
	print("NAEL_RIG_RESULT ", names.size(), " clips, ", failures, " failures")
	player.queue_free()
	await process_frame
	quit(1 if failures else 0)
