extends SceneTree

const Regions = preload("res://scripts/music_regions.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func run() -> void:
	var mm := root.get_node("MusicManager")
	var world := Node3D.new()
	world.scene_file_path = "res://scenes/world/open_world.tscn"
	var original := Node3D.new()
	original.name = "Original"
	var hero := Node3D.new()
	hero.name = "Player"
	world.add_child(original)
	original.add_child(hero)
	root.add_child(world)
	current_scene = world
	await process_frame

	check(mm._current_region() == &"" and mm._active == mm.player, "Ruisseau")
	check(Regions.at(Vector2(-205, -218)) == &"forest", "Forêt prioritaire au nord-ouest")
	check(Regions.at(Vector2(188, 153)) == &"beach", "Littoral prioritaire au sud-est")
	check(Regions.at(Vector2(12, -224)) == &"desert", "Dunes du nord")
	check(Regions.at(Vector2(-157, -10)) == &"farm", "Chemin de la ferme")
	check(Regions.at(Vector2(-187, -8)) == &"town", "Pont du château")
	check(Regions.at(Vector2(0, 108), &"beach") == &"beach" and Regions.at(Vector2(0, 108)) == &"", "Marge de sortie")
	var locations := {
		&"farm": Vector3(-147, 12, 16),
		&"town": Vector3(-204, 12, -35),
		&"forest": Vector3(-215, 10, -148),
		&"beach": Vector3(16, 1, 146),
		&"desert": Vector3(198, 15, -40),
	}
	# Accélérer les fondus, sans dépendre de la cadence de rendu.
	Engine.time_scale = 4.0
	for id in locations:
		var track: AudioStreamPlayer = mm._regions[id]
		check(track.stream is AudioStreamOggVorbis and track.stream.loop and track.stream.get_length() > 100.0 and track.bus == &"Music", str(id) + " OGG")
		hero.position = locations[id]
		await create_timer(5.3).timeout
		check(mm._active == track and track.playing and is_equal_approx(track.volume_db, mm.get_volume_db()), str(id) + " fondu")
		for other in mm._regions.values():
			if other != track and other.playing:
				check(false, str(other.name) + " encore en lecture")
		if id == &"farm":
			world.scene_file_path = "res://scenes/interiors/farmhouse_room.tscn"
			check(mm._current_region() == &"farm", "Continuité chez Éline")
			world.scene_file_path = "res://scenes/world/open_world.tscn"

	var desert: AudioStreamPlayer = mm._active
	var pos := desert.get_playback_position()
	mm.pause_music()
	check(desert.stream_paused, "Pause")
	mm.resume_music()
	mm.set_volume_db(-20.0)
	check(is_equal_approx(desert.volume_db, -20.0), "Volume")
	var cabin := load("res://scenes/interiors/cabin_room.tscn") as PackedScene
	check(cabin.get_state().get_node_groups(0).has("maelor_music"), "Groupe de la maison du sage")
	for group in ["maelor_music", "cave_music"]:
		var room := Node3D.new()
		room.add_to_group(group)
		root.add_child(room)
		await create_timer(2.0).timeout
		var interior: AudioStreamPlayer = mm.maelor_player if group == "maelor_music" else mm.cave_player
		check(interior.playing and not desert.playing and is_equal_approx(interior.volume_db, -20.0), group + " prioritaire")
		room.free()
		await create_timer(2.0).timeout
		check(not interior.playing and desert.playing and desert.get_playback_position() >= pos, "Reprise du désert")

	hero.position = locations[&"beach"]
	await create_timer(2.1).timeout
	check(mm._regions[&"beach"].playing and desert.playing, "Fondu en cours")
	hero.position = locations[&"desert"]
	await create_timer(5.3).timeout
	check(not mm._regions[&"beach"].playing and desert.playing, "Demi-tour pendant le fondu")
	mm.stop_music()
	check(not desert.playing and not mm.player.playing, "Arrêt au menu")
	mm.play_music()
	check(desert.playing and is_equal_approx(desert.volume_db, -20.0), "Relance après le menu")
	hero.position = Vector3.ZERO
	await create_timer(5.3).timeout
	check(not desert.playing and is_equal_approx(mm.player.volume_db, -20.0), "Retour au ruisseau")
	Engine.time_scale = 1.0
	mm.stop_music()
	await create_timer(0.3).timeout
	quit(1 if failures else 0)
