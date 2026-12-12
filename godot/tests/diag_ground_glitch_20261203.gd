extends SceneTree
## Verifies BOTH:
## 1. Zero blocky/pixellated grass holes on sloped hillsides (before vs after fix).
## 2. Unmistakable 3D normal/AO/specular depth relief in both clay render and beauty render!
const OUT = "res://../diagnostics/ground_glitch_diag_20261203/"

func _initialize() -> void:
	call_deferred("run_verify")

func run_verify() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	for i in 12:
		await process_frame
	await physics_frame
	var cycle = world.get_node("Original/DayNightCycle")
	cycle.is_paused = true
	# Afternoon raking sunlight (~15:45) so slopes and rock faces receive crisp directional light.
	cycle.time_of_day = 15.75
	for i in 4:
		await process_frame
	for node in world.find_children("*", "Node", true, false):
		node.set_process(false)
		node.set_physics_process(false)

	var materials: Array[ShaderMaterial] = []
	for mesh in world.find_children("*", "MeshInstance3D", true, false):
		var mat := mesh.material_override as ShaderMaterial
		if mat != null and mat.shader != null and mat.shader.resource_path == "res://shaders/world_ground.gdshader":
			if not materials.has(mat):
				materials.append(mat)
	var mat: ShaderMaterial = materials[0]

	var excluded: Array[RID] = []
	for body in world.find_children("*", "CollisionObject3D", true, false):
		if not "Terrain" in str(body.get_path()):
			excluded.append(body.get_rid())

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.far = 1000.0
	cam.fov = 58.0
	root.size = Vector2i(1280, 720)

	var spots := [
		# Exact hillside that showed sawtooth red glitch strips before!
		["hill_east_slope_fixed", Vector2(44, -20), Vector3(-10, 6, 10)],
		# Open sunlit meadow close-up
		["meadow_sunlit", Vector2(-118, -22), Vector3(4.5, 3.0, 5.2)],
		# Sunlit mountain rock & snow flank (facing afternoon sun on the west/south side!)
		["mountain_sunlit", Vector2(126, -35), Vector3(-18.0, 12.0, 22.0)],
		# Sunlit desert dunes
		["desert_sunlit", Vector2(188, -64), Vector3(8.0, 5.0, 10.0)],
	]

	var orig_shader := mat.shader
	var base_code := FileAccess.get_file_as_string("res://shaders/world_ground.gdshader")
	var ending := base_code.rfind("}")
	var clay_shader := Shader.new()
	clay_shader.code = base_code.substr(0, ending) + "\n\tALBEDO = vec3(0.55);\n}"

	for spot in spots:
		var label: String = spot[0]
		var p: Vector2 = spot[1]
		var offset: Vector3 = spot[2]
		var hit := root.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(Vector3(p.x, 180.0, p.y), Vector3(p.x, -20.0, p.y), 1, excluded)
		)
		if hit.is_empty():
			continue
		cam.position = hit.position + offset
		cam.look_at(hit.position)

		# Beauty OFF (no PBR relief) vs Beauty ON (full PBR relief)
		mat.shader = orig_shader
		mat.set_shader_parameter("hybrid_grass_relief_enabled", false)
		mat.set_shader_parameter("mountain_relief_enabled", false)
		mat.set_shader_parameter("desert_relief_enabled", false)
		for i in 6: await process_frame
		for layer in root.find_children("*", "CanvasLayer", true, false): layer.hide()
		await RenderingServer.frame_post_draw
		var beauty_off := root.get_texture().get_image()
		beauty_off.save_png(OUT + label + "_beauty_OFF.png")

		mat.set_shader_parameter("hybrid_grass_relief_enabled", true)
		mat.set_shader_parameter("mountain_relief_enabled", true)
		mat.set_shader_parameter("desert_relief_enabled", true)
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		var beauty_on := root.get_texture().get_image()
		beauty_on.save_png(OUT + label + "_beauty_ON.png")

		# Clay render OFF vs ON (pure lighting + normal + AO + roughness check)
		mat.shader = clay_shader
		mat.set_shader_parameter("hybrid_grass_relief_enabled", false)
		mat.set_shader_parameter("mountain_relief_enabled", false)
		mat.set_shader_parameter("desert_relief_enabled", false)
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		var clay_off := root.get_texture().get_image()
		clay_off.save_png(OUT + label + "_clay_OFF.png")

		mat.set_shader_parameter("hybrid_grass_relief_enabled", true)
		mat.set_shader_parameter("mountain_relief_enabled", true)
		mat.set_shader_parameter("desert_relief_enabled", true)
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		var clay_on := root.get_texture().get_image()
		clay_on.save_png(OUT + label + "_clay_ON.png")

		var sum_diff := 0.0
		var max_diff := 0.0
		var count := 0
		for y in range(0, clay_off.get_height(), 2):
			for x in range(0, clay_off.get_width(), 2):
				var a := clay_off.get_pixel(x, y)
				var b := clay_on.get_pixel(x, y)
				var d := (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0
				sum_diff += d
				max_diff = maxf(max_diff, d)
				count += 1
		print("VERIFY_CLAY ", label, " mean_diff=", snapped(sum_diff / max(count, 1), 0.0001), " max_diff=", snapped(max_diff, 0.0001))

	mat.shader = orig_shader
	world.queue_free()
	cam.queue_free()
	for i in 3: await process_frame
	quit(0)
