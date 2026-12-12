extends RefCounted
## Applies rich seamless PBR textures (with triplanar projection for untextured
## GLB sub-surfaces) to the cabin armchair cushion, windows, door, and fireplace
## while preserving existing flame animations and furniture wood/rug materials.

const WORLD_TEX_DIR := "res://assets/environment/world/"

static func apply(room: Node3D) -> void:
	var tex := _load_textures()
	var mats := _build_materials(tex)

	var interior := room.get_node_or_null("Architecture/Interior")
	if interior:
		_apply_to_branch(interior, mats["interior"])

	var shell := room.get_node_or_null("Architecture/Shell")
	if shell:
		_strip_exterior_shutters(shell)
		_apply_to_branch(shell, mats["shell"])

	var door := room.get_node_or_null("CabinDoorArt")
	if door:
		_apply_to_branch(door, mats["door"])


static func _tex(filename: String) -> Texture2D:
	return load(WORLD_TEX_DIR + filename) as Texture2D


static func _load_textures() -> Dictionary:
	return {
		"cushion_albedo": _tex("cabin_cushion_moss_wool_albedo.png"),
		"cushion_normal": _tex("cabin_cushion_moss_wool_normal.png"),
		"cushion_rough": _tex("cabin_cushion_moss_wool_roughness.png"),
		"stone_albedo": _tex("cabin_hearth_stone_albedo.png"),
		"stone_normal": _tex("cabin_hearth_stone_normal.png"),
		"stone_rough": _tex("cabin_hearth_stone_roughness.png"),
		"soot_albedo": _tex("cabin_hearth_soot_albedo.png"),
		"soot_normal": _tex("cabin_hearth_soot_normal.png"),
		"soot_rough": _tex("cabin_hearth_soot_roughness.png"),
		"glass_albedo": _tex("cabin_window_amber_glass_albedo.png"),
		"glass_normal": _tex("cabin_window_amber_glass_normal.png"),
		"glass_rough": _tex("cabin_window_amber_glass_roughness.png"),
		"door_albedo": _tex("cabin_door_oak_wood_albedo.png"),
		"door_normal": _tex("cabin_door_oak_wood_normal.png"),
		"door_rough": _tex("cabin_door_oak_wood_roughness.png"),
		"dark_wood_albedo": _tex("cabin_interior_Bois miel - charpente brun très sombre.png"),
		"dark_wood_normal": _tex("cabin_dark_timber_normal.png"),
		"sill_wood_albedo": _tex("cabin_window_sill_wood_albedo.png"),
		"sill_wood_normal": _tex("cabin_window_sill_wood_normal.png"),
		"plaster_albedo": _tex("cabin_shell_Enduit de chaux blanc patiné.png"),
		"plaster_normal": _tex("cabin_lime_plaster_normal.png"),
	}


