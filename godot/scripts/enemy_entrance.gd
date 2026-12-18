extends RefCounted
## A short, interruptible lead-in to normal combat. Only the burrowing spider
## is intangible, until its body breaks the surface.
var actor: CharacterBody3D
var pose: SkeletonModifier3D
var mode: String
var trigger: float
var duration: float
var timer := 0.0
var progress := 0.0
var delay := 0.0
var clock := 0.0
var waiting := true
var alert := false
var seat: Vector3
var facing: float
var patrol_end: Vector3
var outbound := true
var flank: float
var flank_time := 0.0
var web: MeshInstance3D
var in_gap := false
var settling := 0.0

func _init(body: CharacterBody3D, role: String, rng: RandomNumberGenerator) -> void:
	actor = body
	pose = actor.combat.pose
	mode = role
	clock = rng.randf_range(0, TAU)
	flank = 1.0 if rng.randf() < 0.5 else -1.0
	match mode:
		"camp":
			var camp := actor.get_node("../CampBandits")
			var bench = camp.get_node("Camp_Banc_Bois_0%d" % actor.camp_seat)
			seat = bench.seat_surface()
			pose.seat_index = actor.camp_seat
			var dir: Vector3 = camp.get_node("Flammes_Animees").global_position - seat
			facing = atan2(dir.x, dir.z)
			actor.add_to_group("camp_lookouts")
			actor.collision_mask = 7
			trigger = actor.detection_radius
			duration = rng.randf_range(0.64,0.84)
		"scout":
			actor.state = "scout"
			return
		"cover":
			trigger = actor.detection_radius * rng.randf_range(0.66, 0.97)
			duration = rng.randf_range(0.28, 0.49)
		"burrow":
			trigger = rng.randf_range(5.1, 8.5)
			duration = rng.randf_range(0.53, 0.83)
			actor.collision_layer = 0
			actor.collision_mask = 1
			actor.remove_from_group("enemies")
			actor.visual.hide()
			actor._play_anim(actor.walk_anim_name, 0.0, 0.0)
			_web()
		"stone":
			trigger = rng.randf_range(4.6, 6.6)
			duration = rng.randf_range(0.82, 1.21)
	_wait()

func _wait() -> void:
	waiting = true
	alert = false
	progress = 0
	timer = 0
	pose.rest = 1
	actor.state = mode
	if mode == "camp":
		actor.visual.rotation.y = facing
		pose.seat = actor.visual.to_local(seat)

func tick(delta: float) -> bool:
	clock += delta
	if not waiting:
		if not actor.combat.phase.is_empty(): return false
		if mode == "camp" and actor.state == "idle" and actor.global_position.distance_to(actor.home) < 0.43:
			_wait()
			settling = 0.58
		elif mode == "cover" and actor.state == "idle":
			_wait()
			settling = 0.36
		elif mode == "scout" and actor.state == "idle":
			waiting = true
			actor.state = "scout"
		else:
			return _flank(delta)
	actor.velocity.x = 0
	actor.velocity.z = 0
	if mode == "scout": return _scout(delta)
	pose.glance = sin(clock * 1.45) * 0.7 + sin(clock * 0.71) * 0.3
	if mode == "camp":
		pose.seat = actor.visual.to_local(seat)
	if settling > 0:
		settling = maxf(0,settling-delta)
		pose.rest = 1.0 - smoothstep(0,0.58 if mode == "camp" else 0.36,settling)
		if settling > 0: return true
	timer -= delta
	if not alert and timer <= 0:
		timer = 0.12
		if _detect(trigger):
			_alert(actor.player.global_position)
	if not alert: return true
	delay -= delta
	if delay > 0: return true
	if progress == 0 and mode in ["stone","burrow"]:
		actor.combat.burst(actor.custom_scale if mode == "stone" else actor.spider_scale * 0.65)
	progress = minf(1, progress + delta/duration)
	pose.rest = 1 - smoothstep(0.04,0.83,progress)
	pose.spring = sin(PI * smoothstep(0.39,1,progress))
	if mode == "burrow":
		actor.visual.show()
		var y: float = -0.69 * pose.rest + 0.26 * pose.spring
		actor.visual.position.y = y * actor.spider_scale
		if progress >= 0.4 and actor.collision_layer == 0: _surface()
	if mode != "camp" or progress > 0.77:
		if is_instance_valid(actor.player):
			var dir: Vector3 = actor.player.global_position - actor.global_position
			actor.visual.rotation.y = lerp_angle(actor.visual.rotation.y, atan2(dir.x,dir.z), minf(1, delta*10))
	if progress >= 1.0: _release()
	return true

func _detect(radius: float) -> bool:
	var player: Node3D = actor.player
	if not is_instance_valid(player): return false
	var offset := player.global_position - actor.global_position
	if absf(offset.y) > 3.3 or offset.length() > radius: return false
	return actor._clear_sight(player)

func _alert(target: Vector3, relay := false) -> void:
	if not waiting or alert: return
	alert = true
	actor.sight_memory = 4.0
	if mode != "burrow": actor.last_seen_position = target
	if mode == "camp":
		if relay:
			delay = 0.18 + 0.37 * absf(sin(clock))
			if actor.camp_seat == 3: delay += 0.26
		else:
			for guard in actor.get_tree().get_nodes_in_group("camp_lookouts"):
				if guard != actor and guard.health > 0:
					guard.combat.entrance._alert(target, true)

