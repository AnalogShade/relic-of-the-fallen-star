@tool
extends RefCounted
## Replaces the temporary low-poly boulders at the mountain river source
## (Water_Oasis_Source) and its northern desert twin (Water_Oasis_Exutoire)
## with layered sculpted Blender rock formations harmonized to terrain & water.
## Source GLBs remain completely intact.

const ROCK_LIBRARY := preload("res://assets/environment/rocks_blender/roches_bibliotheque.glb")
const OUTCROP_SHADER := preload("res://shaders/spring_outcrop_rock.gdshader")

const PIERRE_ALBEDO := preload("res://assets/environment/rocks_blender/roches_bibliotheque_Roche_Pierre_Materiau_1.png")
const PIERRE_ROUGH := preload("res://assets/environment/rocks_blender/roches_bibliotheque_Roche_Pierre_Materiau_2.png")
const PIERRE_NORMAL := preload("res://assets/environment/rocks_blender/roches_bibliotheque_Roche_Pierre_Materiau.png")

const MOUSSUE_ALBEDO := preload("res://assets/environment/rocks_blender/roches_bibliotheque_Roche_Moussue_Materiau_4.png")
const MOUSSUE_ROUGH := preload("res://assets/environment/rocks_blender/roches_bibliotheque_Roche_Moussue_Materiau_5.png")
const MOUSSUE_NORMAL := preload("res://assets/environment/rocks_blender/roches_bibliotheque_Roche_Moussue_Materiau.png")

const MOUNTAIN_GRANITE := preload("res://assets/environment/mountain_ground/granite_v1.png")
const MOUNTAIN_GRANITE_RELIEF := preload("res://assets/environment/mountain_ground/derived/granite_v1_relief.png")
const MOUNTAIN_SCHIST := preload("res://assets/environment/mountain_ground/schist_v1.png")
const MOUNTAIN_SCHIST_RELIEF := preload("res://assets/environment/mountain_ground/derived/schist_v1_relief.png")

const DESERT_ROCK := preload("res://assets/environment/desert_ground/desert_rock_v1.png")
const DESERT_ROCK_RELIEF := preload("res://assets/environment/desert_ground/derived/desert_rock_v1_relief.png")

const NODE_NAME := "SourceRiviereRoches"

