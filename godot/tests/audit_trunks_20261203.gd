extends SceneTree
func _initialize() -> void:
	call_deferred("audit")

func audit() -> void:
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	for i in 12: await process_frame
	var bark_mats := {}
	var missed_trunks := {}
	for m: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null: continue
		var n := str(m.name).to_lower()
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat == null: continue
			var rname := mat.resource_name
			var rl := rname.to_lower()
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and (mat as ShaderMaterial).shader.resource_path == "res://shaders/natural_surface_detail.gdshader":
				var kind = (mat as ShaderMaterial).get_shader_parameter("detail_kind")
				if kind == 0:
					bark_mats[rname] = bark_mats.get(rname, 0) + 1
			elif "tronc" in rl or "bark" in rl or "ecorce" in rl or "écorce" in rl or "sapin" in n or "palm" in n or "arbre" in n or "tree" in n:
				var has_tex := false
				if mat is StandardMaterial3D:
					has_tex = (mat as StandardMaterial3D).albedo_texture != null
				var k := "%s | mat=%s (%s tex=%s)" % [m.name, rname, mat.get_class(), str(has_tex)]
				missed_trunks[k] = missed_trunks.get(k, 0) + 1
	print("=== NATURAL_SURFACE BARK (kind=0) ===")
	for k in bark_mats: print("  ", k, " x", bark_mats[k])
	print("=== OTHER TREE/TRUNK SURFACES ===")
	var shown := 0
	for k in missed_trunks:
		if shown < 35:
			print("  ", k, " x", missed_trunks[k])
		shown += 1
	world.queue_free()
	for i in 3: await process_frame
	quit(0)