func _release() -> void:
	waiting = false
	pose.rest = 0
	pose.spring = 0
	actor.state = "chase"
	actor.sight_timer = 0.0
	actor.sight_memory = 4.0
	if mode == "cover": flank_time = 0.72
	if mode == "burrow":
		_surface()
		actor.visual.position.y = 0.0
		actor.attack_cooldown = 0.22
	if mode == "stone": actor.cooldown = 0.25

func interrupt(source: Vector3) -> void:
	if not waiting: return
	_alert(source)
	_release()
	flank_time = 0

func _scout(delta: float) -> bool:
	if _detect(actor.detection_radius):
		_alert(actor.player.global_position)
		_release()
		return false
	var target: Vector3 = patrol_end if outbound else actor.home
	if actor.global_position.distance_to(target) < 0.48 or timer > 5.2:
		outbound = not outbound
		timer = 0
	timer += delta
	actor._move_toward(target, actor.walk_speed, delta)
	actor._play("Walking")
	return true

func _flank(delta: float) -> bool:
	if flank_time <= 0.0: return false
	flank_time -= delta
	if not _detect(actor.detection_radius) or actor.global_position.distance_to(actor.player.global_position) < 3.2:
		flank_time = 0
		return false
	var offset: Vector3 = actor.player.global_position - actor.global_position
	var lateral := offset.cross(Vector3.UP).normalized() * flank * 2.4
	actor._move_toward(actor.player.global_position + lateral, actor.run_speed, delta)
	actor._play("Running")
	return true

func _surface() -> void:
	if actor.collision_layer != 0: return
	actor.collision_layer = 4
	actor.collision_mask = 3
	actor.add_to_group("enemies")
	actor.visual.show()
	if is_instance_valid(web): web.queue_free()

func _web() -> void:
	# Broken strands across the trapdoor give observant players a clue.
	web = MeshInstance3D.new()
	var mesh := ImmediateMesh.new()
	var silk := StandardMaterial3D.new()
	silk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	silk.albedo_color = Color(0.89, 0.92, 0.93, 0.59)
	silk.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, silk)
	for i in 7:
		var a := Vector3.RIGHT.rotated(Vector3.UP, i * TAU/7)
		var b := Vector3.RIGHT.rotated(Vector3.UP, (i+1) * TAU/7)
		for pair in [[a*0.07,a*0.54], [a*0.37,b*0.37], [a*0.23,b*0.23]]:
			var width: Vector3 = (pair[0] - pair[1]).normalized().cross(Vector3.UP)*0.007
			for v in [pair[0],pair[0]+width,pair[1],pair[1],pair[0]+width,pair[1]+width]:
				mesh.surface_add_vertex(v)
	mesh.surface_end()
	web.mesh = mesh
	web.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	web.position.y = 0.045
	web.scale = Vector3.ONE * actor.spider_scale
	actor.add_child(web)
	var p := actor.global_position
	var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.5, p-Vector3.UP*1.2, 1)
	var floor_hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
	if floor_hit and floor_hit.normal.y > 0.65:
		web.quaternion = Quaternion(Vector3.UP, floor_hit.normal.normalized())

func camp_waypoint(destination: Vector3) -> Vector3:
	# Enter or leave the seating ring via either side of the short bench.
	var p := actor.global_position
	var returning: bool = destination == actor.home
	var x := 23.76 if actor.camp_seat == 2 or (actor.camp_seat == 3 and flank > 0) else 20.23
	var gap := Vector3(x,2.3,-57.51)
	var outer := Vector3(x,2.3,-54.9)
	in_gap = true
	if returning:
		if p.z > -55.0 or p.z < -60.6 or absf(p.x - 22) > 2.35:
			# Let navigation take us back to the approach.
			if Vector2(p.x-x,p.z-outer.z).length() > 0.48:
				in_gap = false
				return outer
		if absf(p.x-x) > 0.34 or p.z > -57.26:
			if actor.camp_seat != 3 or p.z > -57.26: return gap
		return actor.home
	if destination.z < -57.14 and destination.z > -60.6 and absf(destination.x-22) < 2.4: return destination
	if p.z < -57.78 and p.z > -60.6 and absf(p.x-22) < 2.35: return gap
	if p.z < -55.14 and p.z >= -57.78 and absf(p.x-22) < 2.35:
		if absf(p.x-x) > 0.29: return gap
		return outer
	in_gap = false
	# Two on the wings, the third down the middle. Close in for the strike.
	var range_left := p.distance_to(destination)
	if range_left > 2.6 and actor.camp_seat != 3:
		var offset := (destination - p).cross(Vector3.UP).normalized()
		var lane := offset * (-1.0 if actor.camp_seat == 2 else 1.0) * minf(2.3,range_left * 0.32)
		var start := destination + Vector3.UP*0.6
		var ray := PhysicsRayQueryParameters3D.create(start,start+lane,1)
		if actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return destination + lane
	return destination