# Placement format: [mesh_name, pos, rot_deg, scale, mat_key, has_collision]
# mat_key: "granite", "schist", "mossy_bank", "wet_cobble", "desert"
const SOUTH_SOURCE_ROCKS: Array = [
	# --- 1. Upper Mountain Slope Outcrops (visually bridges outcrop into grey mountain Z=-115.5..-111.5) ---
	["Roche_Dalle_Etagee_Grande_01", Vector3(6.6, 2.75, -112.8), Vector3(28.0, 174.0, 4.0), Vector3(1.95, 2.00, 1.65), "schist", true],
	["Roche_Dalle_Fissuree_Grande_01", Vector3(4.3, 3.85, -114.2), Vector3(32.0, 22.0, 12.0), Vector3(1.55, 1.45, 1.45), "granite", false],
	["Roche_Bloc_Arrondi_Grand_01", Vector3(8.6, 3.65, -113.9), Vector3(30.0, -54.0, -10.0), Vector3(1.40, 1.40, 1.35), "granite", false],
	["Roche_Moussue_Dalle_Bosselee_Grande_01", Vector3(6.3, 4.65, -115.0), Vector3(34.0, 118.0, 2.0), Vector3(1.35, 1.25, 1.30), "mossy_bank", false],

	# --- 2. Core Mountain Bedrock Anchor (embeds solidly into hillside Z=-112..-109.5) ---
	["Roche_Bloc_Massif_Grand_01", Vector3(6.4, 1.50, -111.5), Vector3(16.0, 12.0, -4.0), Vector3(1.85, 1.55, 1.55), "granite", true],
	["Roche_Dalle_Fissuree_Grande_01", Vector3(2.8, 1.60, -111.2), Vector3(22.0, 28.0, 14.0), Vector3(1.65, 1.85, 1.50), "schist", true],
	["Roche_Bloc_Massif_Grand_01", Vector3(10.2, 1.65, -111.1), Vector3(18.0, -42.0, -12.0), Vector3(1.55, 1.45, 1.45), "granite", true],
	["Roche_Moussue_Bloc_Massif_Grand_01", Vector3(0.1, 1.25, -109.9), Vector3(14.0, 62.0, 18.0), Vector3(1.30, 1.30, 1.25), "mossy_bank", true],
	["Roche_Moussue_Dalle_Bosselee_Grande_01", Vector3(12.6, 1.15, -109.6), Vector3(18.0, -28.0, -24.0), Vector3(1.32, 1.35, 1.25), "mossy_bank", true],
	["Roche_Moussue_Bloc_Arrondi_Moyen_01", Vector3(11.9, 0.78, -108.4), Vector3(12.0, 42.0, -18.0), Vector3(1.25, 1.10, 1.15), "mossy_bank", true],

	# --- 3. Spring Arch Pillars & Inner Cavern Cheeks (frames dark emergence Z=-109.5..-106.5) ---
	["Roche_Bloc_Massif_Grand_01", Vector3(2.50, -0.55, -107.6), Vector3(8.0, 34.0, 6.0), Vector3(1.38, 1.62, 1.45), "granite", true],
	["Roche_Bloc_Pointu_Moyen_01", Vector3(3.65, -0.45, -108.7), Vector3(6.0, -24.0, -8.0), Vector3(1.32, 1.70, 1.38), "schist", true],
	["Roche_Bloc_Massif_Grand_01", Vector3(10.45, -0.55, -107.4), Vector3(7.0, 148.0, -5.0), Vector3(1.45, 1.68, 1.48), "granite", true],
	["Roche_Bloc_Anguleux_Moyen_01", Vector3(9.15, -0.45, -108.7), Vector3(8.0, 112.0, 10.0), Vector3(1.55, 2.05, 1.45), "schist", true],
	# Low wet inner-mouth boulders breaking the straight water-to-shadow seam
	["Roche_Bloc_Anguleux_Petit_01", Vector3(4.35, -0.42, -107.2), Vector3(4.0, 48.0, -6.0), Vector3(1.15, 0.92, 1.15), "schist", false],
	["Roche_Bloc_Anguleux_Petit_01", Vector3(8.55, -0.42, -107.1), Vector3(3.0, -115.0, 5.0), Vector3(1.15, 0.95, 1.15), "schist", false],

	# --- 4. Natural Layered Arch Capstone / Overhanging Slabs (bridges over water mouth) ---
	["Roche_Dalle_Fissuree_Grande_01", Vector3(5.05, 1.22, -108.2), Vector3(15.0, 18.0, -10.0), Vector3(1.32, 1.35, 1.40), "granite", true],
	["Roche_Moussue_Dalle_Echancree_Grande_01", Vector3(7.95, 1.30, -108.4), Vector3(16.0, -15.0, 9.0), Vector3(1.35, 1.55, 1.42), "mossy_bank", true],
	["Roche_Moussue_Bloc_Massif_Grand_01", Vector3(6.45, 1.52, -109.4), Vector3(18.0, 165.0, -2.0), Vector3(1.35, 1.15, 1.28), "mossy_bank", true],
	["Roche_Dalle_Irreguliere_Moyenne_01", Vector3(6.40, 1.14, -107.5), Vector3(13.0, 95.0, 4.0), Vector3(1.40, 1.12, 1.15), "schist", false],
	["Roche_Bloc_Arrondi_Grand_01", Vector3(4.15, 1.70, -109.7), Vector3(18.0, 52.0, 10.0), Vector3(1.12, 1.25, 1.08), "granite", true],
	["Roche_Bloc_Arrondi_Grand_01", Vector3(8.85, 1.76, -109.6), Vector3(16.0, -68.0, -8.0), Vector3(1.14, 1.28, 1.08), "granite", true],

	# --- 5. Left Bank Stepped Transition (merges cleanly into grassy slope & cobbles) ---
	["Roche_Moussue_Bloc_Allonge_Grand_01", Vector3(0.95, 0.22, -106.5), Vector3(6.0, 48.0, 12.0), Vector3(1.18, 1.08, 1.12), "mossy_bank", true],
	["Roche_Moussue_Dalle_Ovale_Moyenne_01", Vector3(1.65, -0.08, -105.0), Vector3(4.0, 115.0, 8.0), Vector3(1.10, 0.95, 1.05), "mossy_bank", true],
	["Roche_Moussue_Bloc_Arrondi_Moyen_01", Vector3(-0.35, 0.72, -107.8), Vector3(8.0, 18.0, 15.0), Vector3(1.15, 1.02, 1.10), "mossy_bank", true],
	["Roche_Bloc_Anguleux_Petit_01", Vector3(2.85, -0.35, -106.1), Vector3(3.0, -35.0, 6.0), Vector3(1.15, 1.10, 1.10), "wet_cobble", false],

	# --- 6. Right Bank Stepped Transition (interlocks cleanly, clear of dirt pass trail) ---
	["Roche_Moussue_Bloc_Allonge_Grand_01", Vector3(11.95, 0.22, -106.4), Vector3(5.0, -36.0, -12.0), Vector3(1.15, 1.10, 1.15), "mossy_bank", true],
	["Roche_Moussue_Bloc_Oblong_Moyen_01", Vector3(11.15, 0.00, -104.8), Vector3(4.0, 74.0, -10.0), Vector3(1.18, 1.00, 1.12), "mossy_bank", true],
	["Roche_Moussue_Dalle_Bosselee_Grande_01", Vector3(13.25, 0.92, -107.4), Vector3(10.0, 152.0, -18.0), Vector3(1.00, 0.90, 1.00), "mossy_bank", true],
	["Roche_Moussue_Bloc_Pointu_Moyen_01", Vector3(10.55, -0.28, -105.8), Vector3(2.0, 22.0, -8.0), Vector3(1.10, 1.02, 1.05), "wet_cobble", false],

	# --- 7. Waterline & Shallow Stream Cobble Accents (ties outcrop into riverbed) ---
	["Roche_Moussue_Amas_Galets_Allonge_Moyen_01", Vector3(2.95, -0.30, -104.5), Vector3(0.0, 78.0, 4.0), Vector3(0.95, 0.85, 0.95), "wet_cobble", false],
	["Roche_Moussue_Amas_Galets_Allonge_Moyen_01", Vector3(10.25, -0.30, -103.8), Vector3(0.0, -82.0, -4.0), Vector3(0.95, 0.85, 0.95), "wet_cobble", false],
	["Roche_Galet_Allonge_Petit_01", Vector3(3.60, -0.34, -106.2), Vector3(0.0, 32.0, 0.0), Vector3(1.25, 0.95, 1.15), "wet_cobble", false],
	["Roche_Galet_Double_Petit_01", Vector3(9.35, -0.34, -105.9), Vector3(0.0, -45.0, 0.0), Vector3(1.20, 0.95, 1.20), "wet_cobble", false],
	["Roche_Moussue_Galet_Ovale_Moyen_01", Vector3(11.10, 0.12, -102.8), Vector3(0.0, 18.0, -5.0), Vector3(0.95, 0.85, 0.90), "mossy_bank", false],
	["Roche_Moussue_Galet_Plat_Petit_01", Vector3(1.25, 0.35, -103.5), Vector3(0.0, 130.0, 6.0), Vector3(1.15, 0.90, 1.15), "mossy_bank", false],
	["Roche_Galet_Arrondi_Petit_01", Vector3(10.45, -0.25, -102.2), Vector3(0.0, 55.0, 0.0), Vector3(1.05, 0.85, 1.05), "wet_cobble", false],
	["Roche_Galet_Anguleux_Petit_01", Vector3(3.15, -0.30, -103.0), Vector3(0.0, -20.0, 0.0), Vector3(1.05, 0.85, 1.05), "wet_cobble", false],
]

