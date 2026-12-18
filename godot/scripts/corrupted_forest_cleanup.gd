@tool
extends RefCounted
## Purges 100% of living green trees, foliage, bushes, ferns, and green grass
## inside the Evil Forest (Forêt Maléfique) organic perimeter, and converts
## light plains rocks inside the perimeter into dark volcanic basalt &
## ember-fissured basalt rocks matching the Diablo IV aesthetic.

const ZONE = preload("res://scripts/corrupted_forest_zone.gd")
const ROCK_SHADER = preload("res://shaders/corrupted_ember_rock.gdshader")
const ROCK_DARK_ALB := "res://assets/environment/vegetation_corrompue/textures/corrupt_rock_dark_albedo.png"
const ROCK_DARK_NRM := "res://assets/environment/vegetation_corrompue/textures/corrupt_rock_dark_normal.png"
const ROCK_DARK_RGH := "res://assets/environment/vegetation_corrompue/textures/corrupt_rock_dark_roughness.png"
const ROCK_EMBER_ALB := "res://assets/environment/vegetation_corrompue/textures/corrupt_rock_ember_albedo.png"
const ROCK_EMBER_NRM := "res://assets/environment/vegetation_corrompue/textures/corrupt_rock_ember_normal.png"
const ROCK_EMBER_RGH := "res://assets/environment/vegetation_corrompue/textures/corrupt_rock_ember_roughness.png"
const ROCK_EMBER_EMI := "res://assets/environment/vegetation_corrompue/textures/corrupt_rock_ember_emission.png"

