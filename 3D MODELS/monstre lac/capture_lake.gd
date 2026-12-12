extends SceneTree

func _initialize():
	call_deferred("capture")

func capture():
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for i in range(30):
		await process_frame
	var camera = Camera3D.new()
	world.add_child(camera)
	camera.global_position = Vector3(37,20,-187)
	camera.look_at(Vector3(8,5.5,-211))
	camera.current = true
	root.size = Vector2i(1280,720)
	await create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("C:/Users/Utilisateur/Documents/Dev/Jeux/Relic of the fallen star/3D MODELS/monstre lac/lac_reference_actuelle.png")
	print("MONSTER_LAKE_REFERENCE_CAPTURED")
	quit()
