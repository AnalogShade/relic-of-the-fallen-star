extends SceneTree
## Use an isolated APPDATA, --fixed-fps 60 --disable-vsync --audio-driver Dummy.
## Alternate the two versions on the same rig and camera, no capture or disk I/O.
const OLD := preload("res://tests/nova_visual_trials/legacy_nova.gd")
const NEW := preload("res://scripts/spells/primordial_nova.gd")
var stage
var times := [[],[]]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	Engine.max_fps = 0
	var forest := "--forest" in OS.get_cmdline_user_args()
	var actor: CharacterBody3D
	seed(6587)
	set_meta("encounter_seed",147)
	stage = load("res://scenes/world/open_world.tscn" if forest else "res://scenes/tests/nova_showcase.tscn").instantiate()
	root.add_child(stage)
	current_scene = stage
	if forest:
		for i in 10: await process_frame
		stage.get_node("EnemyActivity").free()
		actor = stage.get_node("Original/Player")
		actor.global_position = Vector3(-182,12.42,-156.8)
		actor.pivot.rotation.y = 0
		actor.damage_invulnerability = 999.0
		for enemy in get_nodes_in_group("enemies"):
			enemy.set_physics_process(false)
		# Keep the same population for every cast. Visual cost only.
	else:
		stage.autoplay = false
		stage.hud.hide()
		stage.camera.fov = 70
		stage.camera.position = Vector3(0,2.46,5.30)
		stage.camera.look_at(Vector3.UP)
		stage.set_process(false)
	print("NOVA TEST ",root.size," ",RenderingServer.get_video_adapter_name())
	for i in 24: await process_frame
	for rep in 6:
		for index in [rep%2,1-rep%2]:
			seed(731+rep)
			var start := Time.get_ticks_usec()
			var spell = [OLD,NEW][index].new()
			stage.add_child(spell)
			if forest:
				spell.global_position = actor.global_position
				for enemy in get_nodes_in_group("enemies"):
					spell.struck[enemy.get_instance_id()] = true
				if index == 1: spell.bind_caster(actor.get_node("Nael/Armature/Skeleton3D"),actor)
			elif index == 1: spell.bind_caster(stage.rig)
			for frame in 66:
				await process_frame
				var now := Time.get_ticks_usec()
				if rep > 0: times[index].append((now-start)*0.001)
				start = now
			for i in 4: await process_frame
	for index in 2:
		var data: Array = times[index]
		data.sort()
		var avg: float = data.reduce(func(a,b): return a+b,0.0)/data.size()
		print("NOVA %s n=%d mean=%.3f p50=%.3f p95=%.3f max=%.3f over16=%d" % [
			["legacy","astral"][index],data.size(),avg,data[data.size()/2],data[ceili(data.size()*0.95)-1],data.back(),
			data.filter(func(v): return v > 1000.0/60.0).size()])
	stage.queue_free()
	await preload("res://tests/finish_audio.gd").drain(self)
	quit()
