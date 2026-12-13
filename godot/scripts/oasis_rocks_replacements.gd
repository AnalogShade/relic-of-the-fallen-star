@tool
extends RefCounted
## Replaces all legacy angular low-poly rocks in Sectors/OasisDuNord/OasisRocks
## (115 boulders across the northern Evil Forest, northern dunes, and Oasis)
## and Sectors/WesternPlains/Tile_46_collines_occidentales_2/Rocks with:
## - Inside Evil Forest: realistic sculpted dark volcanic basalt boulders (~45%),
##   ember-fissured basalt (~15%), and PBR dead logs/stumps (~40%), keeping trails & broods clear.
## - Outside Evil Forest (northern desert & oasis): realistic sculpted desert sandstone boulders.

const ZONE = preload("res://scripts/corrupted_forest_zone.gd")
const TRAILS = preload("res://scripts/forest_trails.gd")
const CARAVAN = preload("res://scripts/caravane_route_clearance.gd")
const CLEANUP = preload("res://scripts/corrupted_forest_cleanup.gd")
const DESERT_ROCK_SHADER = preload("res://shaders/desert_sandstone_rock.gdshader")
const ROCK_LIB_PATH := "res://assets/environment/rocks_blender/roches_bibliotheque.glb"
const DESERT_ALB_PATH := "res://assets/environment/desert_ground/desert_rock_v1.png"
const DESERT_NRM_PATH := "res://assets/environment/desert_ground/derived/desert_rock_v1_normal.png"

const DEAD_WOOD_PREFABS := [
	"res://scenes/vegetation_corrompue/tronc_couche_eclate.tscn",
	"res://scenes/vegetation_corrompue/souche_evidee_dechiquetee.tscn",
	"res://scenes/vegetation_corrompue/souche_basse_noueuse.tscn",
]

const BROOD_CENTERS: Array[Vector2] = [
	Vector2(-230.0, -150.0),
	Vector2(-234.0, -226.0),
	Vector2(-182.0, -162.0),
]

static var _bare_rock_meshes: Array[Mesh] = []
static var _bare_rock_sizes: Array[Vector3] = []

static func _load_bare_rocks() -> void:
	if not _bare_rock_meshes.is_empty():
		return
	var packed := load(ROCK_LIB_PATH) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		var nm := str(m.name).to_lower()
		# Prefer bare sculpted stone variants (not mossy plains rocks)
		if "mouss" in nm:
			continue
		var aabb := m.mesh.get_aabb()
		if aabb.size.length() > 0.35:
			_bare_rock_meshes.append(m.mesh)
			_bare_rock_sizes.append(aabb.size)
	inst.free()

static func _make_desert_rock_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = DESERT_ROCK_SHADER
	mat.resource_name = "M_Desert_Sandstone_Sculpted"
	mat.set_shader_parameter("albedo_tex", load(DESERT_ALB_PATH))
	mat.set_shader_parameter("normal_tex", load(DESERT_NRM_PATH))
	mat.set_shader_parameter("tile_meters", 3.0)
	mat.set_shader_parameter("normal_strength", 1.25)
	return mat

