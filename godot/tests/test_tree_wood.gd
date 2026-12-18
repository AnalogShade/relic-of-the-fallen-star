extends SceneTree
## Godot 4.6, headless. Compare both states of the SAME assembled world so
## placement randomness, trail cuts and editor imports cannot mask changes.
const WOOD := preload("res://scripts/tree_wood.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func check_painting(material: ShaderMaterial, prefix: String, painting: String) -> void:
	var size := Vector2.ZERO
	var channels := {"pigment":"albedo", "ridges":"normal", "wear":"roughness"}
	for channel: String in channels:
		var expected := WOOD.PAINT + painting + "_" + str(channels[channel]) + ".png"
		var tex := material.get_shader_parameter(prefix + channel) as Texture2D
		check(tex != null and tex.resource_path == expected, "Expected %s on %s" % [expected, prefix + channel])
		if not tex: continue
		if channel == "pigment": size = tex.get_size()
		check(tex.get_size() == size and size.x > 0 and size.y > 0, "Invalid texture size " + expected)

func highest(mesh: Mesh, surfaces: int) -> float:
	var y := -INF
	for s in surfaces:
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_INDEX] == null:
			for point in v: y = maxf(y, point.y)
		else:
			for i in a[Mesh.ARRAY_INDEX]: y = maxf(y, v[i].y)
	return y

func run() -> void:
	var world: Node = load("res://scenes/world/open_world.tscn").instantiate()
	world.set_meta("baking_wood", true)
	root.add_child(world)
	current_scene = world
	for i in 18: await process_frame
	var edits := {}
	for entry in JSON.parse_string(FileAccess.get_file_as_string(WOOD.DIRECTORY+"wood.json")):
		var node := world.get_node_or_null(NodePath(entry.path)) as MeshInstance3D
		check(node != null and node.is_visible_in_tree(), "Missing source " + entry.path)
		edits[node] = entry
	var palms := world.get_node("Sectors/OasisDuNord/OasisFoliage") as MeshInstance3D
	var leaves := []
	for i in range(1, 4):
		leaves.append([hash(palms.mesh.surface_get_arrays(i)), palms.get_active_material(i)])
	var shapes := {}
	for shape: CollisionShape3D in world.find_children("*","CollisionShape3D",true,false):
		shapes[shape] = [shape.shape, shape.global_transform, shape.disabled]
	var nodes := {}
	for node: MeshInstance3D in world.find_children("*","MeshInstance3D",true,false):
		nodes[node] = [node.mesh, node.global_transform, node.visible, node.material_override]
	var start := Time.get_ticks_msec()
	WOOD.apply(world)
	print("Wood load (ms) ",Time.get_ticks_msec()-start)
	var counts := {}
	var triangles := 0
	for node: MeshInstance3D in nodes:
		var old: Array = nodes[node]
		check(node.global_transform == old[1] and node.visible == old[2] and node.material_override == old[3],
			"Placement changed " + str(node.get_path()))
		if node == palms: continue
		if not edits.has(node):
			check(node.mesh == old[0], "Unexpected edit " + str(node.get_path()))
			continue
		var item: Dictionary = edits[node]
		counts[item.kind] = counts.get(item.kind,0)+1
		var m := node.get_active_material(0) as ShaderMaterial
		check(m != null and m.shader == WOOD.BARK, "Unpainted " + item.path)
		if not m or m.shader != WOOD.BARK: continue
		check_painting(m, "", "grove" if item.kind == "oak" else item.kind)
		if item.kind == "oak":
			check_painting(m, "old_", "ancient")
		var a := node.mesh.surface_get_arrays(0)
		for field in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
			check(a[field].size() == a[Mesh.ARRAY_VERTEX].size(), "Missing channel " + item.path)
		check(a[Mesh.ARRAY_TANGENT].size() == 4*a[Mesh.ARRAY_VERTEX].size(), "Missing tangents " + item.path)
		triangles += node.mesh.surface_get_array_index_len(0)/3
		if not "Racine" in item.path:
			var before := highest(old[0],item.indices.size())
			var after := highest(node.mesh,1)
			check(absf(before-after)<0.0001, "Height changed %s  %f / %f" % [item.path,before,after])
	for shape: CollisionShape3D in shapes:
		check(shapes[shape] == [shape.shape, shape.global_transform, shape.disabled], "Collision changed")
	check(palms.mesh.get_surface_count() == 3, "Old palm collars still present")
	for i in 3:
		check(leaves[i] == [hash(palms.mesh.surface_get_arrays(i)),palms.get_active_material(i)],
			"Palm fronds or fruit changed")
	check(counts == {"fir":50,"palm":1,"oak":57}, "Check tree coverage " + str(counts))
	print("WOOD meshes=",counts," triangles=",triangles," scene meshes=",nodes.size()," shapes=",shapes.size()," failures=",failures)
	nodes.clear()
	shapes.clear()
	edits.clear()
	world.queue_free()
	for i in 4: await process_frame
	quit(1 if failures else 0)

