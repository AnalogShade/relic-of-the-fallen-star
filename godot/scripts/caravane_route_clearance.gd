@tool
extends RefCounted
## Définition centrale du grand circuit circulaire de la caravane (~950 m)
## et dégagement propre des arbres, rochers, souches et ronces sur son corridor
## dans tous les biomes (forêt, plaines, forêt maléfique, désert & oasis).

# Boucle fermée dans le sens horaire (départ près du ruisseau -> pont en bois ->
# spawn du joueur -> plaines & parvis du château -> forêt maléfique ->
# désert du nord & oasis -> porte des sources -> vallée du ruisseau).
const LOOP_WAYPOINTS: Array[Vector2] = [
	# --- Vallée du ruisseau (approche nord-est vers le pont médiéval) ---
	Vector2(18.0, -54.0),    # 0. Rive est en aval de la source (loin du camp bandits)
	Vector2(18.0, -34.0),    # 1. Sentier boisé longeant le ruisseau
	Vector2(18.0, -16.0),    # 2. Clairière est (dégagée du sanctuaire)
	Vector2(15.5, -3.0),     # 3. Virage doux vers le pont
	Vector2(9.0, 2.0),       # 4. Approche est du pont en bois
	Vector2(6.0, 2.0),       # 5. Entrée est du tablier (alignement droit)
	Vector2(-6.2, 2.0),      # 6. Sortie ouest du tablier (alignement droit)
	Vector2(-10.5, 2.8),     # 7. Sortie ouest face au point de départ du joueur (-7, 12)

	# --- Forêt des Lueurs -> Plaines de l'Ouest & Château ---
	Vector2(-18.5, 5.0),     # 8. Passe devant Maelor (-13, 8) et le joueur
	Vector2(-26.0, 12.0),    # 9. Vallon ouest
	Vector2(-36.0, 19.0),    # 10. Montée douce au sud de la colline de la cabane
	Vector2(-50.0, 23.0),    # 11. Plateau boisé sud-cabane
	Vector2(-68.0, 24.0),    # 12. Rejoint le sentier existant vers les plaines
	Vector2(-84.0, 14.0),    # 13. Descente douce vers la lisière ouest
	Vector2(-95.0, -5.0),    # 14. Lisière plaines du château
	Vector2(-110.0, -13.5),  # 15. Route des plaines
	Vector2(-125.0, -16.5),  # 16. Carrefour plaines / forêt maléfique
	Vector2(-148.0, -15.5),  # 17. Approche de la fermette d'Éline
	Vector2(-165.0, -10.5),  # 18. Parvis devant le pont du château & la fermette
	Vector2(-169.5, -16.0),  # 19. Courbe panoramique face aux douves du château
	Vector2(-165.0, -30.0),  # 20. Départ vers le nord-ouest

	# --- Montée vers la Forêt Maléfique ---
	Vector2(-158.0, -50.0),  # 21. Rejoint la piste nord
	Vector2(-175.0, -75.0),  # 22. Lisière sombre
	Vector2(-192.0, -102.0), # 23. Entrée de la forêt maléfique
	Vector2(-208.0, -130.0), # 24. Cœur boisé corrompu
	Vector2(-218.0, -158.0), # 25. Piste profonde
	Vector2(-224.0, -186.0), # 26. Virage nord-ouest en forêt maléfique
	Vector2(-212.0, -214.0), # 27. Sortie nord de la forêt maléfique

	# --- Traversée du Désert du Nord & Oasis du Nord ---
	Vector2(-186.0, -226.0), # 28. Transition terre sombre -> sable
	Vector2(-152.0, -222.0), # 29. Dunes occidentales du désert nord
	Vector2(-118.0, -220.0), # 30. Traversée des dunes
	Vector2(-84.0, -224.0),  # 31. Crête douce de sable
	Vector2(-50.0, -220.0),  # 32. Approche ouest de l'oasis
	Vector2(-26.0, -217.0),  # 33. Rejoint la piste de l'Oasis du Nord
	Vector2(-4.0, -234.0),   # 34. Contournement nord-ouest du lac de l'oasis
	Vector2(16.0, -242.0),   # 35. Sommet nord de l'oasis (dunes & palmiers)
	Vector2(42.0, -231.0),   # 36. Dunes orientales de l'oasis
	Vector2(42.0, -206.0),   # 37. Descente est de l'oasis
	Vector2(38.0, -180.0),   # 38. Piste du désert vers le sud
	Vector2(34.0, -154.0),   # 39. Plateau avant la Porte des Sources

	# --- Descente douce par la Porte des Sources vers le Ruisseau ---
	Vector2(29.0, -130.0),   # 40. Entrée du col de la Porte des Sources
	Vector2(20.0, -118.0),   # 41. Lacet doux dans le col
	Vector2(22.0, -104.0),   # 42. Débouché dans la vallée des sources
	Vector2(19.0, -86.0),    # 43. Rive est du haut ruisseau
	Vector2(17.0, -70.0),    # 44. Retour le long du ruisseau
]