static func _extract_rock_islands(mesh: Mesh, xform: Transform3D) -> Array[Dictionary]:
	var all_tris: Array[Dictionary] = []
	var key_to_tris: Dictionary = {}
	for s in range(mesh.get_surface_count()):
		var arr := mesh.surface_get_arrays(s)
		if arr.is_empty():
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var idx = arr[Mesh.ARRAY_INDEX]
		var has_idx: bool = idx != null and idx.size() > 0
		var tc: int = (idx.size() / 3) if has_idx else (verts.size() / 3)
		for t in range(tc):
			var i0: int = idx[t * 3] if has_idx else t * 3
			var i1: int = idx[t * 3 + 1] if has_idx else t * 3 + 1
			var i2: int = idx[t * 3 + 2] if has_idx else t * 3 + 2
			var v0 := xform * verts[i0]
			var v1 := xform * verts[i1]
			var v2 := xform * verts[i2]
			var tid := all_tris.size()
			var k0 := Vector3i(roundi(v0.x * 20.0), roundi(v0.y * 20.0), roundi(v0.z * 20.0))
			var k1 := Vector3i(roundi(v1.x * 20.0), roundi(v1.y * 20.0), roundi(v1.z * 20.0))
			var k2 := Vector3i(roundi(v2.x * 20.0), roundi(v2.y * 20.0), roundi(v2.z * 20.0))
			all_tris.append({"v0": v0, "v1": v1, "v2": v2, "keys": [k0, k1, k2]})
			for k in [k0, k1, k2]:
				if not key_to_tris.has(k):
					key_to_tris[k] = PackedInt32Array()
				key_to_tris[k].append(tid)

	var visited := PackedByteArray()
	visited.resize(all_tris.size())
	var islands: Array[Dictionary] = []
	for start in range(all_tris.size()):
		if visited[start] != 0:
			continue
		var stack: Array[int] = [start]
		visited[start] = 1
		var min_p := Vector3(1e9, 1e9, 1e9)
		var max_p := Vector3(-1e9, -1e9, -1e9)
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			var td: Dictionary = all_tris[cur]
			for v: Vector3 in [td.v0, td.v1, td.v2]:
				min_p = min_p.min(v)
				max_p = max_p.max(v)
			for k in td.keys:
				var nbrs: PackedInt32Array = key_to_tris[k]
				for nb in nbrs:
					if visited[nb] == 0:
						visited[nb] = 1
						stack.append(nb)
		var size := max_p - min_p
		if size.length() < 0.25:
			continue
		islands.append({
			"pos": Vector3(0.5 * (min_p.x + max_p.x), min_p.y, 0.5 * (min_p.z + max_p.z)),
			"size": size,
		})
	return islands

static func _hide_mesh_and_collision(node: Node) -> void:
	if node is Node3D:
		node.visible = false
	for body in node.find_children("*", "CollisionObject3D", true, false):
		body.collision_layer = 0
		body.collision_mask = 0
	for col in node.find_children("*", "CollisionShape3D", true, false):
		col.disabled = true

static func _near_existing_foret_prop(world: Node3D, p2: Vector2, min_d: float) -> bool:
	var foret := world.get_node_or_null("ForetMalefique")
	if foret == null:
		return false
	for grp_name in ["ArbresMacabres", "SapinsCorrompus", "SouchesEtTroncs", "RochesMalefiques"]:
		var grp := foret.get_node_or_null(grp_name)
		if grp == null:
			continue
		for item in grp.get_children():
			if item is Node3D and item.visible:
				if p2.distance_to(Vector2(item.global_position.x, item.global_position.z)) < min_d:
					return true
	return false

