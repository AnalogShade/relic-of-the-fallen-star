extends SceneTree
## Captures sunlit before/after previews of the ground PBR relief & desert textures
## in the real open_world scene, and verifies zero shader/binding errors.
const OUT = "res://../diagnostics/ground_relief_20261203/"

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	for i in 12:
		await process_frame
	await physics_frame
	var cycle = world.get_node("Original/DayNightCycle")
	cycle.is_paused = true
	# Afternoon raking sunlight (~15:30) highlights normal maps and surface depth cleanly.
	cycle.time_of_day = 15.5
	for i in 4:
		await process_frame
	for node in world.find_children("*", "Node", true, false):
		node.set_process(false)
		node.set_physics_process(false)

	var materials: Array[ShaderMaterial] = []
	for mesh in world.find_children("*", "MeshInstance3D", true, false):
		var mat := mesh.material_override as ShaderMaterial
		if mat != null and mat.shader != null and mat.shader.resource_path in [
			"res://shaders/world_ground.gdshader",
			"res://shaders/ground.gdshader"
		]:
			if not materials.has(mat):
				materials.append(mat)

	print("GROUND_RELIEF_BINDINGS materials=", materials.size())
	for mat in materials:
		if not mat.get_shader_parameter("hybrid_grass_relief_enabled"):
			push_error("Missing hybrid_grass_relief_enabled")
			quit(1)
			return
		if mat.shader.resource_path == "res://shaders/world_ground.gdshader":
			if not mat.get_shader_parameter("mountain_relief_enabled"):
				push_error("Missing mountain_relief_enabled")
				quit(1)
				return
			if not mat.get_shader_parameter("desert_textures_enabled") or not mat.get_shader_parameter("desert_relief_enabled"):
				push_error("Missing desert textures or relief")
				quit(1)
				return

	var excluded: Array[RID] = []
	for body in world.find_children("*", "CollisionObject3D", true, false):
		if not "Terrain" in str(body.get_path()):
			excluded.append(body.get_rid())

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.far = 1200.0
	cam.fov = 58.0
	root.size = Vector2i(1280, 720)

	var views := [
		["meadow_close", Vector2(-118, -22), Vector3(4.0, 2.8, 4.8)],
		["mountain_rock_close", Vector2(108, -56), Vector3(-11.0, 6.5, 12.0)],
		["mountain_snow_summit", Vector2(126, -35), Vector3(-22.0, 15.0, 28.0)],
		["desert_dunes_close", Vector2(188, -64), Vector3(8.0, 5.0, 10.0)],
		["desert_slope_mesa", Vector2(165, -92), Vector3(-14.0, 9.0, 16.0)],
		["desert_oasis_edge", Vector2(22, -196), Vector3(14.0, 10.0, 16.0)],
	]

	for view in views:
		var label: String = view[0]
		var p: Vector2 = view[1]
		var offset: Vector3 = view[2]
		var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, 180.0, p.y), Vector3(p.x, -20.0, p.y), 1, excluded)
		var hit := root.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			push_error("No terrain hit at " + label)
			continue
		cam.position = hit.position + offset
		cam.look_at(hit.position)

		# Mode 0: BEFORE (old state: grass/mountain albedo without new relief, old procedural desert)
		for mat in materials:
			mat.set_shader_parameter("hybrid_grass_relief_enabled", false)
			mat.set_shader_parameter("mountain_relief_enabled", false)
			mat.set_shader_parameter("desert_textures_enabled", false)
			mat.set_shader_parameter("desert_relief_enabled", false)
		for i in 8:
			await process_frame
		for layer in root.find_children("*", "CanvasLayer", true, false):
			layer.hide()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + label + "_before.png")

		# Mode 1: AFTER (full derived PBR normal/AO/roughness relief + new desert textures & relief)
		for mat in materials:
			mat.set_shader_parameter("hybrid_grass_relief_enabled", true)
			mat.set_shader_parameter("mountain_relief_enabled", true)
			mat.set_shader_parameter("desert_textures_enabled", true)
			mat.set_shader_parameter("desert_relief_enabled", true)
		for i in 8:
			await process_frame
		for layer in root.find_children("*", "CanvasLayer", true, false):
			layer.hide()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + label + "_after.png")
		print("GROUND_RELIEF_VIEW ", label, " hit=", hit.position)

	print("GROUND_RELIEF_PREVIEWS_DONE")
	materials.clear()
	world.queue_free()
	cam.queue_free()
	for i in 3:
		await process_frame
	quit(0)