# Segments de chemin à peindre dans le shader (ceux qui complètent les sentiers existants)
const TREE_CLEAR_RADIUS := 3.85
const ROCK_CLEAR_RADIUS := 3.55
const SMALL_PROP_CLEAR_RADIUS := 2.65

static var _grid := preload("res://scripts/path_segment_grid.gd").new()

static func _static_init() -> void:
	for i in LOOP_WAYPOINTS.size():
		_grid.add(LOOP_WAYPOINTS[i], LOOP_WAYPOINTS[(i + 1) % LOOP_WAYPOINTS.size()])

static func distance_to_loop(p: Vector2) -> float:
	var best := 10000.0
	var n := LOOP_WAYPOINTS.size()
	for i in range(n):
		var a := LOOP_WAYPOINTS[i]
		var b := LOOP_WAYPOINTS[(i + 1) % n]
		var nearest := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := p.distance_to(nearest)
		if d < best:
			best = d
	return best

static func _hide_obstacle(node: Node) -> void:
	if node is Node3D:
		node.visible = false
	for body in node.find_children("*", "CollisionObject3D", true, false):
		body.collision_layer = 0
		body.collision_mask = 0
	for col in node.find_children("*", "CollisionShape3D", true, false):
		col.disabled = true

static func _variant_group(name_text: String) -> int:
	var suffix := name_text.get_slice("_", name_text.get_slice_count("_") - 1)
	var number := suffix.to_int() if suffix.is_valid_int() else 0
	if "Tronc" in name_text: return number
	if "Racine" in name_text: return number / 5
	if "Branche" in name_text: return number / 7
	if "Leaves" in name_text: return number / 8
	return -1

# Les troncs, branches et cartes de feuillage sont fusionnés par matériau.
# Sur ces tuiles les deux découpes (route et forêt maléfique) traversaient
# des arbres. Intervalles de triangles [début, fin) des arbres entiers,
# après scene_grounding_cleanup et broadleaf_foliage, toutes surfaces cumulées.
# Le premier nombre vérifie la taille du maillage avant toute découpe.
const TREE_CUTS := {
	"Tile_02_vallee_des_sources": {
		"Wood": [27632, 344,516, 4172,4628, 8276,8732, 9188,9644, 20588,21044, 23504,23676, 25224,25396, 25568,25740],
		"Leaves": [190350, 139960,141182, 141780,142568, 143134,144648, 145260,157856, 159092,159748],
	},
	"Tile_42_pres_des_hauteurs_1": {
		"Wood": [4396, 344,688, 1600,4396],
		"Leaves": [26390, 0,1052, 1538,2008, 2980,3498, 4968,6892, 7486,8224, 12078,26390],
	},
	"Tile_43_pres_des_hauteurs_2": {
		"Wood": [2512, 0,2512],
		"Leaves": [17758, 0,17758],
	},
	"Tile_44_pres_des_hauteurs_3": {
		"Wood": [21980, 6116,6572, 20776,20948],
		"Leaves": [151308, 8504,9182, 11454,13296, 15598,16702, 18922,20086],
	},
	"Tile_47_collines_occidentales_3": {
		"Wood": [21352, 172,344, 860,1032, 1204,1548, 2460,2916, 5196,5652, 6564,7020,
			7932,8388, 9300,9756, 12036,12948, 13404,13860, 14316,14772, 15228,15684,
			16140,17052, 17740,18084, 18600,18772, 19288,19460, 20320,20664, 21008,21352],
		"Leaves": [143924, 0,41156, 41590,42450, 43688,44930, 45824,46774, 47202,47710, 48142,48586],
	},
}

