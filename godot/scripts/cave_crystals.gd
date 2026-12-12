extends RefCounted
## Applies the parallax refractive gemstone crystal shader (cave_crystal.gdshader)
## to all cyan and amber crystal meshes imported from cave_depths.glb or cave_interior.glb,
## reading each crystal's own PBR Albedo, Normal, Roughness, and Emission textures.

const CRYSTAL_SHADER: Shader = preload("res://shaders/cave_crystal.gdshader")

static func apply(cave_root: Node3D) -> int:
	var arch := cave_root.get_node_or_null("Architecture")
	if arch == null:
		return 0

	var mat_cache: Dictionary = {}
	var upgraded := 0

	for node in arch.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var n := mi.name
		var is_crystal := (
			n.begins_with("06_")
			or ("Cristal" in n and "Socle" not in n)
		)
		if not is_crystal:
			continue

		var is_amber := "Ambre" in n
		for surf in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(surf) as StandardMaterial3D
			if orig == null:
				continue
			if orig.albedo_texture == null:
				continue
			var key := ("amber" if is_amber else "cyan") + "_" + str(orig.albedo_texture.get_rid().get_id())
			var smat: ShaderMaterial = mat_cache.get(key)
			if smat == null:
				smat = ShaderMaterial.new()
				smat.shader = CRYSTAL_SHADER
				smat.set_shader_parameter("albedo_tex", orig.albedo_texture)
				if orig.normal_texture != null:
					smat.set_shader_parameter("normal_tex", orig.normal_texture)
				if orig.roughness_texture != null:
					smat.set_shader_parameter("roughness_tex", orig.roughness_texture)
				if orig.emission_texture != null:
					smat.set_shader_parameter("emission_tex", orig.emission_texture)

				if is_amber:
					smat.set_shader_parameter("core_glow_color", Color(1.0, 0.56, 0.14))
					smat.set_shader_parameter("rim_refraction_color", Color(1.0, 0.78, 0.34))
					smat.set_shader_parameter("emission_strength", 0.52)
					smat.set_shader_parameter("fresnel_intensity", 0.34)
				else:
					smat.set_shader_parameter("core_glow_color", Color(0.18, 0.84, 0.94))
					smat.set_shader_parameter("rim_refraction_color", Color(0.42, 0.92, 1.0))
					smat.set_shader_parameter("emission_strength", 0.44)
					smat.set_shader_parameter("fresnel_intensity", 0.32)

				smat.set_shader_parameter("normal_strength", 1.25)
				smat.set_shader_parameter("roughness_min", 0.05)
				smat.set_shader_parameter("roughness_max", 0.62)
				smat.set_shader_parameter("parallax_depth", 0.055)
				mat_cache[key] = smat

			mi.set_surface_override_material(surf, smat)
			upgraded += 1

	return upgraded
