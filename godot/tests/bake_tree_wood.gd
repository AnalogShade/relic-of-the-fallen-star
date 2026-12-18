extends SceneTree
## Offline. See tools/bake_tree_wood.py. Read the live cuts and collision terrain,
## never the untrimmed GLBs. Only --pack writes to the game.
const OUT := "res://assets/environment/bark/wood/"
var work: String

func _initialize() -> void:
	work = OS.get_environment("RELIC_WOOD_WORK").replace("\\", "/") + "/"
	assert(work.is_absolute_path() and work.length() > 4)
	DirAccess.make_dir_recursive_absolute(work)
	call_deferred("run")

func run() -> void:
	if "--pack" in OS.get_cmdline_user_args():
		pack()
		quit()
		return
	var world: Node = load("res://scenes/world/open_world.tscn").instantiate()
	world.set_meta("baking_wood", true)
	root.add_child(world)
	current_scene = world
	for i in 18: await process_frame
	if "--terrain" in OS.get_cmdline_user_args():
		for body in world.find_children("*", "StaticBody3D", true, false):
			var path := str(body.get_path())
			# Inside the castle the raised turf covers the underlying tile.
			if ("Terrain" in path or "CastleGround" in path) and body.collision_layer & 1:
				body.collision_layer |= 1 << 30
		await physics_frame
		ground()
	else:
		extract(world)
	world.free()
	quit()

func extract(world: Node) -> void:
	var rows := []
	for node: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		if not node.mesh or not node.is_visible_in_tree(): continue
		var path := str(world.get_path_to(node))
		var fir := path.ends_with("Sapin alpha • Tronc")
		var palm := path.ends_with("/OasisPalmWood") or path.ends_with("/OasisFoliage")
		if not (fir or palm or path.ends_with("/Wood") or "/TreeVariants/TEST_Wood_" in path):
			continue
		var t := node.global_transform
		for s in node.mesh.get_surface_count():
			var m := node.get_active_material(s)
			if not m: continue
			var name := m.resource_name.to_lower()
			print(path," ",s," ",name)
			if palm and s != 0: continue # only old collars in the mixed mesh
			if not (fir or palm or name.begins_with("écorce")): continue
			var a := node.mesh.surface_get_arrays(s)
			var col: Color = m.albedo_color if m is StandardMaterial3D else m.get_shader_parameter("base_color")
			var id := str(rows.size())
			rows.append({"path":path, "s":s, "count":node.mesh.get_surface_count(), "id":id,
				"t":[t.origin.x,t.origin.y,t.origin.z,t.basis.x.x,t.basis.x.y,t.basis.x.z,
					t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z],
				"col":[col.r,col.g,col.b], "mat":name, "indices":node.mesh.surface_get_array_index_len(s)})
			var f := FileAccess.open(work+"raw"+id,FileAccess.WRITE)
			f.store_32(a[0].size())
			f.store_buffer(a[0].to_byte_array())
			if a[Mesh.ARRAY_INDEX]: f.store_buffer(a[Mesh.ARRAY_INDEX].to_byte_array())
			f.close()
	var out := FileAccess.open(work+"raw.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(rows,"  "))

func ground() -> void:
	var grids: Array = JSON.parse_string(FileAccess.get_file_as_string(work+"grids.json"))
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1 << 30
	var space := root.get_world_3d().direct_space_state
	var file := FileAccess.open(work+"terrain.bin",FileAccess.WRITE)
	var missing := 0
	for grid in grids:
		var y := PackedFloat32Array()
		var steps := int(grid[4])
		for j in range(-steps,steps+1):
			for i in range(-steps,steps+1):
				var p := Vector3(grid[0]+i*grid[3],grid[1],grid[2]+j*grid[3])
				q.from = p + Vector3.UP * 6
				q.to = p - Vector3.UP * 8
				var hit := space.intersect_ray(q)
				if hit.is_empty(): missing += 1
				y.append(hit.position.y if hit else INF)
		file.store_buffer(y.to_byte_array())
	print("Ground sampled ",grids.size()," trees. Off terrain samples ",missing)

func pack() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(work+"wood.json"))
	for entry in entries:
		var mesh := ArrayMesh.new()
		var f := FileAccess.open(work + entry.file + ".bin",FileAccess.READ)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var n := f.get_32()
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n*12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n*12).to_vector3_array()
		a[Mesh.ARRAY_TANGENT] = f.get_buffer(n*16).to_float32_array()
		a[Mesh.ARRAY_COLOR] = f.get_buffer(n*16).to_color_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n*8).to_vector2_array()
		a[Mesh.ARRAY_TEX_UV2] = f.get_buffer(n*8).to_vector2_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(f.get_32()*4).to_int32_array()
		var lods := {}
		for d in [0.045,0.14]:
			var indices := f.get_buffer(f.get_32()*4).to_int32_array()
			if not indices.is_empty(): lods[d]=indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],lods)
		mesh.surface_set_name(0,entry.kind)
		if ResourceSaver.save(mesh,OUT+entry.file+".res",ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("Could not save " + entry.file)
			quit(1)
			return
	var manifest := FileAccess.open(OUT+"wood.json",FileAccess.WRITE)
	manifest.store_string(JSON.stringify(entries,"\t")+"\n")
	print("Packed ",entries.size()," wood meshes")

