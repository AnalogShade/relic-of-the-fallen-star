@tool
extends RefCounted
## Configures the corrupted Evil Forest ground PBR texture arrays (soil + dead leaves litter)
## on the shared world ground ShaderMaterial.
const RELIEF_ARRAY = preload("res://scripts/ground_relief_array.gd")
const SOIL_ALBEDO_PATH := "res://assets/environment/vegetation_corrompue/textures/corrupt_ground_soil_albedo.png"
const LEAVES_ALBEDO_PATH := "res://assets/environment/vegetation_corrompue/textures/corrupt_leaves_litter_albedo.png"
const SOIL_RELIEF_PATH := "res://assets/environment/vegetation_corrompue/textures/corrupt_ground_soil_relief.png"
const LEAVES_RELIEF_PATH := "res://assets/environment/vegetation_corrompue/textures/corrupt_leaves_litter_relief.png"

static func configure(material: ShaderMaterial) -> void:
	var albedo := RELIEF_ARRAY.get_rgba_array("corrupted_albedo", [SOIL_ALBEDO_PATH, LEAVES_ALBEDO_PATH])
	if albedo != null:
		material.set_shader_parameter("corrupted_albedo", albedo)
		material.set_shader_parameter("corrupted_textures_enabled", true)
	var relief := RELIEF_ARRAY.get_rgba_array("corrupted_relief", [SOIL_RELIEF_PATH, LEAVES_RELIEF_PATH])
	if relief != null:
		material.set_shader_parameter("corrupted_relief", relief)
		material.set_shader_parameter("corrupted_relief_enabled", true)