# North Oasis Exutoire (framed directly over the water-dune entry Z=-187.5..-179.5)
const NORTH_EXUTOIRE_ROCKS: Array = [
	# Back & upper sandstone ridge anchored into dune/mountain flank
	["Roche_Bloc_Massif_Grand_01", Vector3(7.4, 5.55, -181.2), Vector3(-12.0, 165.0, 4.0), Vector3(1.90, 1.55, 1.60), "desert", true],
	["Roche_Dalle_Fissuree_Grande_01", Vector3(4.0, 5.65, -182.2), Vector3(-14.0, 32.0, -10.0), Vector3(1.55, 1.65, 1.45), "desert", true],
	["Roche_Bloc_Massif_Grand_01", Vector3(10.9, 5.75, -182.4), Vector3(-12.0, -48.0, 10.0), Vector3(1.55, 1.55, 1.45), "desert", true],
	["Roche_Dalle_Etagee_Grande_01", Vector3(7.3, 6.75, -179.8), Vector3(-18.0, 12.0, -4.0), Vector3(1.85, 1.80, 1.55), "desert", true],
	# Left & right sandstone pillars framing the stream entry right over the water cut
	["Roche_Bloc_Massif_Grand_01", Vector3(3.85, 4.80, -185.0), Vector3(-6.0, 74.0, -6.0), Vector3(1.38, 1.55, 1.42), "desert", true],
	["Roche_Bloc_Massif_Grand_01", Vector3(10.95, 4.85, -185.2), Vector3(-6.0, -118.0, 6.0), Vector3(1.42, 1.60, 1.42), "desert", true],
	# Overhanging sandstone lintels spanning the water mouth
	["Roche_Dalle_Fissuree_Grande_01", Vector3(5.90, 6.25, -184.0), Vector3(-10.0, 14.0, 8.0), Vector3(1.35, 1.28, 1.40), "desert", true],
	["Roche_Dalle_Etagee_Grande_01", Vector3(8.85, 6.30, -184.1), Vector3(-10.0, -28.0, -7.0), Vector3(1.38, 1.40, 1.40), "desert", true],
	["Roche_Dalle_Irreguliere_Moyenne_01", Vector3(7.35, 6.10, -185.0), Vector3(-8.0, 92.0, 3.0), Vector3(1.40, 1.15, 1.20), "desert", false],
	# Sandbank transition rocks stepping forward onto the dunes
	["Roche_Bloc_Arrondi_Grand_01", Vector3(2.90, 5.20, -187.0), Vector3(-4.0, 118.0, -8.0), Vector3(1.15, 1.05, 1.10), "desert", true],
	["Roche_Bloc_Arrondi_Grand_01", Vector3(11.75, 5.25, -187.2), Vector3(-5.0, -62.0, 8.0), Vector3(1.18, 1.10, 1.10), "desert", true],
	["Roche_Bloc_Anguleux_Moyen_01", Vector3(4.55, 4.95, -186.6), Vector3(0.0, 42.0, -5.0), Vector3(1.15, 1.05, 1.10), "desert", false],
	["Roche_Bloc_Pointu_Moyen_01", Vector3(10.05, 4.98, -186.8), Vector3(0.0, -134.0, 5.0), Vector3(1.08, 0.98, 1.05), "desert", false],
	["Roche_Galet_Allonge_Petit_01", Vector3(4.85, 4.95, -188.0), Vector3(0.0, 85.0, 0.0), Vector3(1.25, 0.95, 1.20), "desert", false],
	["Roche_Galet_Double_Petit_01", Vector3(9.85, 4.95, -188.1), Vector3(0.0, -72.0, 0.0), Vector3(1.20, 0.95, 1.20), "desert", false],
]