static func _make_rock_material(ember: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ROCK_SHADER
	mat.resource_name = "M_Volcanic_Basalt_Ember" if ember else "M_Volcanic_Basalt_Dark"
	mat.set_shader_parameter("ember_enabled", ember)
	mat.set_shader_parameter("dark_albedo_tex", load(ROCK_DARK_ALB))
	if ember:
		mat.set_shader_parameter("albedo_tex", load(ROCK_EMBER_ALB))
		mat.set_shader_parameter("normal_tex", load(ROCK_EMBER_NRM))
		mat.set_shader_parameter("roughness_tex", load(ROCK_EMBER_RGH))
		mat.set_shader_parameter("emission_tex", load(ROCK_EMBER_EMI))
		mat.set_shader_parameter("ember_strength", 2.35)
		mat.set_shader_parameter("tile_meters", 2.8)
	else:
		mat.set_shader_parameter("albedo_tex", load(ROCK_DARK_ALB))
		mat.set_shader_parameter("normal_tex", load(ROCK_DARK_NRM))
		mat.set_shader_parameter("roughness_tex", load(ROCK_DARK_RGH))
		mat.set_shader_parameter("tile_meters", 2.7)
	return mat

static func _hide_node(node: Node) -> void:
	if node is Node3D:
		node.visible = false
	for body in node.find_children("*", "CollisionObject3D", true, false):
		body.collision_layer = 0
		body.collision_mask = 0
	for col in node.find_children("*", "CollisionShape3D", true, false):
		col.disabled = true

static func _aabb_could_intersect_zone(world_aabb: AABB) -> bool:
	# Quick conservative bounding check around Evil Forest (X <= -110, Z <= -62)
	if world_aabb.position.x > -108.0 or world_aabb.position.z > -60.0:
		return false
	return true

static func _filter_mesh_triangles_in_zone(mesh_node: MeshInstance3D) -> bool:
	if mesh_node == null or mesh_node.mesh == null or not mesh_node.visible:
		return false
	var src := mesh_node.mesh
	var xform := mesh_node.global_transform
	var world_aabb := xform * src.get_aabb()
	if not _aabb_could_intersect_zone(world_aabb):
		return false

	var modified := false
	var out_mesh := ArrayMesh.new()
	for s in range(src.get_surface_count()):
		var arrays := src.surface_get_arrays(s)
		if arrays.is_empty():
			continue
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
			if ZONE.should_purge_living(Vector2(c.x, c.z)):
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
		if out_mesh.get_surface_count() == 0:
			_hide_node(mesh_node)
		else:
			mesh_node.mesh = out_mesh
			for col in mesh_node.find_children("*", "CollisionShape3D", true, false):
				if col.shape is ConcavePolygonShape3D:
					col.shape = out_mesh.create_trimesh_shape()
	return modified

static func _filter_multimesh_in_zone(mm_node: MultiMeshInstance3D) -> int:
	if mm_node == null or mm_node.multimesh == null:
		return 0
	var src := mm_node.multimesh
	var count := src.instance_count
	if count <= 0:
		return 0
	var xform := mm_node.global_transform
	var keep: Array[int] = []
	for i in range(count):
		var wp := xform * src.get_instance_transform(i).origin
		if not ZONE.should_purge_living(Vector2(wp.x, wp.z)):
			keep.append(i)
	if keep.size() == count:
		return 0
	if keep.is_empty():
		mm_node.visible = false
		return count
	var dst := MultiMesh.new()
	dst.transform_format = src.transform_format
	dst.use_colors = src.use_colors
	dst.use_custom_data = src.use_custom_data
	dst.mesh = src.mesh
	dst.instance_count = keep.size()
	for ni in range(keep.size()):
		var oi := keep[ni]
		dst.set_instance_transform(ni, src.get_instance_transform(oi))
		if src.use_colors:
			dst.set_instance_color(ni, src.get_instance_color(oi))
		if src.use_custom_data:
			dst.set_instance_custom_data(ni, src.get_instance_custom_data(oi))
	mm_node.multimesh = dst
	return count - keep.size()

static func _convert_rocks_in_zone(world: Node3D) -> int:
	var rocks := world.get_node_or_null("RochesBlender")
	if rocks == null:
		return 0
	var dark_mat := _make_rock_material(false)
	var ember_mat := _make_rock_material(true)

	var holder := world.get_node_or_null("RochesVolcaniquesForetMalefique") as Node3D
	if holder == null:
		holder = Node3D.new()
		holder.name = "RochesVolcaniquesForetMalefique"
		world.add_child(holder)

	var converted := 0
	for mm_node in rocks.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm_node as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or mmi.multimesh.instance_count <= 0:
			continue
		var src := mmi.multimesh
		var xform := mmi.global_transform
		var keep_idx: Array[int] = []
		var dark_idx: Array[int] = []
		var ember_idx: Array[int] = []

		for i in range(src.instance_count):
			var wp := xform * src.get_instance_transform(i).origin
			var p2 := Vector2(wp.x, wp.z)
			if ZONE.should_darken_rock(p2):
				# Deterministic ~45% ember-fissured basalt, ~55% pure dark charred basalt
				var h := ZONE._hash2(Vector2(floor(wp.x * 1.7), floor(wp.z * 1.7)))
				if h < 0.45:
					ember_idx.append(i)
				else:
					dark_idx.append(i)
				converted += 1
			else:
				keep_idx.append(i)

		if dark_idx.is_empty() and ember_idx.is_empty():
			continue

		# Rebuild source MultiMesh with only rocks outside the Evil Forest
		if keep_idx.is_empty():
			mmi.visible = false
		else:
			var kept := MultiMesh.new()
			kept.transform_format = src.transform_format
			kept.use_colors = src.use_colors
			kept.use_custom_data = src.use_custom_data
			kept.mesh = src.mesh
			kept.instance_count = keep_idx.size()
			for ni in range(keep_idx.size()):
				var oi := keep_idx[ni]
				kept.set_instance_transform(ni, src.get_instance_transform(oi))
				if src.use_colors:
					kept.set_instance_color(ni, src.get_instance_color(oi))
				if src.use_custom_data:
					kept.set_instance_custom_data(ni, src.get_instance_custom_data(oi))
			mmi.multimesh = kept

		# Spawn dark basalt & ember-fissured clones with identical world transforms
		for pair in [[dark_idx, dark_mat, "_Dark"], [ember_idx, ember_mat, "_Ember"]]:
			var idxs: Array[int] = pair[0]
			if idxs.is_empty():
				continue
			var dst_mm := MultiMesh.new()
			dst_mm.transform_format = MultiMesh.TRANSFORM_3D
			dst_mm.mesh = src.mesh
			dst_mm.instance_count = idxs.size()
			for ni in range(idxs.size()):
				dst_mm.set_instance_transform(ni, xform * src.get_instance_transform(idxs[ni]))
			var dst_node := MultiMeshInstance3D.new()
			dst_node.name = str(mmi.name) + str(pair[2])
			dst_node.multimesh = dst_mm
			dst_node.material_override = pair[1]
			holder.add_child(dst_node)

	# Also darken any retained tile rock meshes inside the Evil Forest (e.g. Tile_46_collines_occidentales_2/Rocks)
	var sectors := world.get_node_or_null("Sectors/WesternPlains")
	if sectors != null:
		for mi in sectors.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := mi as MeshInstance3D
			if mesh_node == null or not mesh_node.visible or mesh_node.mesh == null:
				continue
			var nm := str(mesh_node.name)
			if "Rock" in nm or "Rocher" in nm or "Boulder" in nm:
				var c: Vector3 = (mesh_node.global_transform * mesh_node.mesh.get_aabb()).get_center()
				if ZONE.should_darken_rock(Vector2(c.x, c.z)):
					mesh_node.material_override = ember_mat
					converted += 1

	return converted

static func _enhance_ember_materials_and_glow(world: Node3D) -> void:
	# Enable crisp high-threshold HDR bloom on WorldEnvironment so glowing ember fissures
	# emit a soft warm orange-red halo without affecting daylight sky or grass.
	var env_node := world.get_node_or_null("Original/WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var env := env_node.environment
		env.glow_enabled = true
		env.glow_hdr_threshold = 1.45
		env.glow_hdr_scale = 2.0
		env.glow_intensity = 0.55
		env.glow_strength = 0.95
		env.glow_bloom = 0.08
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Upgrade ember materials inside ForetMalefique so cracks breathe subtly and catch warm halo glow
	var foret := world.get_node_or_null("ForetMalefique")
	if foret == null:
		return
	var ember_shader_mat := _make_rock_material(true)
	ember_shader_mat.set_shader_parameter("ember_strength", 2.55)
	for mi in foret.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := mi as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			continue
		for s in range(mesh_node.mesh.get_surface_count()):
			var mat := mesh_node.get_active_material(s)
			if mat != null and "M_Corrupt_Rock_Ember" in mat.resource_name:
				mesh_node.set_surface_override_material(s, ember_shader_mat)

static func apply(world: Node3D, yield_frame := Callable()) -> void:
	if world == null or world.has_meta("corrupted_forest_cleanup_applied"):
		return
	world.set_meta("corrupted_forest_cleanup_applied", true)

	var purged_meshes := 0
	var purged_instances := 0

	# 1. Purge ALL living trees, foliage & undergrowth baked into WesternPlains tiles inside the Evil Forest
	var wp_node := world.get_node_or_null("Sectors/WesternPlains")
	if wp_node != null:
		for mi in wp_node.find_children("*", "MeshInstance3D", true, false):
			if yield_frame.is_valid(): await yield_frame.call()
			var mesh_node := mi as MeshInstance3D
			if mesh_node == null or not mesh_node.visible:
				continue
			var cname := str(mesh_node.name)
			if "Terrain" in cname or "Water" in cname or "Ocean" in cname or "Castle" in cname or "Chateau" in cname or "House" in cname or "Maison" in cname or "Rock" in cname:
				continue
			var is_living_veg := (
				"Tree" in cname or "Arbre" in cname or "Wood" in cname or "Tronc" in cname
				or "Canop" in cname or "Foliage" in cname or "Leaves" in cname
				or "Sapin" in cname or "Pine" in cname or "Undergrowth" in cname
				or "Grass" in cname or "Herb" in cname or "Bush" in cname or "Shrub" in cname
			)
			if is_living_veg and not mesh_node.has_meta("whole_tree_clearance"):
				if _filter_mesh_triangles_in_zone(mesh_node):
					purged_meshes += 1

	# 2. Purge living instanced vegetation inside the Evil Forest
	for root_name in ["VegetationFirstPass", "HerbesDetaillees", "FougeresDetaillees"]:
		var vroot := world.get_node_or_null(root_name)
		if vroot == null:
			continue
		for grp_name in ["ArbresPlaines", "ArbresMontagne", "TouffesRocheuses"]:
			var grp := vroot.get_node_or_null(grp_name)
			if grp == null:
				continue
			for child in grp.get_children():
				if child is Node3D and ZONE.should_purge_living(Vector2(child.global_position.x, child.global_position.z)):
					_hide_node(child)
					purged_instances += 1
		for mm in vroot.find_children("*", "MultiMeshInstance3D", true, false):
			if yield_frame.is_valid(): await yield_frame.call()
			purged_instances += _filter_multimesh_in_zone(mm as MultiMeshInstance3D)

	for bush_root_name in ["ArbustesABaies", "RosettesForestieres"]:
		var broot := world.get_node_or_null(bush_root_name)
		if broot == null:
			continue
		for child in broot.get_children():
			if child is Node3D and ZONE.should_purge_living(Vector2(child.global_position.x, child.global_position.z)):
				_hide_node(child)
				purged_instances += 1

	# 3. Convert light plains rocks inside the Evil Forest into dark volcanic basalt / ember-fissured basalt
	var converted_rocks := _convert_rocks_in_zone(world)

	# 4. Enhance ember glow halo & WorldEnvironment HDR bloom
	_enhance_ember_materials_and_glow(world)

	world.set_meta("corrupted_forest_purged_meshes", purged_meshes)
	world.set_meta("corrupted_forest_purged_instances", purged_instances)
	world.set_meta("corrupted_forest_converted_rocks", converted_rocks)