static func _tree_cuts(node: MeshInstance3D) -> Array:
	if node.name != &"Wood" and node.name != &"Leaves":
		return []
	var tile := node.get_parent()
	if tile.name == &"Art":
		tile = tile.get_parent()
	if not TREE_CUTS.has(str(tile.name)):
		return []
	var cuts: Array = TREE_CUTS[str(tile.name)][str(node.name)]
	var count := 0
	for s in node.mesh.get_surface_count():
		count += node.mesh.surface_get_array_index_len(s)
	if count != cuts[0] * 3:
		push_warning("Tree mesh changed, check clearance: " + str(node.get_path()))
		return []
	return cuts

static func _filter_mesh_triangles_along_loop(mesh_node: MeshInstance3D, clear_radius: float) -> bool:
	if mesh_node == null or mesh_node.mesh == null:
		return false
	var src := mesh_node.mesh
	var xform := mesh_node.global_transform
	# Rejet rapide par AABB global
	var world_aabb := xform * src.get_aabb()
	var center2 := Vector2(world_aabb.get_center().x, world_aabb.get_center().z)
	var cuts := _tree_cuts(mesh_node)
	var max_ext := maxf(world_aabb.size.x, world_aabb.size.z) * 0.65 + clear_radius + 2.0
	if cuts.is_empty() and distance_to_loop(center2) > max_ext:
		return false

	var offset := 0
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
		if not cuts.is_empty():
			var cursor := 0
			for k in range(1, cuts.size(), 2):
				var start := clampi(cuts[k] * 3 - offset, 0, indices.size())
				var end := clampi(cuts[k + 1] * 3 - offset, 0, indices.size())
				if end > start:
					keep_indices.append_array(indices.slice(cursor, start))
					cursor = end
			keep_indices.append_array(indices.slice(cursor))
			offset += indices.size()
			removed_any = keep_indices.size() != indices.size()
			modified = modified or removed_any
		else:
			for t in range(tri_count):
				var i0: int = indices[t * 3] if has_idx else (t * 3)
				var i1: int = indices[t * 3 + 1] if has_idx else (t * 3 + 1)
				var i2: int = indices[t * 3 + 2] if has_idx else (t * 3 + 2)
				var w0 := xform * verts[i0]
				var w1 := xform * verts[i1]
				var w2 := xform * verts[i2]
				var c := (w0 + w1 + w2) / 3.0
				if _grid.local_distance(Vector2(c.x, c.z)) < clear_radius:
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
		if not cuts.is_empty():
			mesh_node.set_meta("whole_tree_clearance", true)
		for s in range(mesh_node.get_surface_override_material_count()):
			mesh_node.set_surface_override_material(s, null)
		if out_mesh.get_surface_count() == 0:
			_hide_obstacle(mesh_node)
		else:
			mesh_node.mesh = out_mesh
			for col in mesh_node.find_children("*", "CollisionShape3D", true, false):
				if col.shape is ConcavePolygonShape3D:
					col.shape = out_mesh.create_trimesh_shape()
	return modified

static func _filter_multimesh_along_loop(mm_node: MultiMeshInstance3D, clear_radius: float) -> int:
	if mm_node == null or mm_node.multimesh == null:
		return 0
	var src := mm_node.multimesh
	var count := src.instance_count
	if count <= 0:
		return 0
	var xform := mm_node.global_transform
	var keep: Array[int] = []
	for i in range(count):
		var world_pos := xform * src.get_instance_transform(i).origin
		if _grid.local_distance(Vector2(world_pos.x, world_pos.z)) >= clear_radius:
			keep.append(i)
	if keep.size() == count:
		return 0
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

