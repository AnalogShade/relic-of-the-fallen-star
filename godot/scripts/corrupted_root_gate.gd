extends StaticBody3D
## A living brood can seal a shortcut again only after the player leaves.
## Never count the seal as an enemy, award XP, or consume a quest objective.
const ROOTS := "res://assets/environment/thicket/roots.res"
const RESET_DISTANCE := 50.0
var leader: CharacterBody3D
var opened := false
var retired := false
var shape := BoxShape3D.new()
var visual: MeshInstance3D
var pulse: OmniLight3D
var motion: Tween
var clock := 0.0
var save_key: String
var restoring := false


func _ready() -> void:
	save_key = "story/forest_guardian/open_root/" + str(name)
	opened = Inventory.collected.get(save_key, false)
	# SaveManager restores Naël's position after the world is assembled.
	restoring = opened
	collision_layer = 0 if opened else 1
	collision_mask = 0
	shape.size = Vector3(7.7, 2.85, 1.62)
	var block := CollisionShape3D.new()
	block.shape = shape
	block.position.y = 1.05
	add_child(block)
	add_to_group("corrupted_roots")
	leader.defeated.connect(retire, CONNECT_ONE_SHOT)
	set_process(false)


func occupied() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.margin = 0.5
	query.transform = global_transform.translated(Vector3.UP * 1.05)
	query.collision_mask = 2 | 4
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func update_range(player_position: Vector3) -> void:
	if retired:
		return
	var distance := global_position.distance_to(player_position)
	if opened:
		if restoring:
			if distance <= RESET_DISTANCE:
				restoring = false
			return
		if (
			distance > RESET_DISTANCE
			and is_instance_valid(leader)
			and leader.health > 0
			and player_position.distance_to(leader.global_position) > RESET_DISTANCE
			and not occupied()
		):
			opened = false
			Inventory.collected.erase(save_key)
			collision_layer = 1
		return
	if distance < 57.0 and not visual:
		_build()
	elif distance > 66.0 and visual:
		_clear_visual()
	if visual:
		pulse.position.z = 1.64 if to_local(player_position).z >= 0.0 else -1.64
		pulse.visible = distance < 22.0
		set_process(pulse.visible)


func _build() -> void:
	visual = MeshInstance3D.new()
	visual.mesh = load(ROOTS)
	add_child(visual)
	# Both approaches have a luminous heart. The whole tangle accepts a hit.
	for side in [-1, 1]:
		for i in 2:
			var gem := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radial_segments = 6
			sphere.rings = 3
			gem.mesh = sphere
			gem.position = Vector3(0, 1.15, side * (0.84 + i * 0.17))
			gem.scale = Vector3(0.83, 0.68, 0.44) * (1.0 if i == 0 else 0.65)
			gem.material_override = visual.mesh.surface_get_material(i)
			visual.add_child(gem)
	pulse = OmniLight3D.new()
	pulse.light_color = Color("ff1559")
	pulse.position = Vector3(0, 1.4, 1.64)
	pulse.light_energy = 4.0
	pulse.omni_range = 3.7
	visual.add_child(pulse)


func _process(delta: float) -> void:
	clock += delta
	pulse.light_energy = 3.7 + 0.65 * sin(clock * 4.0) + 0.28 * sin(clock * 8.0)


func _clear_visual() -> void:
	set_process(false)
	visual.queue_free()
	visual = null
	pulse = null


func try_melee(actor: CharacterBody3D, forward: Vector3, reach: float) -> void:
	if opened:
		return
	var local := to_local(actor.global_position)
	var point := to_global(Vector3(clampf(local.x, -3.8, 3.8), 0, clampf(local.z, -0.8, 0.8)))
	var delta := point - actor.global_position
	if absf(delta.y) > 1.6:
		return
	delta.y = 0
	if delta.length() > reach or forward.dot(delta.normalized()) < 0.35:
		return
	try_wave(actor.global_position, reach + 1.0)


func try_wave(source: Vector3, radius: float) -> void:
	if opened:
		return
	var local := to_local(source)
	var target := to_global(Vector3(clampf(local.x, -3.8, 3.8), 1.0, 0))
	var start := source + Vector3.UP
	if start.distance_to(target) > radius:
		return
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, target, 1))
	if hit.is_empty() or hit.collider == self:
		take_damage(1, source)


func take_damage(amount: float, _source: Vector3) -> void:
	if opened or amount <= 0:
		return
	opened = true
	if not retired:
		Inventory.collected[save_key] = true
	set_deferred("collision_layer", 0)
	set_process(false)
	if not visual:
		return
	var snap := AudioStreamPlayer3D.new()
	snap.stream = load("res://assets/audio/sfx/combat/griffe_whoosh_05_branche_seche.wav")
	snap.bus = &"SFX"
	snap.pitch_scale = 0.62
	snap.max_distance = 20.0
	add_child(snap)
	snap.finished.connect(snap.queue_free)
	snap.play()
	motion = create_tween()
	motion.tween_property(pulse, "light_energy", 7.0, 0.08)
	motion.tween_property(visual, "position:y", -1.45, 0.62).set_trans(Tween.TRANS_QUAD)
	motion.parallel().tween_property(visual, "scale:y", 0.06, 0.62)
	motion.parallel().tween_property(pulse, "light_energy", 0.0, 0.45)
	motion.tween_callback(_clear_visual)


func retire() -> void:
	retired = true
	Inventory.collected.erase(save_key)
	take_damage(1, global_position)
	if motion and motion.is_running():
		motion.finished.connect(queue_free)
	else:
		queue_free()
