@tool
extends RefCounted
## Visual meshes baked against the cleared, grounded world. Keep all original
## transforms and collision shapes, including the narrow tips along the stream.
const DIRECTORY := "res://assets/environment/bark/wood/"
const PAINT := "res://assets/environment/bark/painted/"
const BARK := preload("res://shaders/painted_bark.gdshader")
const AVERAGES := {
	"oak": Vector3(0.628, 0.315, 0.198),
	"palm": Vector3(0.838, 0.536, 0.283),
	"fir": Vector3(0.572, 0.251, 0.204),
}

static func _material(kind: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BARK
	mat.resource_name = "Écorce peinte · " + kind
	mat.set_shader_parameter("mean_color", AVERAGES[kind])
	var name := "grove" if kind == "oak" else kind
	for prefix: String in ["", "old_"]:
		var file := PAINT + ("ancient" if prefix == "old_" else name)
		mat.set_shader_parameter(prefix + "pigment", load(file + "_albedo.png"))
		mat.set_shader_parameter(prefix + "ridges", load(file + "_normal.png"))
		mat.set_shader_parameter(prefix + "wear", load(file + "_roughness.png"))
	return mat

static func apply(world: Node) -> void:
	var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "wood.json"))
	var materials := {}
	for item in entries:
		var node := world.get_node_or_null(NodePath(item.path)) as MeshInstance3D
		if not node or not node.is_visible_in_tree() or not node.mesh: continue
		var source := node.mesh
		var path: String = DIRECTORY + item.file + ".res"
		if source.resource_path == path or source.get_meta("wood_source", "") == path: continue
		# Fall back to the cleared mesh if the sector's triangle count changes.
		var matches := source.get_surface_count() == int(item.count)
		for i in item.indices.size():
			if not matches or source.surface_get_array_index_len(i) != int(item.indices[i]):
				matches = false
				break
		if not matches:
			push_warning("Rebake tree wood for " + item.path)
			continue
		var wood := load(path) as ArrayMesh
		if not wood: continue
		if item.kind == "palm":
			# The original pale rings shared a mesh with the fronds. The new
			# palm has its own ridges, so drop only the old ring surface.
			var crown := node.get_node_or_null("../OasisFoliage") as MeshInstance3D
			if not crown or not _remove_collars(crown):
				push_warning("Check the palm collars in " + item.path)
				continue
		if item.indices.size() < source.get_surface_count():
			# The central brook also contains the cut end of the fallen log.
			wood = wood.duplicate()
			wood.set_meta("wood_source", path)
			for i in range(item.indices.size(), source.get_surface_count()):
				wood.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(i))
				wood.surface_set_material(wood.get_surface_count()-1, node.get_active_material(i))
		if not materials.has(item.kind):
			materials[item.kind] = _material(item.kind)
		for i in node.get_surface_override_material_count():
			node.set_surface_override_material(i, null)
		node.mesh = wood
		node.set_surface_override_material(0, materials[item.kind])

static func _remove_collars(crown: MeshInstance3D) -> bool:
	var src := crown.mesh as ArrayMesh
	if not src or src.get_surface_count() != 4: return false
	if not "barklight" in crown.get_active_material(0).resource_name.to_lower(): return false
	var copy := src.duplicate() as ArrayMesh
	for i in src.get_surface_count():
		copy.surface_set_material(i, crown.get_active_material(i))
		crown.set_surface_override_material(i, null)
	copy.surface_remove(0)
	crown.mesh = copy
	return true
