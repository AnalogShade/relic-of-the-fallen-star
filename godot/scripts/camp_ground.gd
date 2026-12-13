extends Node3D
## In Compatibility a shadowed omni light adds a lighting pass over the
## entire receiving mesh. Isolate the fire's footprint on the 64 m tile.
## Keep the original mesh for distant LODs and all terrain/physics queries.
var _terrain: MeshInstance3D
var _bounds: AABB

func setup(terrain: MeshInstance3D, fire: OmniLight3D) -> void:
	_terrain = terrain
	_bounds = terrain.global_transform * terrain.get_aabb()
	var data := terrain.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var center := fire.global_position
	var radius := fire.omni_range + 0.25
	var groups := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(),
			PackedInt32Array(), PackedInt32Array()]
	# Assign each triangle exactly once. Only the central patch can overlap
	# the light's AABB. Do not cut or interpolate edges between patches.
	var masks := PackedByteArray()
	var xform := terrain.global_transform
	for vertex in vertices:
		var p := xform * vertex - center
		var mask := 0
		if p.x < -radius: mask |= 1
		if p.x > radius: mask |= 2
		if p.z < -radius: mask |= 4
		if p.z > radius: mask |= 8
		masks.append(mask)
	for i in range(0, indices.size(), 3):
		var mask := masks[indices[i]] & masks[indices[i+1]] & masks[indices[i+2]]
		var group := 0
		if mask & 1: group = 1
		elif mask & 2: group = 2
		elif mask & 4: group = 3
		elif mask & 8: group = 4
		groups[group].append(indices[i])
		groups[group].append(indices[i+1])
		groups[group].append(indices[i+2])
	for group in groups:
		if not group.is_empty():
			_add_patch(group, vertices, data[Mesh.ARRAY_NORMAL])
	visible = false
	_process(0.0)

func _add_patch(indices: PackedInt32Array, vertices: PackedVector3Array, normals: PackedVector3Array) -> void:
	# The world ground shader uses only position and normal, in world space.
	var remap := PackedInt32Array()
	remap.resize(vertices.size())
	remap.fill(-1)
	var points := PackedVector3Array()
	var directions := PackedVector3Array()
	for i in indices.size():
		var source := indices[i]
		if remap[source] < 0:
			remap[source] = points.size()
			points.append(vertices[source])
			directions.append(normals[source])
		indices[i] = remap[source]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = directions
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var patch := MeshInstance3D.new()
	patch.mesh = mesh
	patch.material_override = _terrain.material_override
	patch.cast_shadow = _terrain.cast_shadow
	patch.layers = _terrain.layers
	add_child(patch)
	patch.global_transform = _terrain.global_transform

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var nearby := camera != null and _bounds.grow(2.0).has_point(camera.global_position)
	if visible != nearby:
		_terrain.visible = not nearby
		visible = nearby