static func apply(world: Node3D, yield_frame := Callable()) -> void:
	if world == null or world.has_meta("caravane_route_cleared"):
		return
	world.set_meta("caravane_route_cleared", true)

	var cleared_nodes := 0

	# 1. Arbres & rochers de la forêt centrale originale (TreeVariants)
	var variants := world.get_node_or_null("Original/EnvironmentArt/TreeVariants")
	if variants != null:
		var blocked_groups := {}
		for node in variants.get_children():
			if not (node is MeshInstance3D) or not node.visible:
				continue
			var nname := str(node.name)
			if "TEST_Wood_Tronc" in nname:
				var c: Vector3 = node.global_transform * node.get_aabb().get_center()
				if _grid.local_distance(Vector2(c.x, c.z)) < TREE_CLEAR_RADIUS:
					blocked_groups[_variant_group(nname)] = true
			elif nname.begins_with("TEST_Rock"):
				var c: Vector3 = node.global_transform * node.get_aabb().get_center()
				if _grid.local_distance(Vector2(c.x, c.z)) < ROCK_CLEAR_RADIUS:
					_hide_obstacle(node)
					cleared_nodes += 1
		for node in variants.get_children():
			var grp := _variant_group(str(node.name))
			if grp >= 0 and blocked_groups.has(grp):
				_hide_obstacle(node)
				cleared_nodes += 1

	# 2. Forêt Maléfique (arbres macabres, sapins, souches, roches, ronces)
	var foret_mal := world.get_node_or_null("ForetMalefique")
	if foret_mal != null:
		var group_radii := {
			"ArbresMacabres": TREE_CLEAR_RADIUS,
			"SapinsCorrompus": TREE_CLEAR_RADIUS,
			"SouchesEtTroncs": ROCK_CLEAR_RADIUS,
			"RochesMalefiques": ROCK_CLEAR_RADIUS,
			"Ronces": SMALL_PROP_CLEAR_RADIUS,
		}
		for grp_name in group_radii.keys():
			var grp := foret_mal.get_node_or_null(grp_name)
			if grp == null:
				continue
			var rad: float = group_radii[grp_name]
			for item in grp.get_children():
				if item is Node3D and _grid.local_distance(Vector2(item.global_position.x, item.global_position.z)) < rad:
					_hide_obstacle(item)
					cleared_nodes += 1

	# 3. Végétation générale (VegetationFirstPass, ArbustesABaies, RosettesForestieres)
	var veg := world.get_node_or_null("VegetationFirstPass")
	if veg != null:
		for grp_name in ["ArbresPlaines", "ArbresMontagne", "TouffesRocheuses"]:
			var grp := veg.get_node_or_null(grp_name)
			if grp == null:
				continue
			for plant in grp.get_children():
				if plant is Node3D and _grid.local_distance(Vector2(plant.global_position.x, plant.global_position.z)) < TREE_CLEAR_RADIUS:
					_hide_obstacle(plant)
					cleared_nodes += 1
		for mm in veg.find_children("*", "MultiMeshInstance3D", true, false):
			if yield_frame.is_valid(): await yield_frame.call()
			cleared_nodes += _filter_multimesh_along_loop(mm as MultiMeshInstance3D, SMALL_PROP_CLEAR_RADIUS)

	for bush_root_name in ["ArbustesABaies", "RosettesForestieres"]:
		var broot := world.get_node_or_null(bush_root_name)
		if broot == null:
			continue
		for item in broot.find_children("*", "Node3D", true, false):
			if item.get_parent() == broot and _grid.local_distance(Vector2(item.global_position.x, item.global_position.z)) < SMALL_PROP_CLEAR_RADIUS:
				_hide_obstacle(item)
				cleared_nodes += 1

	# 4. Rochers instanciés Blender (visuels MultiMesh + formes de collision)
	var rocks := world.get_node_or_null("RochesBlender")
	if rocks != null:
		for mm in rocks.find_children("*", "MultiMeshInstance3D", true, false):
			cleared_nodes += _filter_multimesh_along_loop(mm as MultiMeshInstance3D, ROCK_CLEAR_RADIUS)
		for col in rocks.find_children("*", "CollisionShape3D", true, false):
			var cpos: Vector3 = col.global_position
			if _grid.local_distance(Vector2(cpos.x, cpos.z)) < ROCK_CLEAR_RADIUS:
				col.disabled = true
				cleared_nodes += 1

	# 5. Arbres & rochers cuits dans les tuiles de terrain (Sectors/Tile_*, WesternPlains, OasisDuNord)
	var sectors := world.get_node_or_null("Sectors")
	if sectors != null:
		for mi in sectors.find_children("*", "MeshInstance3D", true, false):
			if yield_frame.is_valid(): await yield_frame.call()
			var mesh_node := mi as MeshInstance3D
			if mesh_node == null or not mesh_node.visible:
				continue
			var cname := str(mesh_node.name)
			# Ne jamais toucher au terrain, à l'eau, à l'océan, aux bâtiments, au pont ou aux palmiers/roches de l'oasis (traités par arbre entier ci-dessous)
			if "Terrain" in cname or "Water" in cname or "Ocean" in cname or "Castle" in cname or "Chateau" in cname or "Bridge" in cname or "Pont" in cname or "Cabin" in cname or "Cabane" in cname or "House" in cname or "Maison" in cname or "Camp_" in cname or cname == "OasisPalmWood" or cname == "OasisFoliage" or cname == "OasisRocks":
				continue
			var is_tree_or_foliage := ("Tree" in cname or "Arbre" in cname or "Wood" in cname or "Canop" in cname or "Foliage" in cname or "Leaves" in cname or "Sapin" in cname or "Pine" in cname or "Palm" in cname or "Tronc" in cname)
			var is_rock := ("Rock" in cname or "Rocher" in cname or "Boulder" in cname or "Pierre" in cname)
			if is_tree_or_foliage:
				if _filter_mesh_triangles_along_loop(mesh_node, TREE_CLEAR_RADIUS):
					cleared_nodes += 1
			elif is_rock:
				if _filter_mesh_triangles_along_loop(mesh_node, ROCK_CLEAR_RADIUS):
					cleared_nodes += 1

	# 5b. Palmiers de l'Oasis du Nord : dégagement par arbre entier (tronc + couronne ensemble)
	# pour ne jamais laisser de feuilles flottantes sans tronc ni couper la cime d'un palmier intact.
	cleared_nodes += await _clear_oasis_palms_whole_trees(world, yield_frame)

	# 6. Petits arbres/rochers de l'environnement original sur le tracé près du pont
	var orig_geo := world.get_node_or_null("Original/EnvironmentArt/OriginalGeometry")
	if orig_geo != null:
		for mi in orig_geo.find_children("*", "MeshInstance3D", true, false):
			if yield_frame.is_valid(): await yield_frame.call()
			var mesh_node := mi as MeshInstance3D
			if mesh_node == null or not mesh_node.visible:
				continue
			var cname := str(mesh_node.name)
			if "Terrain" in cname or "Water" in cname or "Shrine" in cname or "Relic" in cname:
				continue
			if "Tree" in cname or "Canop" in cname or "Rock" in cname or "Boulder" in cname:
				if _filter_mesh_triangles_along_loop(mesh_node, TREE_CLEAR_RADIUS):
					cleared_nodes += 1

	world.set_meta("caravane_route_obstacles_cleared", cleared_nodes)

