@tool
extends RefCounted
## Shared image and derived PBR relief bindings for the full world, forest, and title backdrop.
const RELIEF_ARRAY = preload("res://scripts/ground_relief_array.gd")
const MEADOW = preload("res://assets/environment/grass_ground_hybrid/meadow_clover_v1.png")
const FINE = preload("res://assets/environment/grass_ground_hybrid/meadow_fine_v1.png")
const MEADOW_RELIEF = preload("res://assets/environment/grass_ground_hybrid/derived/meadow_clover_v1_relief.png")
const FINE_RELIEF = preload("res://assets/environment/grass_ground_hybrid/derived/meadow_fine_v1_relief.png")

static func configure(material: ShaderMaterial) -> void:
	material.set_shader_parameter("hybrid_grass_a", MEADOW)
	material.set_shader_parameter("hybrid_grass_b", FINE)
	material.set_shader_parameter("hybrid_grass_enabled", true)
	var relief := RELIEF_ARRAY.get_rgba_array("hybrid_grass_relief", [MEADOW_RELIEF, FINE_RELIEF])
	if relief != null:
		material.set_shader_parameter("hybrid_grass_relief", relief)
		material.set_shader_parameter("hybrid_grass_relief_enabled", true)
