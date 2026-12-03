@tool
extends RefCounted
## Project-local generated desert sand & arid sandstone textures with derived PBR relief maps.
const RELIEF_ARRAY = preload("res://scripts/ground_relief_array.gd")
const SAND = preload("res://assets/environment/desert_ground/desert_sand_v1.png")
const ROCK = preload("res://assets/environment/desert_ground/desert_rock_v1.png")
const SAND_RELIEF = preload("res://assets/environment/desert_ground/derived/desert_sand_v1_relief.png")
const ROCK_RELIEF = preload("res://assets/environment/desert_ground/derived/desert_rock_v1_relief.png")

static func configure(material: ShaderMaterial) -> void:
	var albedo := RELIEF_ARRAY.get_rgba_array("desert_albedo", [SAND, ROCK])
	if albedo != null:
		material.set_shader_parameter("desert_albedo", albedo)
		material.set_shader_parameter("desert_textures_enabled", true)
	var relief := RELIEF_ARRAY.get_rgba_array("desert_relief", [SAND_RELIEF, ROCK_RELIEF])
	if relief != null:
		material.set_shader_parameter("desert_relief", relief)
		material.set_shader_parameter("desert_relief_enabled", true)
