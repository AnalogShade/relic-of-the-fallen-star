@tool
extends Node3D
## Standalone art scene. Not spawned during Les battements de la terre.
func _ready() -> void:
	for part: MeshInstance3D in $Monument.find_children("*","MeshInstance3D",true,false):
		if not part.name.begins_with("Crown"):
			if part.name.begins_with("01") and not Engine.is_editor_hint():
				part.create_trimesh_collision()
			continue
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as StandardMaterial3D
			var leaves := ShaderMaterial.new()
			leaves.shader = preload("res://shaders/monument_leaves.gdshader")
			leaves.set_shader_parameter("sprigs",source.albedo_texture)
			leaves.set_shader_parameter("pale",source.resource_name.begins_with("Pale"))
			part.set_surface_override_material(i,leaves)