static func apply(world: Node3D) -> void:
	if world == null or world.has_meta("oasis_rocks_replaced"):
		return
	world.set_meta("oasis_rocks_replaced", true)

	_load_bare_rocks()
	if _bare_rock_meshes.is_empty():
		push_error("OasisRocksReplacements: unable to load sculpted rocks from " + ROCK_LIB_PATH)
		return

	var sources: Array[MeshInstance3D] = []
	for rel in [
		"Sectors/OasisDuNord/OasisRocks",
		"Sectors/WesternPlains/Tile_46_collines_occidentales_2/Rocks",
	]:
		var node := world.get_node_or_null(rel) as MeshInstance3D
		if node != null and node.mesh != null and node.visible:
			sources.append(node)
	if sources.is_empty():
		return

	var holder := world.get_node_or_null("RochesNordRemplacees") as Node3D
	if holder == null:
		holder = Node3D.new()
		holder.name = "RochesNordRemplacees"
		world.add_child(holder)

	var dark_mat := CLEANUP._make_rock_material(false)
	var ember_mat := CLEANUP._make_rock_material(true)
	var desert_mat := _make_desert_rock_material()

	var wood_scenes: Array[PackedScene] = []
	for wp in DEAD_WOOD_PREFABS:
		var sc := load(wp) as PackedScene
		if sc != null:
			wood_scenes.append(sc)

	# Bucket rock transforms by (variant_index, material_key) for clean MultiMesh batching
	var batches: Dictionary = {}  # key -> {"mesh": Mesh, "mat": Material, "xforms": Array[Transform3D]}
	var col_body := StaticBody3D.new()
	col_body.name = "Collisions"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	holder.add_child(col_body)

	var count_evil_rocks := 0
	var count_evil_wood := 0
	var count_desert_rocks := 0
	var count_skipped := 0

	for src in sources:
		var islands := _extract_rock_islands(src.mesh, src.global_transform)
		_hide_mesh_and_collision(src)

		for isl in islands:
			var pos: Vector3 = isl.pos
			var sz: Vector3 = isl.size
			var p2 := Vector2(pos.x, pos.z)

			# Respect trail & caravan clearance strictly
			var td := minf(TRAILS.distance_to_path(p2), CARAVAN.distance_to_loop(p2))
			if td < 4.1:
				count_skipped += 1
				continue

			var h1 := ZONE._hash2(Vector2(floor(pos.x * 3.1), floor(pos.z * 3.1)))
			var h2 := ZONE._hash2(Vector2(floor(pos.x * 7.3 + 11.0), floor(pos.z * 5.9 - 4.0)))
			var yaw := h2 * TAU

			var in_evil := ZONE.is_in_forest(p2, 3.5)
			if in_evil:
				# Keep spider brood arenas and close neighbors uncluttered
				var too_close := _near_existing_foret_prop(world, p2, 3.0)
				for bc in BROOD_CENTERS:
					if p2.distance_to(bc) < 7.0:
						too_close = true
						break
				if too_close:
					count_skipped += 1
					continue

				# ~42% fallen dead logs / gnarled dead stumps, ~58% realistic dark/ember volcanic boulders
				if h1 < 0.42 and not wood_scenes.is_empty():
					var w_idx := int(floor(h2 * float(wood_scenes.size()))) % wood_scenes.size()
					var wood_inst := wood_scenes[w_idx].instantiate() as Node3D
					wood_inst.name = "BoisMortNord_%02d" % [count_evil_wood + 1]
					wood_inst.position = Vector3(pos.x, pos.y - 0.04, pos.z)
					wood_inst.rotation.y = yaw
					var w_sc := clampf(lerpf(0.85, 1.15, h1 / 0.42), 0.85, 1.15)
					wood_inst.scale = Vector3.ONE * w_sc
					holder.add_child(wood_inst)
					count_evil_wood += 1
					continue

			# Place a realistic sculpted boulder from roches_bibliotheque.glb
			var v_idx := int(floor(h1 * float(_bare_rock_meshes.size()))) % _bare_rock_meshes.size()
			var src_mesh := _bare_rock_meshes[v_idx]
			var src_sz := _bare_rock_sizes[v_idx]
			var target_w := clampf(maxf(sz.x, sz.z) * 0.88, 1.1, 3.8)
			var target_h := clampf(sz.y * 0.88, 0.55, 2.2)
			var sx := target_w / maxf(maxf(src_sz.x, src_sz.z), 0.25)
			var sy := target_h / maxf(src_sz.y, 0.25)
			# Keep natural rock proportions (avoid extreme stretching)
			var uniform_s := clampf(lerpf(sx, sy, 0.45), 0.55, 2.15)
			var sc_vec := Vector3(uniform_s * lerpf(0.92, 1.08, h2), uniform_s * clampf(sy / maxf(sx, 0.1), 0.72, 1.18), uniform_s)

			var b := Basis(Vector3.UP, yaw).scaled(sc_vec)
			var xf := Transform3D(b, Vector3(pos.x, pos.y - 0.12, pos.z))

			var mat_key := "desert"
			var mat: Material = desert_mat
			if in_evil:
				if h2 < 0.34:
					mat_key = "ember"
					mat = ember_mat
				else:
					mat_key = "dark"
					mat = dark_mat
				count_evil_rocks += 1
			else:
				count_desert_rocks += 1

			var bkey := "%s_%d" % [mat_key, v_idx]
			if not batches.has(bkey):
				batches[bkey] = {"mesh": src_mesh, "mat": mat, "xforms": []}
			batches[bkey].xforms.append(xf)

			# Lightweight cylinder collision matching boulder footprint
			var col := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = clampf(target_w * 0.38, 0.45, 1.6)
			cyl.height = clampf(target_h * 0.9, 0.5, 2.0)
			col.shape = cyl
			col.position = Vector3(pos.x, pos.y + cyl.height * 0.42, pos.z)
			col_body.add_child(col)

	for bkey in batches.keys():
		var bd: Dictionary = batches[bkey]
		var xforms: Array = bd.xforms
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bd.mesh
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Batch_" + str(bkey)
		mmi.multimesh = mm
		mmi.material_override = bd.mat
		holder.add_child(mmi)

	world.set_meta("oasis_rocks_evil_replaced", count_evil_rocks)
	world.set_meta("oasis_rocks_evil_deadwood", count_evil_wood)
	world.set_meta("oasis_rocks_desert_replaced", count_desert_rocks)
	world.set_meta("oasis_rocks_skipped", count_skipped)
