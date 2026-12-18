extends SceneTree
## Verify the grain follows the door and both slopes of the roof, even after batching.
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, subject: String) -> void:
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", subject)

func _run() -> void:
	root.get_node("MusicManager").stop_music()
	var cabin := load("res://scenes/world/ogre_refuge.tscn").instantiate() as Node3D
	root.add_child(cabin)
	var mesh := cabin.get_node("Cabin/LogCabin").mesh as ArrayMesh
	for id in ["log", "end", "burnt", "beam", "cut", "timber", "shake", "stone"]:
		var index := mesh.surface_find_by_name(id)
		if index < 0:
			check(false, "Missing material " + id)
			continue
		var mat := mesh.surface_get_material(index) as StandardMaterial3D
		check(mat.albedo_texture != null and mat.normal_enabled and mat.normal_texture != null
			and mat.roughness_texture != null and mat.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED,
			id + " has albedo, normal and roughness")
		if id == "burnt":
			check(mat.emission_enabled and mat.emission_texture != null
				and mat.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY, "Glow confined to cracks")
		if id == "stone": check(mat.uv1_triplanar, "Continuous stone projection")
		if id not in ["log", "timber", "cut"]: continue
		var a := mesh.surface_get_arrays(index)
		var tested := 0
		var aligned := true
		for i in a[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			var n: Vector3 = a[Mesh.ARRAY_NORMAL][i]
			if n.z < .98: continue
			var axis := Vector3.UP
			if id == "log":
				if p.y > 4.5 or p.z < 2.7 or p.z > 2.95: continue
				axis = Vector3.RIGHT
			if id == "cut":
				# Only the lower ends, since the boards cross at the ridge.
				if p.z < 3.85 or absf(p.x) < 1.0: continue
				axis = Vector3(cos(.59), -signf(p.x)*sin(.59), 0)
			var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
			var grain := Vector3(t[i*4], t[i*4+1], t[i*4+2])
			aligned = aligned and absf(grain.dot(axis)) > .99
			tested += 1
		check(tested > 0 and aligned, "%s grain (%s vertices)" % [id, tested])
	cabin.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
