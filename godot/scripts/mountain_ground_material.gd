@tool
extends RefCounted
## Project-local generated mountain textures and derived PBR relief maps.
const RELIEF_ARRAY = preload("res://scripts/ground_relief_array.gd")
const GRANITE = preload("res://assets/environment/mountain_ground/granite_v1.png")
const SCHIST = preload("res://assets/environment/mountain_ground/schist_v1.png")
const SNOW = preload("res://assets/environment/mountain_ground/snow_v1.png")
const GRANITE_RELIEF = preload("res://assets/environment/mountain_ground/derived/granite_v1_relief.png")
const SCHIST_RELIEF = preload("res://assets/environment/mountain_ground/derived/schist_v1_relief.png")
const SNOW_RELIEF = preload("res://assets/environment/mountain_ground/derived/snow_v1_relief.png")

static func configure(material: ShaderMaterial) -> void:
	material.set_shader_parameter("mountain_granite", GRANITE)
	material.set_shader_parameter("mountain_schist", SCHIST)
	material.set_shader_parameter("mountain_snow", SNOW)
	material.set_shader_parameter("mountain_textures_enabled", true)
	var relief := RELIEF_ARRAY.get_rgba_array("mountain_relief", [GRANITE_RELIEF, SCHIST_RELIEF, SNOW_RELIEF])
	if relief != null:
		material.set_shader_parameter("mountain_relief", relief)
		material.set_shader_parameter("mountain_relief_enabled", true)
