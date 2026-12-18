extends SceneTree
## Run with the actual GL renderer. A headless dummy cannot count textures.
const CYCLE := preload("res://scripts/day_night_cycle.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP sky texture accounting needs a rendering device")
		quit()
		return
	var samples: Array[int] = []
	# Like the actual PackedScene, keep the authored environment alive and
	# share it across visits. Only the runtime environment is per instance.
	var source := Environment.new()
	source.background_mode = Environment.BG_SKY
	source.sky = Sky.new()
	source.sky.sky_material = ProceduralSkyMaterial.new()
	for i in 6:
		var stage := Node3D.new()
		var environment := WorldEnvironment.new()
		# Alternate a retained PackedScene with a direct load where the scene
		# owns the only reference to its authored sky.
		environment.environment = source if i % 2 == 0 else source.duplicate(true)
		stage.add_child(environment)
		stage.add_child(Camera3D.new())
		var cycle := CYCLE.new()
		cycle.sun = DirectionalLight3D.new()
		stage.add_child(cycle.sun)
		cycle.world_environment = environment
		cycle.use_outdoor_sky = true
		stage.add_child(cycle)
		root.add_child(stage)
		current_scene = stage
		for frame in 60: await process_frame
		if cycle._initial_sky or environment.environment == source or environment.environment.sky == source.sky or not source.sky.sky_material is ProceduralSkyMaterial:
			push_error("Shared sky modified")
			quit(1)
			return
		stage.queue_free()
		for frame in 30: await process_frame
		samples.append(int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)))
	print("SKY_TEXTURE_BYTES after each teardown ", samples)
	# Ignore first-load renderer caches. A leaked pair used to retain
	# 699048 bytes on every cycle.
	var retained := samples[-1] - samples[1]
	if retained > 131072: push_error("Sky reload retained %d texture bytes" % retained)
	await preload("res://tests/finish_audio.gd").drain(self)
	quit(1 if retained > 131072 else 0)
