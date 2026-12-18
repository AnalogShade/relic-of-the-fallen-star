extends RefCounted
## One roll per world actor. Keep the same choices on interior round-trips,
## without reseeding loot, quests, or the temperament simulation.
const Entrance = preload("res://scripts/enemy_entrance.gd")
const FERN = preload("res://assets/environment/vegetation/fougere_arquee_batched.res")
const ROSETTE = preload("res://assets/environment/vegetation/fougere_rosette_batched.res")

static func stream(actor: Node) -> RandomNumberGenerator:
	var tree := actor.get_tree()
	if not tree.has_meta("encounter_seed"):
		tree.set_meta("encounter_seed", randi())
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([tree.get_meta("encounter_seed"), actor.name])
	return rng

static func prepare_forest(actor, player: Node3D) -> void:
	var rng := stream(actor)
	if actor.combat.kind == "bandit":
		if actor.camp_seat:
			actor.detection_radius = 17.0
			actor.leash_radius = 29.0
			actor.combat.entrance = Entrance.new(actor, "camp", rng)
			return
		var origin: Vector3 = actor.home
		var point := _new_ground(actor, origin, player, 5.2, rng)
		actor.global_position = point
		actor.home = point
		actor.visual.rotation.y = rng.randf_range(-PI, PI)
		var scout := (rng.randf() < 0.26 or _on_road(point)) and point.distance_to(origin) > 2.0
		if scout:
			actor.combat.entrance = Entrance.new(actor, "scout", rng)
			actor.combat.entrance.patrol_end = origin
		else:
			_cover(actor, rng)
			actor.combat.entrance = Entrance.new(actor, "cover", rng)
	elif not actor.corrupted_carapace:
		var brood: bool = actor.name.begins_with("Couvee_")
		var origin: Vector3 = actor.home_position
		var point := _new_ground(actor, origin, player, 1.6 if brood else 4.2, rng)
		actor.global_position = point
		actor.home_position = point
		actor.last_patrol_pos = point
		actor.wander_target = point
		actor.visual.rotation.y = rng.randf_range(-PI, PI)
		if rng.randf() < (0.55 if brood else 0.8):
			actor.combat.entrance = Entrance.new(actor, "burrow", rng)

static func _on_road(point: Vector3) -> bool:
	var p := Vector2(point.x,point.z)
	return preload("res://scripts/forest_trails.gd").local_distance(p) < 2.7 or preload("res://scripts/caravane_route_clearance.gd").distance_to_loop(p) < 3.2

static func _new_ground(actor, origin: Vector3, player: Node3D, radius: float, rng: RandomNumberGenerator) -> Vector3:
	var space: PhysicsDirectSpaceState3D = actor.get_world_3d().direct_space_state
	var shape: CollisionShape3D = actor.get_node("CollisionShape3D")
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape.shape
	q.collision_mask = 7
	q.exclude = [actor.get_rid()]
	q.margin = 0.09
	var fallback := origin
	for i in 14:
		var angle := rng.randf_range(0, TAU)
		var p := origin + Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(radius * 0.44, radius)
		if player and p.distance_to(player.global_position) < actor.leash_radius + 12.0: continue
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.8, p-Vector3.UP*2.8, 1))
		if ground.is_empty() or ground.normal.y < 0.92 or not "Terrain" in str(ground.collider.get_path()): continue
		p = ground.position
		if p.y < 1.25 or absf(p.y - origin.y) > 1.45: continue
		q.transform.origin = p + shape.position + Vector3.UP * 0.24
		if not space.intersect_shape(q, 1).is_empty(): continue
		# Keep the authored approach reachable. No new starts through a wall,
		# across the stream or glued to a trunk.
		q.motion = origin - p
		var clear := space.cast_motion(q)[0] > 0.99
		q.motion = Vector3.ZERO
		if not clear: continue
		fallback = p + Vector3.UP * 0.04
		# Prefer a verge for real cover. If only the road is usable, send a
		# scout along it instead of planting tall ferns on a travelled lane.
		if actor.combat.kind != "bandit" or not _on_road(p): return fallback
	return fallback

static func _cover(actor, rng: RandomNumberGenerator) -> void:
	# Physical foliage stays behind when the ambusher steps out of it.
	for i in 3:
		var leaf := MeshInstance3D.new()
		leaf.mesh = FERN if i == 0 else ROSETTE
		leaf.name = "FougereAffut"
		leaf.visibility_range_end = 62.0
		leaf.rotation.y = rng.randf_range(-PI, PI)
		leaf.scale = Vector3.ONE * rng.randf_range(1.21, 1.43)
		actor.get_parent().get_parent().add_child(leaf, true)
		var offset := Vector3(0.69 * (i-1), -0.11, 0.36 if i != 1 else -0.34)
		leaf.global_position = actor.global_position + actor.visual.basis * offset

static func prepare_depths(container: Node3D) -> void:
	# Leave the landing patrol intact. In each following room, one of the
	# sentries folds up among the stones. The others patrol in varying order.
	var rooms := {}
	for golem in container.get_children():
		if golem.name == "Golem_Seuil_1": continue
		var room := str(golem.name).trim_prefix("Grand_").get_slice("_", 1)
		if not rooms.has(room): rooms[room] = []
		rooms[room].append(golem)
	for group in rooms.values():
		var rng := stream(group[0])
		var sentry = group[rng.randi_range(0, group.size()-1)]
		for golem in group:
			var index := rng.randi_range(0, golem.patrol_points.size()-1)
			var point: Vector3 = golem.patrol_points[index]
			var space: PhysicsDirectSpaceState3D = golem.get_world_3d().direct_space_state
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*1.2,point-Vector3.UP*1.4,1))
			if ground and ground.collider.name == "SimpleFloors":
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = golem.collision_shape.shape
				q.transform.origin = ground.position + golem.collision_shape.position + Vector3.UP * 0.10
				q.collision_mask = 7
				q.exclude = [golem.get_rid()]
				if space.intersect_shape(q,1).is_empty():
					golem.global_position = ground.position + Vector3.UP * 0.04
					golem.home_position = golem.global_position
			golem.patrol_index = (index + 1) % golem.patrol_points.size()
			if golem == sentry:
				golem.visual.rotation.y = rng.randf_range(-PI,PI)
				golem.combat.entrance = Entrance.new(golem, "stone", rng)
