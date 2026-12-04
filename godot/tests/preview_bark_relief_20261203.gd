extends SceneTree
## Verifies PBR bark relief binding on all forest/castle/oasis tree trunks
## and captures before/after previews in open_world.tscn.
const OUT = "res://../diagnostics/bark_relief_20261203/"

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	for i in 12: await process_frame
	await physics_frame
	var cycle = world.get_node("Original/DayNightCycle")
	cycle.is_paused = true
	cycle.time_of_day = 15.5
	for i in 4: await process_frame
	for node in world.find_children("*", "Node", true, false):
		node.set_process(false)
		node.set_physics_process(false)

	var bark_mats: Array[ShaderMaterial] = []
	var bark_surface_count := 0
	var missed_sapins := 0
	for m: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat is ShaderMaterial:
				var sm := mat as ShaderMaterial
				if sm.shader != null and sm.shader.resource_path == "res://shaders/natural_surface_detail.gdshader" and sm.get_shader_parameter("detail_kind") == 0:
					bark_surface_count += 1
					if not bark_mats.has(sm):
						bark_mats.append(sm)
					if not sm.get_shader_parameter("bark_textures_enabled"):
						push_error("Bark material missing bark_textures_enabled: " + sm.resource_name)
						quit(1)
						return
			elif mat is StandardMaterial3D and mat.resource_name == "Sapin_Ecorce":
				missed_sapins += 1

	print("BARK_AUDIT surfaces=", bark_surface_count, " unique_materials=", bark_mats.size(), " missed_sapins=", missed_sapins)
	if bark_surface_count == 0 or missed_sapins > 0:
		push_error("Bark audit failed")
		quit(1)
		return

	var excluded: Array[RID] = []
	for body in world.find_children("*", "CollisionObject3D", true, false):
		if not "Terrain" in str(body.get_path()):
			excluded.append(body.get_rid())

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.far = 1000.0
	cam.fov = 56.0
	root.size = Vector2i(1280, 720)

	# 3 great angles: forest trunks near clearing, close-up trunk near castle, and pine trunks near castle
	var views := [
		["forest_trunks", Vector2(-14, -18), Vector3(6.5, 3.2, 8.0), Vector3(0, 2.2, 0)],
		["meadow_trunks_close", Vector2(-112, -26), Vector3(5.0, 2.5, 5.5), Vector3(0, 2.0, 0)],
		["hillside_trunks", Vector2(44, -20), Vector3(-7.0, 3.5, 7.5), Vector3(0, 2.2, 0)],
	]

	for v in views:
		var label: String = v[0]
		var p: Vector2 = v[1]
		var cam_off: Vector3 = v[2]
		var look_off: Vector3 = v[3]
		var hit := root.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(Vector3(p.x, 180.0, p.y), Vector3(p.x, -20.0, p.y), 1, excluded)
		)
		if hit.is_empty(): continue
		var base: Vector3 = hit.position
		cam.position = base + cam_off
		cam.look_at(base + look_off)

		for sm in bark_mats:
			sm.set_shader_parameter("bark_textures_enabled", false)
		for i in 6: await process_frame
		for layer in root.find_children("*", "CanvasLayer", true, false): layer.hide()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + label + "_before.png")

		for sm in bark_mats:
			sm.set_shader_parameter("bark_textures_enabled", true)
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + label + "_after.png")
		print("BARK_PREVIEW ", label)

	print("BARK_PREVIEWS_DONE")
	bark_mats.clear()
	world.queue_free()
	cam.queue_free()
	for i in 3: await process_frame
	quit(0)
