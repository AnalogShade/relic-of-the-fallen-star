extends SceneTree
## Offline repair of the merged forest meshes. Run on the original scene_cleanup
## resources. Only --write replaces the existing mesh/collision pairs.
const DIRECTORY := "res://assets/environment/scene_cleanup/"
const TERRAIN := 1 << 30
var query := PhysicsRayQueryParameters3D.new()
var fitted := 0
var trunks := 0
var skipped := 0
var largest_shift := 0.0
var floating_tips := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world: Node = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for i in 12: await process_frame
	for body in world.find_children("*", "StaticBody3D", true, false):
		if "Terrain" in str(body.get_path()) and body.collision_layer & 1:
			body.collision_layer |= TERRAIN
	query.collision_mask = TERRAIN
	await physics_frame
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "cleanup.json"))
	for item in data.meshes:
		if not item.path.ends_with("/Wood"): continue
		assert(world.get_node(item.path).global_transform.is_equal_approx(Transform3D.IDENTITY))
		_fit_tile(item)
	print("TOTAL roots=", fitted, " bases=", trunks, " missing terrain=", skipped, " largest=", largest_shift, " exposed ends=", floating_tips)
	world.free()
	quit()

func height(p: Vector3) -> float:
	query.from = Vector3(p.x, p.y + 4, p.z)
	query.to = Vector3(p.x, p.y - 6, p.z)
	var hit := root.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position.y if hit else INF

func _fit_tile(item: Dictionary) -> void:
	var mesh := load(item.mesh) as ArrayMesh
	var corrected := ArrayMesh.new()
	var parts := {}
	var bases: Array[Vector3] = []
	var before := fitted
	var old_trunks := trunks
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		parts[s] = components(vertices, a[Mesh.ARRAY_INDEX])
		for part in parts[s]:
			if part.size() != 88: continue
			part.sort_custom(func(u, v): return u.y < v.y)
			bases.append(centre(part.slice(0, 11)))
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var changes := {}
		for part in parts[s]:
			if part.size() == 88:
				var lowered := false
				for p in part.slice(0, 11):
					var y := height(p)
					if not is_inf(y) and p.y > y - 0.08:
						changes[p] = Vector3(p.x, y - 0.12, p.z)
						lowered = true
				if lowered: trunks += 1
			elif part.size() == 21:
				_fit_root(part, bases, changes)
		var touched := {}
		for i in vertices.size():
			if changes.has(vertices[i]):
				vertices[i] = changes[vertices[i]]
				touched[i] = true
		a[Mesh.ARRAY_VERTEX] = vertices
		# Keep the source triangle order used by the caravan clearance pass.
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var accumulated := PackedVector3Array()
		accumulated.resize(normals.size())
		for k in range(0, indices.size(), 3):
			var p := vertices[indices[k]]
			var n := (vertices[indices[k+2]] - p).cross(vertices[indices[k+1]] - p)
			if not (indices[k] in touched or indices[k+1] in touched or indices[k+2] in touched): continue
			for j in 3: accumulated[indices[k+j]] += n
		for i in touched: normals[i] = accumulated[i].normalized()
		a[Mesh.ARRAY_NORMAL] = normals
		corrected.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		corrected.surface_set_material(s, mesh.surface_get_material(s).duplicate())
		corrected.surface_set_name(s, mesh.surface_get_name(s))
	print(item.path, " roots=", fitted-before, "/", bases.size()*5, " bases=", trunks-old_trunks)
	if not "--write" in OS.get_cmdline_user_args() or (before == fitted and old_trunks == trunks): return
	var shape := load(item.collision) as ConcavePolygonShape3D
	assert(shape.get_faces().size() == corrected.get_faces().size())
	shape.set_faces(corrected.get_faces())
	if ResourceSaver.save(corrected, item.mesh, ResourceSaver.FLAG_COMPRESS) != OK or ResourceSaver.save(shape, item.collision, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Failed saving " + item.mesh)
		quit(1)

func centre(group: Array) -> Vector3:
	var mean := Vector3.ZERO
	for p in group: mean += p
	return mean / group.size()

func _fit_root(part: Array, bases: Array[Vector3], changes: Dictionary) -> void:
	# The seven-sided roots and branches share a material. Only roots begin
	# just above a trunk's bottom ring. Never pull canopy wood down to earth.
	var base := Vector3.ZERO
	var distance := 1.5
	for p in part:
		for b in bases:
			var d: float = p.distance_squared_to(b)
			if d < distance:
				base = b
				distance = d
	if distance >= 1.5: return
	part.sort_custom(func(u, v):
		return Vector2(u.x - base.x, u.z - base.z).length_squared() < Vector2(v.x - base.x, v.z - base.z).length_squared()
	)
	var rings := [part.slice(0, 7), part.slice(7, 14), part.slice(14)]
	var offsets: Array[float] = []
	for i in 3:
		var c := centre(rings[i])
		var y := height(c)
		if is_inf(y):
			skipped += 1
			return
		var bottom := INF
		var top := -INF
		for p in rings[i]:
			bottom = minf(bottom, p.y)
			top = maxf(top, p.y)
		# Maintain the flare where wood meets the trunk and bury the end cap.
		if i == 2 and bottom > y + 0.02: floating_tips += 1
		var dy: float = y - top - 0.09 if i == 2 else y - bottom - 0.10
		largest_shift = maxf(largest_shift, -dy)
		offsets.append(minf(0.0, dy))
	if offsets.min() > -0.04: return
	for i in 3:
		for p in rings[i]: changes[p] = p + Vector3.UP * offsets[i]
	fitted += 1

# Each imported stem is a connected component, with split vertices at UV seams.
func components(vertices: PackedVector3Array, indices: PackedInt32Array) -> Array:
	var edges := {}
	for i in range(0, indices.size(), 3):
		for j in 3:
			var a := vertices[indices[i+j]]
			var b := vertices[indices[i+(j+1)%3]]
			if not edges.has(a): edges[a] = []
			edges[a].append(b)
	var result := []
	for point in edges.keys():
		if not edges.has(point): continue
		var stack := [point]
		var group := []
		while stack:
			var p: Vector3 = stack.pop_back()
			if not edges.has(p): continue
			group.append(p)
			stack.append_array(edges[p])
			edges.erase(p)
		result.append(group)
	return result
