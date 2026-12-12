extends SceneTree
var failures := 0

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	if not ok: failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for i in range(30): await physics_frame
	var boss = world.get_node("LakeMonster")
	var player = world.get_node("Original/Player")
	boss.set_physics_process(false)
	player.set_physics_process(false)
	check(boss.body_collision.shape is CapsuleShape3D and boss.body_collision.shape.radius == 0.5, "Petite capsule d'appui, sans collision détaillée du modèle")
	check(boss.carapace.get_child(0).shape.radius == 3.0 and boss.carapace.collision_mask == 0, "Capsule large de blocage sans balayage du terrain")
	check(boss.carapace.collision_layer == 0, "Capsule large inactive avant apparition")
	var matches := true
	var wet := 0
	var dry := 0
	# Includes banks, water, negative coordinates and grid boundaries.
	for x in range(-24, 33, 4):
		for z in range(-244, -180, 4):
			var point := Vector3(x, 0, z)
			var expected: float = player.water_surface.height_at(point)
			var actual: float = boss._water_height(point)
			if is_finite(expected):
				wet += 1
				matches = matches and is_finite(actual) and absf(expected - actual) < 0.0001
			else:
				dry += 1
				matches = matches and not is_finite(actual)
	check(matches and wet > 0 and dry > 0, "Index local identique aux triangles d'eau sur 240 points, eau et berges")
	player.global_position = Vector3(31, 8, -213)
	boss._begin_emerge()
	await physics_frame
	await physics_frame
	var origin: Vector3 = boss.global_position + Vector3(0, 3, 0)
	var query := PhysicsRayQueryParameters3D.create(origin + Vector3.RIGHT * 7, origin, 4)
	query.collide_with_areas = false
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
	check(not hit.is_empty() and hit.collider == boss.carapace and hit.position.distance_to(origin) > 2.9, "Collision physique conservée sur le volume large de la carapace")
	for large in [true, false]:
		var effect = load("res://scripts/lake_monster_splash.gd").new()
		effect.large = large
		world.add_child(effect)
		check(effect.sheets.multimesh.mesh is QuadMesh and effect.sheets.multimesh.instance_count == (12 if large else 4), "Plans instanciés pour éclaboussure " + ("grande" if large else "petite"))
		check(effect.find_children("*", "CPUParticles3D", true, false).is_empty(), "Éclaboussure sans simulation de gouttes 3D")
		var image: Image = effect.SPLASH_TEXTURE.get_image()
		check(image.detect_alpha() != Image.ALPHA_NONE, "Texture avec canal alpha effectif")
		effect._process(effect.duration + 0.01)
		check(effect.is_queued_for_deletion(), "Suppression de l'effet après sa durée de vie")
	check(boss.breach_sound.playing and boss.breach_sound.bus == &"SFX", "Grondement lancé au début de l'apparition")
	var lake = world.get_node("Sectors/OasisDuNord/Water_Oasis_Reservoir").material_override
	boss._physics_process(1.2)
	check(boss.breach_wave.w == 0.0, "Pas de vague avant la première éclaboussure")
	boss._physics_process(0.1)
	var wave: Vector4 = lake.get_shader_parameter("breach_wave")
	check(wave.w == 1.0 and Vector2(wave.x, wave.y).is_equal_approx(Vector2(7, -213)), "Crête centrée sur le monstre")
	boss._physics_process(1.3)
	var next_wave: Vector4 = lake.get_shader_parameter("breach_wave")
	check(next_wave.z > wave.z and next_wave.w < wave.w, "Propagation et atténuation malgré la seconde éclaboussure")
	boss._physics_process(3.6)
	check(lake.get_shader_parameter("breach_wave").w == 0.0, "Retour à la surface normale")
	boss._play("Walk", 0.0)
	var before: int = boss.splash_count
	boss.animator.seek(1.0, true)
	boss._waist_swell()
	var waist: Vector4 = lake.get_shader_parameter("waist_waves")[0]
	var pelvis: Vector3 = boss.skeleton.to_global(boss.skeleton.get_bone_global_pose(boss.pelvis_index).origin)
	check(Vector2(waist.x, waist.y).is_equal_approx(Vector2(pelvis.x, pelvis.z)) and waist.w < wave.w, "Onde centrée sur le bassin et moins forte que le surgissement")
	boss._walk_splash()
	boss._walk_splash()
	var first: Vector4 = lake.get_shader_parameter("walk_waves")[0]
	check(first.w > 0.0 and first.w < wave.w and boss.splash_count == before + 1, "Une seule petite vague et une projection au premier contact")
	boss._update_lake_waves(1.0)
	boss._waist_swell()
	var swells: PackedVector4Array = lake.get_shader_parameter("waist_waves")
	check(swells[0].z > waist.z and swells[1].w == 0.0, "La crête quitte la taille sans se répéter à chaque image")
	boss.animator.seek(2.0, true)
	boss._walk_splash()
	var wakes: PackedVector4Array = lake.get_shader_parameter("walk_waves")
	check(wakes[0].z > first.z and wakes[0].x == first.x and wakes[0].y == first.y and wakes[1].w > 0.0, "Deux ondulations indépendantes restent ancrées dans le lac")
	boss._update_lake_waves(1.0)
	boss._waist_swell()
	swells = lake.get_shader_parameter("waist_waves")
	check(swells[1].z > swells[0].z and swells[1].w > 0.0, "La vague précédente continue pendant le déplacement")
	boss._update_lake_waves(3.5)
	swells = lake.get_shader_parameter("waist_waves")
	check(swells[0].w == 0.0 and swells[1].w == 0.0, "Dissipation des deux vagues du bassin")
	wakes = lake.get_shader_parameter("walk_waves")
	check(wakes[0].w == 0.0 and wakes[1].w == 0.0, "Dissipation après la marche")
	boss._begin_sink(false)
	check(boss.carapace.collision_layer == 0, "Capsule large désactivée lors de l'immersion")
	print("LAKE_EFFECTS_RESULT: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	world.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
