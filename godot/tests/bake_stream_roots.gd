extends SceneTree
## Offline only. Conform the exposed buttresses to the assembled terrain.
## Run with --headless --path godot -s res://tests/bake_stream_roots.gd
const OUT := "res://assets/environment/scene_cleanup/"
const CENTRES := {2: Vector2(-10,-5), 3: Vector2(11,-8), 4: Vector2(-7,-13), 5: Vector2(8,-19)}
var vertex_count := 0
var excluded: Array[RID] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world: Node = load("res://scenes/world/open_world.tscn").instantiate()
	# Read the original endpoints before the runtime cleanup replaces the meshes.
	var variants := world.get_node("Original/EnvironmentArt/TreeVariants")
	var sources := {}
	for node in variants.get_children():
		if "TEST_Wood_Racine" in str(node.name):
			sources[str(node.name).get_slice("_", 3).to_int()] = node.mesh
	root.add_child(world)
	current_scene = world
	for i in 12: await process_frame
	await physics_frame
	for body in world.find_children("*", "CollisionObject3D", true, false):
		if not "Terrain" in str(body.get_path()):
			excluded.append(body.get_rid())
	for group in CENTRES:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		vertex_count = 0
		var faces := PackedVector3Array()
		var centre: Vector2 = CENTRES[group]
		for i in range(group * 5, group * 5 + 5):
			var tip := centre
			for p: Vector3 in sources[i].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var point := Vector2(p.x, p.z)
				if point.distance_squared_to(centre) > tip.distance_squared_to(centre):
					tip = point
			_build_root(surface, faces, centre, tip, i)
		surface.generate_normals()
		var mesh := surface.commit()
		var collision := ConcavePolygonShape3D.new()
		collision.set_faces(faces)
		var path := OUT + "stream_roots_%d" % group
		if ResourceSaver.save(mesh, path + ".res") != OK or ResourceSaver.save(collision, path + "_collision.res") != OK:
			quit(1)
			return
		print(path, " triangles ", mesh.get_faces().size()/3, " collision ", faces.size()/3)
	world.free()
	quit()

func _height(p: Vector2) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, 12, p.y), Vector3(p.x, -5, p.y), 1, excluded)
	var hit := root.get_world_3d().direct_space_state.intersect_ray(query)
	assert(not hit.is_empty())
	return hit.position.y

func _point(start: Vector2, end: Vector2, seed_id: int, t: float, u: float) -> Vector3:
	var axis := end - start
	var side := Vector2(axis.y, -axis.x).normalized()
	var bend := 0.13 * sin(t * TAU + seed_id) * sin(PI * t)
	var width := 0.48 * pow(1.0 - t, 1.25) + 0.045
	var p := start + axis * t + side * (bend + width * u)
	var crown := (0.97 + 0.08 * cos(seed_id)) * pow(1.0 - t, 2.2) + 0.04
	# Bury both margins and the taper. The top follows the bank even on dips.
	var y := _height(p) + (crown + 0.14) * (1.0 - u*u) - 0.14 - 0.13 * smoothstep(0.76, 1.0, t)
	return Vector3(p.x, y, p.y)

func _build_root(surface: SurfaceTool, faces: PackedVector3Array, start: Vector2, end: Vector2, seed_id: int) -> void:
	var steps := ceili(start.distance_to(end) / 0.33)
	var base := vertex_count
	vertex_count += (steps + 1) * 7
	for i in steps + 1:
		for j in 7:
			surface.add_vertex(_point(start, end, seed_id, float(i)/steps, j/3.0 - 1.0))
			if i == 0 or j == 0: continue
			var n := base + i * 7 + j
			for idx in [n-8, n-7, n, n-8, n, n-1]:
				surface.add_index(idx)
	# Low, flush tips need no physical edge. Use a simple ridge around the trunk.
	var previous: Array[Vector3] = []
	for i in 5:
		var row: Array[Vector3] = []
		for u in [-1.0, 0.0, 1.0]:
			row.append(_point(start, end, seed_id, i * 0.19, u))
		if i > 0:
			for j in 2:
				faces.append_array([previous[j], previous[j+1], row[j+1], previous[j], row[j+1], row[j]])
		previous = row
