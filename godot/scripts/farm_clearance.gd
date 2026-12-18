@tool
extends RefCounted
## Clear trees, rocks, and undergrowth inside the castle plains farmhouse and wheat field plot.

const FARM_RECT := Rect2(-173.5, -0.5, 37.5, 26.5) # X in [-173.5, -136.0], Z in [-0.5, 26.0]
const SPUR_RECT := Rect2(-162.0, -11.0, 9.0, 12.0) # Access spur from castle road

static func _in_clear_zone(p: Vector3) -> bool:
	var xz := Vector2(p.x, p.z)
	return FARM_RECT.has_point(xz) or SPUR_RECT.has_point(xz)

static func _hide_node(node: Node) -> void:
	if node is Node3D:
		node.visible = false
	for body in node.find_children("*", "CollisionObject3D", true, false):
		body.collision_layer = 0
		body.collision_mask = 0

static func _filter_mesh_triangles(mesh_node: MeshInstance3D, prune_rect: Rect2) -> void:
	if mesh_node == null or mesh_node.mesh == null:
		return
	var src := mesh_node.mesh
	var xform := mesh_node.global_transform
	var modified := false
	var out_mesh := ArrayMesh.new()
	for s in range(src.get_surface_count()):
		var arrays := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var indices = arrays[Mesh.ARRAY_INDEX]
		var has_idx: bool = indices != null and indices.size() > 0
		var tri_count: int = (indices.size() / 3) if has_idx else (verts.size() / 3)
		var keep_indices := PackedInt32Array()
		var removed_any := false
		for t in range(tri_count):
			var i0: int = indices[t * 3] if has_idx else (t * 3)
			var i1: int = indices[t * 3 + 1] if has_idx else (t * 3 + 1)
			var i2: int = indices[t * 3 + 2] if has_idx else (t * 3 + 2)
			var w0 := xform * verts[i0]
			var w1 := xform * verts[i1]
			var w2 := xform * verts[i2]
			var c := (w0 + w1 + w2) / 3.0
			if prune_rect.has_point(Vector2(c.x, c.z)):
				removed_any = true
				modified = true
			else:
				keep_indices.append(i0)
				keep_indices.append(i1)
				keep_indices.append(i2)
		if removed_any:
			if keep_indices.is_empty():
				continue
			var new_arrays := arrays.duplicate()
			new_arrays[Mesh.ARRAY_INDEX] = keep_indices
			out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays)
			out_mesh.surface_set_material(out_mesh.get_surface_count() - 1, mesh_node.get_active_material(s))
		else:
			out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out_mesh.surface_set_material(out_mesh.get_surface_count() - 1, mesh_node.get_active_material(s))
	if modified:
		for s in range(mesh_node.get_surface_override_material_count()):
			mesh_node.set_surface_override_material(s, null)
		mesh_node.mesh = out_mesh
		# Rebuild static collision if this mesh has a ConcavePolygonShape3D sibling/child
		for col in mesh_node.find_children("*", "CollisionShape3D", true, false):
			if col.shape is ConcavePolygonShape3D:
				col.shape = out_mesh.create_trimesh_shape()

static func _filter_multimesh(mm_node: MultiMeshInstance3D, ground_cover := false) -> void:
	if mm_node == null or mm_node.multimesh == null:
		return
	var src := mm_node.multimesh
	var count := src.instance_count
	if count <= 0:
		return
	var xform := mm_node.global_transform
	var keep: Array[int] = []
	var removed := false
	for i in range(count):
		var t := src.get_instance_transform(i)
		var world_pos := xform * t.origin
		# Reuse this pass over the ground cover to clear the wooden bridge.
		if _in_clear_zone(world_pos) or (ground_cover and preload("res://scripts/pont_ruisseau.gd").covers_plant(world_pos.x, world_pos.z)):
			removed = true
		else:
			keep.append(i)
	if not removed:
		return
	var dst := src.duplicate() as MultiMesh
	dst.instance_count = keep.size()
	for ni in range(keep.size()):
		var oi := keep[ni]
		dst.set_instance_transform(ni, src.get_instance_transform(oi))
		if src.use_colors:
			dst.set_instance_color(ni, src.get_instance_color(oi))
		if src.use_custom_data:
			dst.set_instance_custom_data(ni, src.get_instance_custom_data(oi))
	mm_node.multimesh = dst

static func apply(world: Node3D) -> void:
	if world == null or world.has_meta("farm_clearance_applied"):
		return
	world.set_meta("farm_clearance_applied", true)

	# 1. Remove the single baked tree inside the farm plot on Tile_41 (GX=-154.7, GZ=9.3)
	var tile41 := world.get_node_or_null("Sectors/WesternPlains/Tile_41_plaine_du_chateau_3")
	if tile41 != null:
		var tree_prune := Rect2(-160.5, 3.5, 11.5, 11.5) # Tight around (-154.7, 9.3)
		for child in tile41.find_children("*", "MeshInstance3D", true, false):
			var cname := str(child.name)
			if "Terrain" in cname:
				continue
			if "Wood" in cname or "Tree" in cname or "Leaves" in cname or "Foliage" in cname or "Canopy" in cname:
				_filter_mesh_triangles(child as MeshInstance3D, tree_prune)

	# 2. Clear instanced rocks & their collisions inside the farm plot
	var rocks := world.get_node_or_null("RochesBlender")
	if rocks != null:
		for mm in rocks.find_children("*", "MultiMeshInstance3D", true, false):
			_filter_multimesh(mm as MultiMeshInstance3D)
		for col in rocks.find_children("*", "CollisionShape3D", true, false):
			var c3d := col as CollisionShape3D
			if _in_clear_zone(c3d.global_position):
				c3d.disabled = true

	# 3. Clear detailed grass, ferns, rosettes, and first-pass vegetation inside the farm plot
	for container_name in ["HerbesDetaillees", "FougeresDetaillees", "RosettesForestieres", "VegetationFirstPass"]:
		var container := world.get_node_or_null(container_name)
		if container == null:
			continue
		for mm in container.find_children("*", "MultiMeshInstance3D", true, false):
			_filter_multimesh(mm as MultiMeshInstance3D, true)
		if container_name == "VegetationFirstPass":
			for group_name in ["ArbresPlaines", "ArbresMontagne", "TouffesRocheuses"]:
				var grp := container.get_node_or_null(group_name)
				if grp == null:
					continue
				for plant in grp.get_children():
					if plant is Node3D and _in_clear_zone(plant.global_position):
						_hide_node(plant)