static func _extract_surface_islands(verts: PackedVector3Array, indices, xform: Transform3D) -> Array[Dictionary]:
	var has_idx: bool = indices != null and indices.size() > 0
	var tri_count: int = (indices.size() / 3) if has_idx else (verts.size() / 3)
	var key_to_tris: Dictionary = {}
	var tri_keys: Array = []
	var tri_verts: Array = []
	tri_keys.resize(tri_count)
	tri_verts.resize(tri_count)
	for t in range(tri_count):
		var i0: int = indices[t * 3] if has_idx else (t * 3)
		var i1: int = indices[t * 3 + 1] if has_idx else (t * 3 + 1)
		var i2: int = indices[t * 3 + 2] if has_idx else (t * 3 + 2)
		var v0 := xform * verts[i0]
		var v1 := xform * verts[i1]
		var v2 := xform * verts[i2]
		var k0 := Vector3i(roundi(v0.x * 40.0), roundi(v0.y * 40.0), roundi(v0.z * 40.0))
		var k1 := Vector3i(roundi(v1.x * 40.0), roundi(v1.y * 40.0), roundi(v1.z * 40.0))
		var k2 := Vector3i(roundi(v2.x * 40.0), roundi(v2.y * 40.0), roundi(v2.z * 40.0))
		tri_keys[t] = [k0, k1, k2]
		tri_verts[t] = [v0, v1, v2]
		for k in [k0, k1, k2]:
			if not key_to_tris.has(k):
				key_to_tris[k] = PackedInt32Array()
			key_to_tris[k].append(t)

	var visited := PackedByteArray()
	visited.resize(tri_count)
	var islands: Array[Dictionary] = []
	for start in range(tri_count):
		if visited[start] != 0:
			continue
		var stack: Array[int] = [start]
		visited[start] = 1
		var tris := PackedInt32Array()
		var min_p := Vector3(1e9, 1e9, 1e9)
		var max_p := Vector3(-1e9, -1e9, -1e9)
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			tris.append(cur)
			for v: Vector3 in tri_verts[cur]:
				min_p = min_p.min(v)
				max_p = max_p.max(v)
			for k in tri_keys[cur]:
				var nbrs: PackedInt32Array = key_to_tris[k]
				for nb in nbrs:
					if visited[nb] == 0:
						visited[nb] = 1
						stack.append(nb)

		# Compute trunk base XZ (lower 2.0m), crown top XYZ (upper 1.6m), and whether lower trunk blocks caravan
		var top_sum := Vector3.ZERO
		var top_cnt := 0
		var base_blocked := false
		for t in tris:
			for v: Vector3 in tri_verts[t]:
				if v.y >= max_p.y - 1.6:
					top_sum += v
					top_cnt += 1
				if v.y <= min_p.y + 3.8:
					if _grid.local_distance(Vector2(v.x, v.z)) < TREE_CLEAR_RADIUS:
						base_blocked = true
		var top_pos := (top_sum / float(top_cnt)) if top_cnt > 0 else Vector3(0.5 * (min_p.x + max_p.x), max_p.y, 0.5 * (min_p.z + max_p.z))
		islands.append({
			"tris": tris,
			"min": min_p,
			"max": max_p,
			"top": top_pos,
			"blocked": base_blocked,
		})
	return islands

