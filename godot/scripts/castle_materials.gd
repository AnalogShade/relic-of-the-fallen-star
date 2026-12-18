@tool
extends RefCounted
## Local overrides for the castle export, including the replacement pine-free mesh.

const LIMESTONE := preload("res://shaders/castle_limestone.gdshader")
const OAK := preload("res://shaders/castle_bridge.gdshader")
const OAK_PATH := "res://assets/environment/fermette/farmhouse_exterior_cabin_door_oak_wood_"


static func _stone(tint: Color, projected := false, ground := 11.95) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = LIMESTONE
	material.set_shader_parameter("stone", preload("res://assets/environment/castle/limestone_albedo.png"))
	material.set_shader_parameter("relief", preload("res://assets/environment/castle/limestone_normal.png"))
	material.set_shader_parameter("surface", preload("res://assets/environment/castle/limestone_roughness.png"))
	material.set_shader_parameter("project_stone", projected)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("ground_level", ground)
	return material


static func _oak() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = OAK
	material.set_shader_parameter("oak", preload(OAK_PATH + "albedo.png"))
	material.set_shader_parameter("relief", preload(OAK_PATH + "normal.png"))
	material.set_shader_parameter("roughness_map", preload(OAK_PATH + "roughness.png"))
	return material


static func _trim(gate_trim: bool, fabric := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/castle_trim.gdshader")
	material.set_shader_parameter("weather", preload("res://assets/environment/castle/limestone_roughness.png"))
	material.set_shader_parameter("gate_trim", gate_trim)
	material.set_shader_parameter("fabric", fabric)
	return material


static func apply(world: Node) -> void:
	var castle := world.get_node_or_null("Sectors/WesternPlains/ChateauDesPlaines")
	if castle == null:
		return
	var oak := _oak()
	var materials := {
		"Château • Laiton vieilli": _trim(false),
		"Château • Laiton vieilli.001": _trim(true),
		"Château • Bannière bleu pétrole.001": _trim(true, true),
		"UV • Calcaire_appareil": _stone(Color.WHITE),
		"UV • Soubassement_pierre": _stone(Color(0.77, 0.81, 0.85)),
		"Château • Calcaire clair": _stone(Color(1.04, 1.02, 0.99), true),
		"Château • Pierre patinée": _stone(Color(0.8, 0.85, 0.9), true, 10.9),
		"Château • Planches du pont": oak,
		"Château • Chêne sombre": oak,
	}
	for node in castle.get_children():
		if not node is MeshInstance3D or node.mesh == null or node.material_override != null:
			continue
		for i in node.mesh.get_surface_count():
			var source: Material = node.mesh.surface_get_material(i)
			if source != null and materials.has(source.resource_name):
				node.set_surface_override_material(i, materials[source.resource_name])
