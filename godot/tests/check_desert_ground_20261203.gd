extends SceneTree
## Verifies that desert textures & derived PBR relief modify only desert pixels
## and leave forest, western grass, mountain, coast, and corrupted surfaces identical.
const OUT = "res://../diagnostics/ground_relief_20261203/"

func _initialize() -> void:
	call_deferred("check")

func capture() -> Image:
	for i in 4:
		await process_frame
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func check() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(320, 320)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(48, 48)
	mesh.mesh = plane
	root.add_child(mesh)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 48.0
	cam.current = true
	root.add_child(cam)
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string("res://shaders/world_ground.gdshader").replace(
		"shader_type spatial;",
		"shader_type spatial;\nrender_mode unshaded;"
	)
	shader.code = shader.code.replace("ALBEDO=vec3(desert_mask);", "ALBEDO=vec3(desert_mask>.001 ? 1.0 : 0.0);")
	material.shader = shader
	preload("res://scripts/hybrid_grass_material.gd").configure(material)
	preload("res://scripts/mountain_ground_material.gd").configure(material)
	preload("res://scripts/desert_ground_material.gd").configure(material)
	mesh.material_override = material

	var views := [
		["forest", Vector3(0, 0, 0)],
		["western_grass", Vector3(-130, 5, -17)],
		["mountain", Vector3(110, 28, -70)],
		["coast", Vector3(0, 0, 126)],
		["corrupted", Vector3(-215, 5, -188)],
		["desert_open", Vector3(196, 8, -60)],
		["desert_north", Vector3(-40, 8, -210)],
	]
	var failures := 0
	var total_desert_changed := 0
	var report: Array = []
	for view in views:
		mesh.position = view[1]
		cam.position = mesh.position + Vector3(0, 80, 0)
		cam.look_at(mesh.position, Vector3.FORWARD)
		material.set_shader_parameter("desert_mask_preview", 0)
		material.set_shader_parameter("desert_textures_enabled", false)
		var before := await capture()
		material.set_shader_parameter("desert_textures_enabled", true)
		var after := await capture()
		material.set_shader_parameter("desert_mask_preview", 1)
		var mask := await capture()
		var changed := 0
		var outside_changed := 0
		for y in 320:
			for x in 320:
				var diff := before.get_pixel(x, y) != after.get_pixel(x, y)
				if diff:
					changed += 1
				if mask.get_pixel(x, y).r == 0.0 and diff:
					outside_changed += 1
		if outside_changed > 0:
			failures += 1
		if view[0] in ["forest", "western_grass", "mountain", "coast", "corrupted"] and changed > 0:
			failures += 1
		if view[0] in ["desert_open", "desert_north"]:
			total_desert_changed += changed
		report.append({"view": view[0], "changed": changed, "outside_mask_changed": outside_changed})
		print("DESERT_CHECK ", report.back())
	if total_desert_changed == 0:
		failures += 1
	var file := FileAccess.open(OUT + "desert_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"failures": failures, "views": report}, "\t"))
	print("DESERT_CHECK_DONE failures=", failures)
	quit(0 if failures == 0 else 1)