static func _clear_oasis_palms_whole_trees(world: Node3D, yield_frame: Callable) -> int:
	var wood_node := world.get_node_or_null("Sectors/OasisDuNord/OasisPalmWood") as MeshInstance3D
	var fol_node := world.get_node_or_null("Sectors/OasisDuNord/OasisFoliage") as MeshInstance3D
	if wood_node == null and fol_node == null:
		return 0

	var all_palms: Array[Dictionary] = []  # {"top": Vector3, "blocked": bool}
	var removed_count := 0

	# 1. Process OasisPalmWood whole trunks
	if wood_node != null and wood_node.mesh != null and wood_node.visible:
		var src := wood_node.mesh
		var xform := wood_node.global_transform
		var out_mesh := ArrayMesh.new()
		var modified := false
		for s in range(src.get_surface_count()):
			var arrays := src.surface_get_arrays(s)
			if arrays.is_empty():
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx = arrays[Mesh.ARRAY_INDEX]
			var has_idx: bool = idx != null and idx.size() > 0
			var islands := _extract_surface_islands(verts, idx, xform)
			var keep_indices := PackedInt32Array()
			for isl in islands:
				all_palms.append({"top": isl.top, "blocked": isl.blocked})
				if isl.blocked:
					modified = true
					removed_count += 1
				else:
					for t: int in isl.tris:
						var i0: int = idx[t * 3] if has_idx else (t * 3)
						var i1: int = idx[t * 3 + 1] if has_idx else (t * 3 + 1)
						var i2: int = idx[t * 3 + 2] if has_idx else (t * 3 + 2)
						keep_indices.append(i0)
						keep_indices.append(i1)
						keep_indices.append(i2)
			if not keep_indices.is_empty():
				var new_arrays := arrays.duplicate()
				new_arrays[Mesh.ARRAY_INDEX] = keep_indices
				out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays)
				out_mesh.surface_set_material(out_mesh.get_surface_count() - 1, wood_node.get_active_material(s))
		if modified:
			for s in range(wood_node.get_surface_override_material_count()):
				wood_node.set_surface_override_material(s, null)
			wood_node.mesh = out_mesh
			for col in wood_node.find_children("*", "CollisionShape3D", true, false):
				if col.shape is ConcavePolygonShape3D:
					col.shape = out_mesh.create_trimesh_shape()

	# 2. First scan OasisFoliage barklight ground-standing trunks so they also register in all_palms
	var fol_trunk_keep_map: Dictionary = {}  # surface_idx -> PackedByteArray(tri_count)
	if fol_node != null and fol_node.mesh != null and fol_node.visible:
		var fsrc := fol_node.mesh
		var fxform := fol_node.global_transform
		for s in range(fsrc.get_surface_count()):
			var mat := fol_node.get_active_material(s)
			var mname := mat.resource_name.to_lower() if mat else ""
			if "barklight" in mname:
				var arrays := fsrc.surface_get_arrays(s)
				if arrays.is_empty():
					continue
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var idx = arrays[Mesh.ARRAY_INDEX]
				var has_idx: bool = idx != null and idx.size() > 0
				var tc: int = (idx.size() / 3) if has_idx else (verts.size() / 3)
				var keep_flags := PackedByteArray()
				keep_flags.resize(tc)
				var islands := _extract_surface_islands(verts, idx, fxform)
				for isl in islands:
					var h: float = isl.max.y - isl.min.y
					if isl.min.y < 10.5 and h >= 2.0:
						# Genuine ground-standing palm trunk inside OasisFoliage
						all_palms.append({"top": isl.top, "blocked": isl.blocked})
						if isl.blocked:
							removed_count += 1
						else:
							for t: int in isl.tris:
								keep_flags[t] = 1
					else:
						# Upper stem / crown piece: decide via nearest palm top below (mark as 2 = defer)
						for t: int in isl.tris:
							keep_flags[t] = 2
				fol_trunk_keep_map[s] = keep_flags

		# 3. Rebuild OasisFoliage: remove 100% of crowns attached to any blocked palm,
		#    keep 100% of crowns attached to every standing palm (ZERO floating leaves!).
		var fout := ArrayMesh.new()
		var fmod := false
		for s in range(fsrc.get_surface_count()):
			var arrays := fsrc.surface_get_arrays(s)
			if arrays.is_empty():
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			var idx = arrays[Mesh.ARRAY_INDEX]
			var has_idx: bool = idx != null and idx.size() > 0
			var tc: int = (idx.size() / 3) if has_idx else (verts.size() / 3)
			var keep_indices := PackedInt32Array()
			var has_flags := fol_trunk_keep_map.has(s)
			var flags: PackedByteArray = fol_trunk_keep_map[s] if has_flags else PackedByteArray()

			for t in range(tc):
				if t % 2048 == 0 and yield_frame.is_valid(): await yield_frame.call()
				var i0: int = idx[t * 3] if has_idx else (t * 3)
				var i1: int = idx[t * 3 + 1] if has_idx else (t * 3 + 1)
				var i2: int = idx[t * 3 + 2] if has_idx else (t * 3 + 2)
				var keep := true
				if has_flags and flags[t] != 2:
					keep = (flags[t] == 1)
				else:
					var w0 := fxform * verts[i0]
					var w1 := fxform * verts[i1]
					var w2 := fxform * verts[i2]
					var c := (w0 + w1 + w2) / 3.0
					# Match every palm crown/frond/stem to its nearest palm trunk top
					var best_d := 1e9
					var best_blocked := false
					for palm in all_palms:
						var d := c.distance_to(palm.top)
						if d < best_d:
							best_d = d
							best_blocked = palm.blocked
					if c.y >= 9.0 or best_d < 7.0:
						keep = not best_blocked
					else:
						# Low ground reeds/shrubs far from palm crowns: keep clear of caravan wheels
						keep = _grid.local_distance(Vector2(c.x, c.z)) >= SMALL_PROP_CLEAR_RADIUS

				if keep:
					keep_indices.append(i0)
					keep_indices.append(i1)
					keep_indices.append(i2)
				else:
					fmod = true

			if not keep_indices.is_empty():
				var new_arrays := arrays.duplicate()
				new_arrays[Mesh.ARRAY_INDEX] = keep_indices
				fout.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays)
				fout.surface_set_material(fout.get_surface_count() - 1, fol_node.get_active_material(s))

		if fmod:
			for s in range(fol_node.get_surface_override_material_count()):
				fol_node.set_surface_override_material(s, null)
			fol_node.mesh = fout
			for col in fol_node.find_children("*", "CollisionShape3D", true, false):
				if col.shape is ConcavePolygonShape3D:
					col.shape = fout.create_trimesh_shape()

	world.set_meta("oasis_palms_total", all_palms.size())
	world.set_meta("oasis_palms_removed_whole", removed_count)
	return removed_count
