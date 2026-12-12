extends SceneTree
const OUT = "res://../diagnostics/vigie_diag_20261203/"

func _initialize() -> void:
	call_deferred("inspect")

func inspect() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	for i in 12: await process_frame
	await physics_frame
	var cycle = world.get_node("Original/DayNightCycle")
	cycle.is_paused = true
	cycle.time_of_day = 15.0
	for i in 4: await process_frame
	for node in world.find_children("*", "Node", true, false):
		node.set_process(false)
		node.set_physics_process(false)

	var vigie := world.get_node_or_null("Vigie/RuineSommet") as Node3D
	var marches := world.get_node_or_null("Vigie/MarchesNaturelles") as Node3D
	var peak := Vector3.ZERO
	if vigie:
		for m: MeshInstance3D in vigie.find_children("*", "MeshInstance3D", true, false):
			var c := m.global_transform * m.get_aabb().get_center()
			print("VIGIE_RUINE ", m.name, " center=", c)
			peak = c
			break
	if marches:
		var count := 0
		for m: MeshInstance3D in marches.find_children("*", "MeshInstance3D", true, false):
			var c := m.global_transform * m.get_aabb().get_center()
			if count < 5:
				print("MARCHE ", m.name, " center=", c)
			count += 1

	# Raycast straight down around the Vigie mountain flank to see what mesh & material it is!
	var excluded: Array[RID] = []
	for body in world.find_children("*", "CollisionObject3D", true, false):
		if not "Terrain" in str(body.get_path()):
			excluded.append(body.get_rid())
	var hit := root.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(peak.x - 10, 150, peak.z + 10), Vector3(peak.x - 10, -20, peak.z + 10), 1, excluded)
	)
	if not hit.is_empty():
		print("VIGIE_TERRAIN_HIT pos=", hit.position, " normal=", hit.normal, " collider=", hit.collider.get_path())
		var p: Vector3 = hit.position
		var n: Vector3 = hit.normal
		var slope := 1.0 - absf(n.y)
		var outer := clampf((maxf(maxf(absf(p.x) - 32.0, 0.0), maxf(-40.0 - p.z, p.z - 24.0))) / 12.0, 0.0, 1.0)
		print("  slope=", slope, " outer=", outer, " y=", p.y)

	# Print all Terrain meshes near peak
	for m: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		if "Terrain" in m.name or "Vigie" in str(m.get_path()):
			var aabb := m.global_transform * m.get_aabb()
			if aabb.grow(5.0).has_point(peak):
				var mat_desc := "null"
				if m.material_override is ShaderMaterial:
					mat_desc = "ShaderMaterial:" + str((m.material_override as ShaderMaterial).shader.resource_path)
				elif m.material_override != null:
					mat_desc = str(m.material_override.get_class())
				print("NEAR_MESH ", m.get_path(), " mat=", mat_desc)

	# Render the Vigie mountain from the stairs!
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.far = 1000.0
	cam.fov = 58.0
	root.size = Vector2i(1280, 720)
	cam.position = Vector3(peak.x - 18.0, peak.y - 12.0, peak.z + 22.0)
	cam.look_at(Vector3(peak.x, peak.y - 4.0, peak.z))

	for i in 6: await process_frame
	for layer in root.find_children("*", "CanvasLayer", true, false): layer.hide()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + "vigie_beauty.png")

	# Also render mountain_mask preview and clay render!
	var ground_mat: ShaderMaterial = null
	for m: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		var sm := m.material_override as ShaderMaterial
		if sm != null and sm.shader != null and sm.shader.resource_path == "res://shaders/world_ground.gdshader":
			ground_mat = sm
			break
	if ground_mat != null:
		ground_mat.set_shader_parameter("mountain_mask_preview", 1)
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + "vigie_mountain_mask.png")
		ground_mat.set_shader_parameter("mountain_mask_preview", 0)

		var orig_shader := ground_mat.shader
		var base_code := FileAccess.get_file_as_string("res://shaders/world_ground.gdshader")
		var ending := base_code.rfind("}")
		var clay := Shader.new()
		clay.code = base_code.substr(0, ending) + "\n\tALBEDO = vec3(0.55);\n}"
		ground_mat.shader = clay
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + "vigie_clay.png")
		ground_mat.shader = orig_shader

	world.queue_free()
	cam.queue_free()
	for i in 3: await process_frame
	quit(0)