static func apply(world: Node3D) -> void:
	var oasis_rocks := world.get_node_or_null("Sectors/OasisDuNord/OasisRocks") as MeshInstance3D
	if oasis_rocks != null and not oasis_rocks.has_meta("primitive_source_rocks_removed"):
		_strip_primitive_source_boulders(oasis_rocks)
		oasis_rocks.set_meta("primitive_source_rocks_removed", true)

	if world.get_node_or_null(NODE_NAME) != null:
		return

	var meshes := _extract_library_meshes()
	if meshes.is_empty():
		push_error("StreamSourceRocks: roches_bibliotheque.glb yielded no meshes")
		return

	var materials := _create_materials()

	var root_node := Node3D.new()
	root_node.name = NODE_NAME

	var south_group := Node3D.new()
	south_group.name = "SourceMontagneSud"
	root_node.add_child(south_group)
	_populate_group(south_group, SOUTH_SOURCE_ROCKS, meshes, materials)

	var north_group := Node3D.new()
	north_group.name = "ExutoireOasisNord"
	root_node.add_child(north_group)
	_populate_group(north_group, NORTH_EXUTOIRE_ROCKS, meshes, materials)

	world.add_child(root_node)


static func _strip_primitive_source_boulders(oasis_rocks: MeshInstance3D) -> void:
	var src := oasis_rocks.mesh as ArrayMesh
	if src == null:
		return
	var filtered := ArrayMesh.new()
	var kept_surfaces := 0
	for s in range(src.get_surface_count()):
		var orig_mat := src.surface_get_material(s)
		var mat_name := orig_mat.resource_name if orig_mat != null else ""
		# Surface 0 ("Oasis • gray") contains exclusively the 5 primitive boulders at Water_Oasis_Source.
		if "gray" in mat_name.to_lower():
			continue
		var active_mat := oasis_rocks.get_surface_override_material(s)
		var arrays := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var indices = arrays[Mesh.ARRAY_INDEX]
		var has_idx: bool = indices != null and indices.size() > 0
		var tri_count: int = (indices.size() if has_idx else verts.size()) / 3

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var kept_tris := 0
		for t in tri_count:
			var i0: int = indices[t * 3] if has_idx else t * 3
			var i1: int = indices[t * 3 + 1] if has_idx else t * 3 + 1
			var i2: int = indices[t * 3 + 2] if has_idx else t * 3 + 2
			var c := (verts[i0] + verts[i1] + verts[i2]) / 3.0
			# Remove the 5 giant primitive boulders at Water_Oasis_Source (south river source)
			# and the 4 giant primitive boulders at Water_Oasis_Exutoire (north side of mountain).
			if c.x >= -2.5 and c.x <= 16.5 and c.z >= -114.0 and c.z <= -102.0:
				continue
			if c.x >= 0.5 and c.x <= 15.5 and c.z >= -187.5 and c.z <= -175.0:
				continue
			for idx in [i0, i1, i2]:
				if normals.size() == verts.size():
					st.set_normal(normals[idx])
				if uvs.size() == verts.size():
					st.set_uv(uvs[idx])
				st.add_vertex(verts[idx])
			kept_tris += 1
		if kept_tris > 0:
			st.index()
			st.commit(filtered)
			filtered.surface_set_material(kept_surfaces, orig_mat)
			if active_mat != null:
				oasis_rocks.set_surface_override_material(kept_surfaces, active_mat)
			kept_surfaces += 1

	# Clear any stale surface overrides beyond kept_surfaces.
	for extra in range(kept_surfaces, src.get_surface_count()):
		oasis_rocks.set_surface_override_material(extra, null)

	oasis_rocks.mesh = filtered
	for col: CollisionShape3D in oasis_rocks.find_children("*", "CollisionShape3D", true, false):
		col.shape = filtered.create_trimesh_shape() if kept_surfaces > 0 else null
		col.disabled = kept_surfaces == 0


