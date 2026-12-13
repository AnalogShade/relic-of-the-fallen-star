extends SceneTree
## Vérification headless complète de la caravane circulaire, du pont médiéval en bois,
## de la rotation effective des 4 roues, du dégagement d'obstacles sur toute la boucle
## et de l'assemblage audio 3D multi-couches dans open_world.tscn.

func _fail(msg: String) -> void:
	printerr("FAIL: " + msg)
	quit(1)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load("res://scenes/world/open_world.tscn") as PackedScene
	if packed == null:
		_fail("Impossible de charger open_world.tscn")
		return
	var world := packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world

	for _i in range(10):
		await physics_frame
		await process_frame

	# 1. Vérifier la présence et l'altitude du pont médiéval en bois (PontRuisseau)
	var bridge := world.get_node_or_null("PontRuisseau") as Node3D
	if bridge == null:
		_fail("PontRuisseau absent de OpenWorld")
		return
	var space := world.get_world_3d().direct_space_state
	var q_center := PhysicsRayQueryParameters3D.create(Vector3(-0.2, 10.0, 2.0), Vector3(-0.2, -5.0, 2.0), 1)
	var hit_center := space.intersect_ray(q_center)
	if hit_center.is_empty() or hit_center.position.y < 1.85 or hit_center.position.y > 2.35:
		_fail("Tablier du pont invalide au centre : %s" % str(hit_center))
		return
	print("OK: PontRuisseau présent et roulable au centre (Y=%.2fm au-dessus du ruisseau)" % hit_center.position.y)

	# 2. Vérifier CaravaneCircuit et la boucle fermée
	var caravan := world.get_node_or_null("CaravaneCircuit") as Node3D
	if caravan == null:
		_fail("CaravaneCircuit absent de OpenWorld")
		return
	var route_len: float = caravan.get_route_length()
	if route_len < 750.0:
		_fail("Boucle circulaire trop courte : %.1fm" % route_len)
		return
	var player := world.get_node_or_null("Original/Player") as Node3D
	var start_dist_to_player := caravan.global_position.distance_to(player.global_position) if player != null else 0.0
	print("OK: Boucle circulaire active : %.1fm | départ=%s (à %.1fm du joueur)" % [route_len, caravan.global_position, start_dist_to_player])
	if player != null and start_dist_to_player > 65.0:
		_fail("La caravane démarre trop loin du joueur (%.1fm > 65m)" % start_dist_to_player)
		return

	# 3. Vérifier la fusion des 9 animations et la ROTATION EFFECTIVE des 4 roues
	var ap := caravan.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or not ap.is_playing():
		_fail("AnimationPlayer manquant ou à l'arrêt")
		return
	var anim := ap.get_animation(ap.current_animation)
	if anim == null or anim.loop_mode != Animation.LOOP_LINEAR:
		_fail("Animation unifiée non configurée en LOOP_LINEAR")
		return
	var active_wheel_tracks := 0
	var active_total_tracks := 0
	for t_i in range(anim.get_track_count()):
		var kc := anim.track_get_key_count(t_i)
		if kc > 1:
			active_total_tracks += 1
			if "Roue_" in str(anim.track_get_path(t_i)):
				active_wheel_tracks += 1
	if active_wheel_tracks < 4 or active_total_tracks < 25:
		_fail("Animation unifiée incomplète : %d pistes actives, %d pistes de roues actives (attendu 4)" % [active_total_tracks, active_wheel_tracks])
		return

	var wheels: Array[Node3D] = caravan.get_wheel_nodes()
	if wheels.size() != 4:
		_fail("Nombre de roues trouvées incorrect : %d (attendu 4)" % wheels.size())
		return
	var initial_quats: Array[Quaternion] = []
	for w in wheels:
		initial_quats.append(w.transform.basis.get_rotation_quaternion())

	for _i in range(25):
		await physics_frame
		await process_frame

	for i in range(wheels.size()):
		var q_now := wheels[i].transform.basis.get_rotation_quaternion()
		var delta_angle := initial_quats[i].angle_to(q_now)
		if delta_angle < 0.15:
			_fail("La roue '%s' ne tourne pas ! (angle=%.4f rad)" % [wheels[i].name, delta_angle])
			return
	print("OK: Animation unifiée '%s' (%d pistes) — les 4 roues tournent réellement !" % [ap.current_animation, anim.get_track_count()])

	# 4. Vérifier la traversée complète du pont en bois (doit rester sur le tablier Y >= 1.55m, jamais dans le lit -0.48m)
	var bridge_checked := 0
	for d_idx in range(0, 110, 2):
		caravan.teleport_to_distance(float(d_idx))
		await physics_frame
		var pos := caravan.global_position
		if absf(pos.x + 0.2) < 5.5 and absf(pos.z - 2.0) < 2.2:
			bridge_checked += 1
			if pos.y < 1.55 or pos.y > 2.45:
				_fail("Altitude anormale sur le pont à d=%d : pos=%s" % [d_idx, pos])
				return
	if bridge_checked == 0:
		_fail("Le circuit ne traverse pas le pont en bois !")
		return
	print("OK: Traversée du pont en bois validée (%d points sur le tablier sans jamais descendre dans l'eau)" % bridge_checked)

	# 5. Audit complet de toute la boucle (~950 m, échantillon tous les 6 m) : pas de trou, pas de saut sur un arbre
	var prev_y := -999.0
	var max_step_dy := 0.0
	var worst_pos := Vector3.ZERO
	var samples := 0
	for d_val in range(0, int(route_len), 6):
		caravan.teleport_to_distance(float(d_val))
		await physics_frame
		var pos := caravan.global_position
		if pos.y < -1.0 or pos.y > 28.0:
			_fail("Altitude hors limites sur la boucle à d=%d : pos=%s" % [d_val, pos])
			return
		if prev_y > -100.0:
			var dy := absf(pos.y - prev_y)
			if dy > max_step_dy:
				max_step_dy = dy
				worst_pos = pos
		prev_y = pos.y
		samples += 1
	print("OK: Audit complet de la boucle (%d points sur %.1fm) | saut vertical max/6m = %.2fm (à %s) | obstacles dégagés=%s" % [
		samples, route_len, max_step_dy, worst_pos, str(world.get_meta("caravane_route_obstacles_cleared", 0))
	])
	if max_step_dy > 3.2:
		_fail("Variation verticale trop brutale (%.2fm sur 6m à %s — obstacle ou falaise sur la piste ?)" % [max_step_dy, worst_pos])
		return

	# 6. Vérifier le bouclage continu sans couture (fin -> début)
	caravan.teleport_to_distance(route_len - 0.5)
	for _i in range(30):
		await physics_frame
	if caravan.get_current_distance() > 15.0:
		_fail("Le bouclage continu en fin de circuit a échoué (dist=%.2f)" % caravan.get_current_distance())
		return
	print("OK: Bouclage circulaire continu vérifié (dist=%.2fm après passage à 0)" % caravan.get_current_distance())

	# 7. Vérifier l'articulation du cheval et des brancards dans la côte près de la cabane
	var max_horse_sink := 0.0
	var max_shaft_pitch_deg := 0.0
	var max_shaft_yaw_deg := 0.0
	for d_hill in range(85, 165, 3):
		caravan.teleport_to_distance(float(d_hill))
		await physics_frame
		var hpos: Vector3 = caravan.get_horse_world_position()
		var qh := PhysicsRayQueryParameters3D.create(Vector3(hpos.x, hpos.y + 4.0, hpos.z), Vector3(hpos.x, hpos.y - 4.0, hpos.z), 1)
		var hh := space.intersect_ray(qh)
		if not hh.is_empty():
			var hit_pos: Vector3 = hh.position
			var sink: float = hit_pos.y - hpos.y
			if sink > max_horse_sink:
				max_horse_sink = sink
		var sang: Vector2 = caravan.get_shafts_angles_deg()
		max_shaft_pitch_deg = maxf(max_shaft_pitch_deg, absf(sang.x))
		max_shaft_yaw_deg = maxf(max_shaft_yaw_deg, absf(sang.y))
	print("OK: Côte cabane vérifiée | enfoncement max cheval=%.3fm | pivot brancards max pitch=%.1f° yaw=%.1f°" % [
		max_horse_sink, max_shaft_pitch_deg, max_shaft_yaw_deg
	])
	if max_horse_sink > 0.14:
		_fail("Les sabots du cheval s'enfoncent trop dans la côte (%.3fm > 0.14m)" % max_horse_sink)
		return
	if max_shaft_pitch_deg < 1.0 and max_shaft_yaw_deg < 1.0:
		_fail("Le pivot des brancards ne s'articule pas dans la côte !")
		return

	# 8. Vérifier l'arrêt courtois devant le joueur
	caravan.teleport_to_distance(120.0)
	for _i in range(8):
		await physics_frame
	if player != null:
		var hpos2: Vector3 = caravan.get_horse_world_position()
		var fwd := caravan.global_transform.basis.z.normalized()
		player.global_position = hpos2 + fwd * 2.2 + Vector3(0.0, 1.5, 0.0)
		player.velocity = Vector3.ZERO
	for _i in range(55):
		await physics_frame
	if ap.speed_scale > 0.25:
		_fail("La caravane ne s'est pas arrêtée devant le joueur (speed_scale=%.2f)" % ap.speed_scale)
		return
	print("OK: Arrêt courtois devant le joueur vérifié (speed_scale=%.2f)" % ap.speed_scale)

	# 9. Vérifier les 4 couches audio 3D individuelles assemblées
	var players: Dictionary = caravan.get_audio_players()
	for key in ["wheels", "hooves", "voice", "creak"]:
		var p := players.get(key) as AudioStreamPlayer3D
		if p == null:
			_fail("Lecteur AudioStreamPlayer3D '%s' manquant" % key)
			return
	var w_audio := players["wheels"] as AudioStreamPlayer3D
	var h_audio := players["hooves"] as AudioStreamPlayer3D
	if w_audio.stream == null or h_audio.stream == null:
		_fail("Flux WAV manquant sur roues (%s) ou sabots (%s)" % [w_audio.stream != null, h_audio.stream != null])
		return
	print("OK: 4 couches audio 3D actives (roues, sabots, hennissements, grincements) sur bus '%s'" % w_audio.bus)

	print("ALL CARAVAN CIRCUIT, BRIDGE & AUDIO TESTS PASSED!")
	quit(0)