static func _triplanar_mat(
	albedo: Texture2D,
	normal: Texture2D,
	rough_tex: Texture2D,
	tint: Color,
	scale: Vector3,
	offset: Vector3,
	roughness: float,
	normal_scale: float,
	sharpness: float = 5.0
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	if albedo:
		m.albedo_texture = albedo
	if normal:
		m.normal_enabled = true
		m.normal_texture = normal
		m.normal_scale = normal_scale
	m.roughness = roughness
	if rough_tex:
		m.roughness_texture = rough_tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_triplanar_sharpness = sharpness
	m.uv1_scale = scale
	m.uv1_offset = offset
	return m


static func _build_materials(t: Dictionary) -> Dictionary:
	# 1. Chair cushion — cozy moss-green woven wool twill (anisotropic filtered to prevent moiré)
	var cushion := _triplanar_mat(
		t["cushion_albedo"], t["cushion_normal"], t["cushion_rough"],
		Color(0.98, 1.0, 0.95),
		Vector3(1.15, 1.15, 1.15), Vector3.ZERO,
		0.92, 0.42, 4.0
	)

	# 2. Windows — dark aged timber frame/mullions, horizontal-grain oak sill, glowing antique amber glass
	var dark_wood := _triplanar_mat(
		t["dark_wood_albedo"], t["dark_wood_normal"], null,
		Color(1.0, 1.0, 1.0),
		Vector3(1.1, 1.1, 1.1), Vector3.ZERO,
		0.68, 0.55, 6.0
	)
	var window_sill := _triplanar_mat(
		t["sill_wood_albedo"], t["sill_wood_normal"], null,
		Color(1.06, 1.0, 0.93),
		Vector3(1.1, 1.1, 1.1), Vector3.ZERO,
		0.52, 0.48, 6.0
	)
	var amber_glass := _triplanar_mat(
		t["glass_albedo"], t["glass_normal"], t["glass_rough"],
		Color(1.0, 0.93, 0.80),
		Vector3(1.1, 1.1, 1.1), Vector3.ZERO,
		0.36, 0.45, 4.0
	)
	amber_glass.emission_enabled = true
	amber_glass.emission_texture = t["glass_albedo"]
	amber_glass.emission = Color(0.92, 0.56, 0.18)
	amber_glass.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	amber_glass.emission_energy_multiplier = 0.72

	# 3. Fireplace — chiseled warm hearth stones (4 subtle variations), charred soot firebox,
	#    warm hearth-aged lime plaster hood, hammered wrought iron, beeswax candles
	var gres_0 := _triplanar_mat(
		t["stone_albedo"], t["stone_normal"], t["stone_rough"],
		Color(0.71, 0.66, 0.59),
		Vector3(1.15, 1.15, 1.15), Vector3(0.0, 0.0, 0.0),
		0.88, 0.85, 5.0
	)
	var gres_1 := _triplanar_mat(
		t["stone_albedo"], t["stone_normal"], t["stone_rough"],
		Color(0.87, 0.82, 0.74),
		Vector3(1.15, 1.15, 1.15), Vector3(0.37, 0.19, 0.53),
		0.88, 0.85, 5.0
	)
	var gres_2 := _triplanar_mat(
		t["stone_albedo"], t["stone_normal"], t["stone_rough"],
		Color(0.98, 0.93, 0.85),
		Vector3(1.15, 1.15, 1.15), Vector3(0.61, 0.43, 0.29),
		0.88, 0.85, 5.0
	)
	var gres_3 := _triplanar_mat(
		t["stone_albedo"], t["stone_normal"], t["stone_rough"],
		Color(0.78, 0.74, 0.68),
		Vector3(1.15, 1.15, 1.15), Vector3(0.19, 0.71, 0.83),
		0.88, 0.85, 5.0
	)
	var soot := _triplanar_mat(
		t["soot_albedo"], t["soot_normal"], t["soot_rough"],
		Color(0.68, 0.64, 0.60),
		Vector3(1.25, 1.25, 1.25), Vector3.ZERO,
		0.94, 0.95, 5.0
	)
	var hearth_hood := _triplanar_mat(
		t["plaster_albedo"], t["plaster_normal"], null,
		Color(0.87, 0.81, 0.73),
		Vector3(0.95, 0.95, 0.95), Vector3.ZERO,
		0.92, 0.65, 4.0
	)
	var wrought_iron := _triplanar_mat(
		null, t["stone_normal"], null,
		Color(0.11, 0.105, 0.098),
		Vector3(4.0, 4.0, 4.0), Vector3.ZERO,
		0.44, 0.35, 5.0
	)
	wrought_iron.metallic = 0.72
	var beeswax := _triplanar_mat(
		null, t["plaster_normal"], null,
		Color(0.84, 0.65, 0.34),
		Vector3(2.5, 2.5, 2.5), Vector3.ZERO,
		0.56, 0.18, 4.0
	)

	# 4. Chimney flue above hearth hood + stone door threshold in cabin_shell.glb
	var schiste_0 := _triplanar_mat(
		t["stone_albedo"], t["stone_normal"], t["stone_rough"],
		Color(0.70, 0.68, 0.65),
		Vector3(1.15, 1.15, 1.15), Vector3(0.11, 0.27, 0.41),
		0.88, 0.80, 5.0
	)
	var schiste_1 := _triplanar_mat(
		t["stone_albedo"], t["stone_normal"], t["stone_rough"],
		Color(0.77, 0.74, 0.70),
		Vector3(1.15, 1.15, 1.15), Vector3(0.49, 0.13, 0.67),
		0.88, 0.80, 5.0
	)
	var schiste_2 := _triplanar_mat(
		t["stone_albedo"], t["stone_normal"], t["stone_rough"],
		Color(0.64, 0.62, 0.60),
		Vector3(1.15, 1.15, 1.15), Vector3(0.79, 0.59, 0.23),
		0.88, 0.80, 5.0
	)

	# 5. Door — rustic vertical weathered chestnut-oak planks, dark timber cross-braces, iron latch
	var door_oak := _triplanar_mat(
		t["door_albedo"], t["door_normal"], t["door_rough"],
		Color(1.0, 0.98, 0.95),
		Vector3(0.85, 0.65, 0.85), Vector3.ZERO,
		0.76, 0.65, 8.0
	)
	var door_iron := wrought_iron.duplicate() as StandardMaterial3D

	return {
		"interior": {
			"Fauteuil • laine vert mousse": cushion,
			"Cabane • bois ancien": dark_wood,
			"Bois de cœur": window_sill,
			"Cabane • verre ambré": amber_glass,
			"Foyer • grès 0": gres_0,
			"Foyer • grès 1": gres_1,
			"Foyer • grès 2": gres_2,
			"Foyer • grès 3": gres_3,
			"Foyer • suie": soot,
			"Cabane • torchis chaud": hearth_hood,
			"Cabane • fer forgé": wrought_iron,
			"Bougie • cire miel": beeswax,
		},
		"shell": {
			"Cabane • bois ancien": dark_wood,
			"Cabane • verre ambré": amber_glass,
			"Schiste • 0": schiste_0,
			"Schiste • 1": schiste_1,
			"Schiste • 2": schiste_2,
		},
		"door": {
			"Bois de cœur": door_oak,
			"Cabane • bois ancien": dark_wood,
			"Schiste • 1": door_iron,
		},
	}


static func _strip_exterior_shutters(shell: Node) -> void:
	# Exterior shutters in cabin_shell.glb ("Bois de cœur") sit outside the front wall,
	# except one shutter accidentally clips into the doorway recess in front of the door.
	for node in shell.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not mi or not (mi.mesh is ArrayMesh):
			continue
		var src := mi.mesh as ArrayMesh
		var has_shutter := false
		for s in range(src.get_surface_count()):
			var mat := src.surface_get_material(s)
			if mat and mat.resource_name == "Bois de cœur":
				has_shutter = true
				break
		if not has_shutter:
			continue
		var rebuilt := ArrayMesh.new()
		for s in range(src.get_surface_count()):
			var mat := src.surface_get_material(s)
			if mat and mat.resource_name == "Bois de cœur":
				continue
			var arrays := src.surface_get_arrays(s)
			var blend_arrays := src.surface_get_blend_shape_arrays(s)
			rebuilt.add_surface_from_arrays(src.surface_get_primitive_type(s), arrays, blend_arrays)
			rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, mat)
		mi.mesh = rebuilt


static func _apply_to_branch(root: Node, mat_map: Dictionary) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var current: Material = mi.get_surface_override_material(s)
			if not current:
				current = mi.mesh.surface_get_material(s)
			if not current:
				continue
			var mname := current.resource_name
			if mat_map.has(mname):
				var replacement: StandardMaterial3D = mat_map[mname]
				if replacement.resource_name.is_empty():
					replacement.resource_name = mname
				mi.set_surface_override_material(s, replacement)