static func _extract_library_meshes() -> Dictionary:
	var result := {}
	var inst := ROCK_LIBRARY.instantiate()
	if inst == null:
		return result
	for child in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh != null:
			result[str(mi.name)] = mi.mesh
	inst.free()
	return result


static func _create_materials() -> Dictionary:
	var mats := {}

	# 1. Mountain Granite (back & pillar boulders: closely matches mountain granite_v1)
	var m_granite := ShaderMaterial.new()
	m_granite.shader = OUTCROP_SHADER
	m_granite.set_shader_parameter("uv_albedo", PIERRE_ALBEDO)
	m_granite.set_shader_parameter("uv_roughness", PIERRE_ROUGH)
	m_granite.set_shader_parameter("uv_normal", PIERRE_NORMAL)
	m_granite.set_shader_parameter("detail_albedo", MOUNTAIN_GRANITE)
	m_granite.set_shader_parameter("detail_relief", MOUNTAIN_GRANITE_RELIEF)
	m_granite.set_shader_parameter("rock_tint", Color(0.66, 0.70, 0.73))
	m_granite.set_shader_parameter("triplanar_blend", 0.74)
	m_granite.set_shader_parameter("triplanar_scale", 0.24)
	m_granite.set_shader_parameter("top_moss_strength", 0.38)
	m_granite.set_shader_parameter("water_level", 0.045)
	m_granite.set_shader_parameter("wet_band_height", 0.58)
	m_granite.set_shader_parameter("wet_darken", 0.44)
	m_granite.set_shader_parameter("cavity_center", Vector3(6.4, 0.35, -109.2))
	m_granite.set_shader_parameter("cavity_radii", Vector3(3.1, 1.45, 2.3))
	m_granite.set_shader_parameter("cavity_strength", 0.86)
	mats["granite"] = m_granite

	# 2. Mountain Schist (fissured slabs & inner cheeks: slightly darker cool slate)
	var m_schist := ShaderMaterial.new()
	m_schist.shader = OUTCROP_SHADER
	m_schist.set_shader_parameter("uv_albedo", PIERRE_ALBEDO)
	m_schist.set_shader_parameter("uv_roughness", PIERRE_ROUGH)
	m_schist.set_shader_parameter("uv_normal", PIERRE_NORMAL)
	m_schist.set_shader_parameter("detail_albedo", MOUNTAIN_SCHIST)
	m_schist.set_shader_parameter("detail_relief", MOUNTAIN_SCHIST_RELIEF)
	m_schist.set_shader_parameter("rock_tint", Color(0.58, 0.62, 0.65))
	m_schist.set_shader_parameter("triplanar_blend", 0.78)
	m_schist.set_shader_parameter("triplanar_scale", 0.27)
	m_schist.set_shader_parameter("top_moss_strength", 0.30)
	m_schist.set_shader_parameter("water_level", 0.045)
	m_schist.set_shader_parameter("wet_band_height", 0.62)
	m_schist.set_shader_parameter("wet_darken", 0.42)
	m_schist.set_shader_parameter("cavity_center", Vector3(6.4, 0.35, -109.2))
	m_schist.set_shader_parameter("cavity_radii", Vector3(3.1, 1.45, 2.3))
	m_schist.set_shader_parameter("cavity_strength", 0.90)
	mats["schist"] = m_schist

	# 3. Mossy Bank Boulders (bridges mountain granite with lush grassy hillsides & nearby mossy rocks)
	var m_mossy := ShaderMaterial.new()
	m_mossy.shader = OUTCROP_SHADER
	m_mossy.set_shader_parameter("uv_albedo", MOUSSUE_ALBEDO)
	m_mossy.set_shader_parameter("uv_roughness", MOUSSUE_ROUGH)
	m_mossy.set_shader_parameter("uv_normal", MOUSSUE_NORMAL)
	m_mossy.set_shader_parameter("detail_albedo", MOUNTAIN_GRANITE)
	m_mossy.set_shader_parameter("detail_relief", MOUNTAIN_GRANITE_RELIEF)
	m_mossy.set_shader_parameter("rock_tint", Color(0.70, 0.74, 0.72))
	m_mossy.set_shader_parameter("triplanar_blend", 0.50)
	m_mossy.set_shader_parameter("triplanar_scale", 0.28)
	m_mossy.set_shader_parameter("top_moss_strength", 0.52)
	m_mossy.set_shader_parameter("water_level", 0.045)
	m_mossy.set_shader_parameter("wet_band_height", 0.55)
	m_mossy.set_shader_parameter("wet_darken", 0.46)
	m_mossy.set_shader_parameter("cavity_center", Vector3(6.4, 0.35, -109.2))
	m_mossy.set_shader_parameter("cavity_radii", Vector3(3.1, 1.45, 2.3))
	m_mossy.set_shader_parameter("cavity_strength", 0.72)
	mats["mossy_bank"] = m_mossy

	# 4. Wet River Cobbles (waterline stones matching stream_stones dark wet river stone)
	var m_cobble := ShaderMaterial.new()
	m_cobble.shader = OUTCROP_SHADER
	m_cobble.set_shader_parameter("uv_albedo", MOUSSUE_ALBEDO)
	m_cobble.set_shader_parameter("uv_roughness", MOUSSUE_ROUGH)
	m_cobble.set_shader_parameter("uv_normal", MOUSSUE_NORMAL)
	m_cobble.set_shader_parameter("detail_albedo", MOUNTAIN_SCHIST)
	m_cobble.set_shader_parameter("detail_relief", MOUNTAIN_SCHIST_RELIEF)
	m_cobble.set_shader_parameter("rock_tint", Color(0.56, 0.60, 0.62))
	m_cobble.set_shader_parameter("triplanar_blend", 0.55)
	m_cobble.set_shader_parameter("triplanar_scale", 0.36)
	m_cobble.set_shader_parameter("top_moss_strength", 0.28)
	m_cobble.set_shader_parameter("water_level", 0.045)
	m_cobble.set_shader_parameter("wet_band_height", 0.72)
	m_cobble.set_shader_parameter("wet_darken", 0.45)
	m_cobble.set_shader_parameter("wet_roughness", 0.22)
	m_cobble.set_shader_parameter("cavity_center", Vector3(6.4, 0.35, -109.2))
	m_cobble.set_shader_parameter("cavity_radii", Vector3(3.1, 1.45, 2.3))
	m_cobble.set_shader_parameter("cavity_strength", 0.60)
	mats["wet_cobble"] = m_cobble

	# 5. Desert Sandstone (for North Oasis Exutoire)
	var m_desert := ShaderMaterial.new()
	m_desert.shader = OUTCROP_SHADER
	m_desert.set_shader_parameter("uv_albedo", PIERRE_ALBEDO)
	m_desert.set_shader_parameter("uv_roughness", PIERRE_ROUGH)
	m_desert.set_shader_parameter("uv_normal", PIERRE_NORMAL)
	m_desert.set_shader_parameter("detail_albedo", DESERT_ROCK)
	m_desert.set_shader_parameter("detail_relief", DESERT_ROCK_RELIEF)
	m_desert.set_shader_parameter("rock_tint", Color(0.88, 0.74, 0.54))
	m_desert.set_shader_parameter("triplanar_blend", 0.72)
	m_desert.set_shader_parameter("triplanar_scale", 0.25)
	m_desert.set_shader_parameter("top_moss_strength", 0.0)
	m_desert.set_shader_parameter("water_level", 5.32)
	m_desert.set_shader_parameter("wet_band_height", 0.45)
	m_desert.set_shader_parameter("wet_darken", 0.52)
	m_desert.set_shader_parameter("cavity_center", Vector3(7.3, 5.55, -183.0))
	m_desert.set_shader_parameter("cavity_radii", Vector3(2.7, 1.35, 2.4))
	m_desert.set_shader_parameter("cavity_strength", 0.84)
	mats["desert"] = m_desert

	return mats


static func _populate_group(parent: Node3D, specs: Array, meshes: Dictionary, materials: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.name = "Collisions"
	parent.add_child(body)
	var shape_cache := {}

	for idx in specs.size():
		var spec: Array = specs[idx]
		var mesh_name: String = spec[0]
		var pos: Vector3 = spec[1]
		var rot_deg: Vector3 = spec[2]
		var scl: Vector3 = spec[3]
		var mat_key: String = spec[4]
		var has_col: bool = spec[5]

		var mesh: Mesh = meshes.get(mesh_name)
		if mesh == null:
			push_error("StreamSourceRocks: missing library mesh " + mesh_name)
			continue

		var mi := MeshInstance3D.new()
		mi.name = "%s_%02d" % [mesh_name, idx]
		mi.mesh = mesh
		mi.material_override = materials[mat_key]
		mi.position = pos
		mi.rotation_degrees = rot_deg
		mi.scale = scl
		parent.add_child(mi)

		if has_col:
			if not shape_cache.has(mesh_name):
				var base_hull := mesh.create_convex_shape(true, true) as ConvexPolygonShape3D
				shape_cache[mesh_name] = base_hull.points if base_hull != null else PackedVector3Array()
			var base_points: PackedVector3Array = shape_cache[mesh_name]
			if not base_points.is_empty():
				var scaled_points := PackedVector3Array()
				scaled_points.resize(base_points.size())
				for p_idx in base_points.size():
					scaled_points[p_idx] = base_points[p_idx] * scl
				var hull := ConvexPolygonShape3D.new()
				hull.points = scaled_points
				var col := CollisionShape3D.new()
				col.name = "Col_%02d" % idx
				col.shape = hull
				col.position = pos
				col.rotation_degrees = rot_deg
				body.add_child(col)
