extends Node
## Aerial downward dive-kick triggered by attacking during/after Nael's double-jump front flip.
## Rapidly plunges Nael to the ground, damaging, launching, knocking down and stunning
## direct targets while blasting nearby enemies outward with an AoE shockwave.

signal charges_changed(current: int, maximum: int)
signal partial_charge_unlocked
signal fully_recharged

const CLIP_NAME := "Nael_Dive_Kick"
# Authored 26-frame Blender clip at 30 FPS (0.000s -> 0.833s):
# Frames 1..14 (0.000s -> 0.433s): exit flip -> chamber -> spearhead dive hold.
# Frames 15..26 (0.467s -> 0.833s): heroic ground impact compression -> stand-up recovery.
const DIVE_HOLD_TIME := 13.0 / 30.0
const LAND_START_TIME := 14.0 / 30.0
const MAX_DIVE_DURATION := 2.0

@export var dive_down_speed := 21.0
@export var dive_forward_speed := 8.5
@export var min_target_forward_speed := 3.5
@export var max_target_forward_speed := 12.5
@export var direct_damage := 45.0
@export var aoe_damage := 22.0
@export var direct_hit_radius := 1.75
@export var aoe_radius := 4.4
@export var landing_recovery_time := 0.28
@export var cooldown_time := 0.35
@export var max_charges := 2
@export var global_cooldown_time := 6.0
@export var first_charge_delay := 4.0
@export var dive_playback_speed := 1.45
@export var land_playback_speed := 1.25

var actor: CharacterBody3D
var active := false
var phase := "" # "", "diving", "recovering"
var elapsed := 0.0
var cooldown := 0.0
var charges := 2
var global_cooldown := 0.0
var partial_charge_granted := false
var direction := Vector3.FORWARD
var active_forward_speed := 8.5
var impact_triggered := false
var direct_hit_ids: Dictionary = {}
var pass_through: Array[PhysicsBody3D] = []
var clearance := CapsuleShape3D.new()
const AbilityHUD = preload("res://scripts/ability_hud.gd")
var hud: AbilityHUD

var whoosh_player: AudioStreamPlayer
var impact_player: AudioStreamPlayer
var whoosh_sound: AudioStream
var impact_sound: AudioStream

func _ready() -> void:
	actor = get_parent()
	set_physics_process(false)
	whoosh_player = AudioStreamPlayer.new()
	whoosh_player.name = "DiveKickWhooshPlayer"
	whoosh_player.bus = "SFX"
	add_child(whoosh_player)

	impact_player = AudioStreamPlayer.new()
	impact_player.name = "DiveKickImpactPlayer"
	impact_player.bus = "SFX"
	add_child(impact_player)

	whoosh_sound = _load_sfx("res://assets/audio/sfx/combat/dive_kick_whoosh.wav")
	impact_sound = _load_sfx("res://assets/audio/sfx/combat/dive_kick_impact.wav")

	charges = max_charges
	hud = AbilityHUD.new()
	add_child(hud)
	hud.setup("DiveKick", preload("res://assets/ui/astral/dive_kick.png"), AbilityHUD.DIVE_X, _refresh_hud)

func _refresh_hud() -> void:
	var duration := maxf(0.001, global_cooldown_time)
	hud.set_state(true, charges, max_charges, global_cooldown, duration, clampf(1.0 - first_charge_delay / duration, 0.0, 1.0))

func _load_sfx(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream

func can_start() -> bool:
	if active or cooldown > 0.0 or charges <= 0:
		return false
	if actor == null or actor.is_on_floor() or not actor.air_jump_used:
		return false
	if actor.swimming or actor.rest_state != "" or actor._is_ui_blocking():
		return false
	if actor.is_attacking or actor.fireball_aiming:
		return false
	if actor.dodge and actor.dodge.active:
		return false
	return true

func reset_charges() -> void:
	cooldown = 0.0
	global_cooldown = 0.0
	charges = max_charges
	partial_charge_granted = false
	charges_changed.emit(charges, max_charges)

func try_start() -> bool:
	if not can_start():
		return false
	if global_cooldown > 0.0:
		# Player used the early 1-charge unlocked at 4s instead of waiting the final 2s:
		# consume it and restart the full 6s global cooldown.
		charges = 0
		global_cooldown = global_cooldown_time
		partial_charge_granted = false
	else:
		charges = maxi(0, charges - 1)
		if charges == 0:
			global_cooldown = global_cooldown_time
			partial_charge_granted = false
	charges_changed.emit(charges, max_charges)
	actor.cancel_claw()
	actor.gliding = false
	actor.water_jump_active = false
	active = true
	phase = "diving"
	elapsed = 0.0
	impact_triggered = false
	direct_hit_ids.clear()
	direction = _resolve_dive_direction()
	var model = actor.get_node_or_null("Nael")
	if model:
		model.rotation.y = atan2(direction.x, direction.z)
		var anim: AnimationPlayer = model.animator
		if anim and anim.has_animation(CLIP_NAME):
			anim.get_animation(CLIP_NAME).loop_mode = Animation.LOOP_NONE
			anim.speed_scale = dive_playback_speed
			anim.play(CLIP_NAME, 0.05)
			anim.advance(0.0)
	if whoosh_player and whoosh_sound:
		whoosh_player.stream = whoosh_sound
		whoosh_player.pitch_scale = randf_range(0.96, 1.05)
		whoosh_player.volume_db = -1.5
		whoosh_player.play()
	if actor.has_method("_play_voice"):
		actor._play_voice(actor.voice_attack_sounds, -1.5)
	return true

func _resolve_dive_direction() -> Vector3:
	var axis := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var desired := Vector3.ZERO
	if axis.length() > 0.15:
		desired = actor.pivot.global_basis * Vector3(axis.x, 0.0, axis.y)
	else:
		desired = -actor.pivot.global_basis.z
	desired.y = 0.0
	if desired.length_squared() < 0.001:
		var model = actor.get_node_or_null("Nael")
		desired = model.global_basis.z if model else Vector3.FORWARD
		desired.y = 0.0
	desired = desired.normalized()

	# Gentle aim assist toward an enemy in front/below Nael so dive kicks land accurately.
	active_forward_speed = dive_forward_speed
	var best_dir := desired
	var best_score := 0.65 # ~49 deg cone minimum alignment
	var best_enemy: Node3D = null
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if "health" in enemy and enemy.health <= 0.0:
			continue
		var offset: Vector3 = enemy.global_position - actor.global_position
		if offset.y > 1.2 or offset.y < -12.0:
			continue
		var flat := Vector3(offset.x, 0.0, offset.z)
		var dist := flat.length()
		if dist > 7.5:
			continue
		if dist < 0.25:
			active_forward_speed = 0.0
			return desired
		var dir_to := flat / dist
		var alignment := desired.dot(dir_to)
		var score := alignment - dist * 0.025
		if alignment >= 0.65 and score > best_score:
			best_score = score
			best_dir = dir_to
			best_enemy = enemy
	if best_enemy != null:
		var offset_t: Vector3 = best_enemy.global_position - actor.global_position
		var flat_dist := Vector2(offset_t.x, offset_t.z).length()
		var drop_h := maxf(0.8, actor.global_position.y - best_enemy.global_position.y)
		var fall_time := drop_h / maxf(dive_down_speed, 1.0)
		active_forward_speed = clampf(flat_dist / maxf(fall_time, 0.08), min_target_forward_speed, max_target_forward_speed)
	return best_dir

# The cave's invisible edges share layer 4 with enemies. Keep the full
# world mask and only exempt actual enemy bodies, in both directions.
func _nearby_bodies(padding: float) -> Array[Dictionary]:
	var shape_node := actor.get_node("CollisionShape3D") as CollisionShape3D
	var capsule := shape_node.shape as CapsuleShape3D
	clearance.height = capsule.height + padding * 2.0
	clearance.radius = capsule.radius + padding
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = clearance
	query.transform = shape_node.global_transform
	query.collision_mask = actor.collision_mask
	query.exclude = [actor.get_rid()]
	return actor.get_world_3d().direct_space_state.intersect_shape(query)

func _allow_descent(delta: float) -> void:
	# Include the next motion and floor snap before move_and_slide can
	# classify a head as ground. Never disable an enemy's world collisions.
	for hit in _nearby_bodies(actor.velocity.length() * delta + actor.floor_snap_length + 0.1):
		var body := hit.collider as PhysicsBody3D
		if body == null or not body.is_in_group("enemies") or body in pass_through:
			continue
		actor.add_collision_exception_with(body)
		body.add_collision_exception_with(actor)
		pass_through.append(body)
	set_physics_process(not pass_through.is_empty())

func _physics_process(_delta: float) -> void:
	# Also runs after cancellation or recovery. Restoring while overlapping
	# can lift Naël again, especially when the launch is blocked by a wall.
	if active:
		return
	var nearby := _nearby_bodies(0.08)
	for i in range(pass_through.size() - 1, -1, -1):
		var body := pass_through[i]
		if is_instance_valid(body):
			if nearby.any(func(hit): return hit.collider == body):
				continue
			actor.remove_collision_exception_with(body)
			body.remove_collision_exception_with(actor)
		pass_through.remove_at(i)
	set_physics_process(not pass_through.is_empty())

func _exit_tree() -> void:
	for body in pass_through:
		if is_instance_valid(body):
			actor.remove_collision_exception_with(body)
			body.remove_collision_exception_with(actor)
	pass_through.clear()

func cancel() -> void:
	if not active:
		return
	active = false
	phase = ""
	elapsed = 0.0
	impact_triggered = false
	direct_hit_ids.clear()
	var model = actor.get_node_or_null("Nael")
	if model and model.animator:
		model.animator.speed_scale = 1.0

func tick(delta: float) -> bool:
	cooldown = maxf(0.0, cooldown - delta)
	if not active:
		if global_cooldown > 0.0 and actor != null and not actor._is_ui_blocking():
			var prev_cd := global_cooldown
			global_cooldown = maxf(0.0, global_cooldown - delta)
			var second_stage_remaining := maxf(0.0, global_cooldown_time - first_charge_delay)
			if not partial_charge_granted and global_cooldown <= second_stage_remaining and global_cooldown > 0.0:
				partial_charge_granted = true
				if charges < 1:
					charges = 1
					charges_changed.emit(charges, max_charges)
					partial_charge_unlocked.emit()
			if prev_cd > 0.0 and global_cooldown <= 0.0:
				charges = max_charges
				partial_charge_granted = false
				charges_changed.emit(charges, max_charges)
				fully_recharged.emit()
		return false
	if actor._is_ui_blocking() or actor.rest_state != "" or actor.swimming:
		cancel()
		return false

	elapsed += delta
	var model = actor.get_node_or_null("Nael")
	var anim: AnimationPlayer = model.animator if model else null

	if phase == "diving":
		# Hold the iconic spearhead dive pose smoothly until impact if falling from high up.
		if anim and anim.assigned_animation == CLIP_NAME:
			if anim.current_animation_position >= DIVE_HOLD_TIME:
				anim.seek(DIVE_HOLD_TIME, true)
				anim.speed_scale = 0.0

		actor.velocity.x = direction.x * active_forward_speed
		actor.velocity.z = direction.z * active_forward_speed
		actor.velocity.y = -dive_down_speed
		_allow_descent(delta)
		actor.move_and_slide()

		# Remember actual contacts along the plunge. Only the terrain can
		# start recovery, damage, launch, sound and the ground shockwave.
		for hit in _nearby_bodies(0.02):
			if hit.collider in pass_through:
				direct_hit_ids[hit.collider_id] = hit.collider
		if actor.is_on_floor():
			actor.velocity = Vector3.ZERO
			_trigger_impact()
		elif elapsed >= MAX_DIVE_DURATION:
			cancel()
			return false

		actor.was_on_floor = actor.is_on_floor()
		actor.previous_vertical_velocity = actor.velocity.y
		if actor.global_position.y < -8.0 or not actor.world_bounds.has_point(Vector2(actor.global_position.x, actor.global_position.z)):
			actor.respawn()
		return true

	if phase == "recovering":
		if not actor.is_on_floor():
			actor.velocity.y -= actor.gravity * 1.4 * delta
		else:
			actor.velocity.y = 0.0
		_allow_descent(delta)
		actor.move_and_slide()
		if actor.is_on_floor():
			actor.jumped_this_air = false
			actor.air_jump_used = false
		actor.was_on_floor = actor.is_on_floor()
		actor.previous_vertical_velocity = actor.velocity.y

		if elapsed >= landing_recovery_time:
			active = false
			phase = ""
			cooldown = cooldown_time
			if anim:
				anim.speed_scale = 1.0
				anim.play("Nael_Idle_Breathe", 0.12)
			return false
		return true

	return false

func _enemy_radius(enemy: Node) -> float:
	var cs: CollisionShape3D = enemy.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if cs and cs.shape:
		if cs.shape is CylinderShape3D or cs.shape is CapsuleShape3D or cs.shape is SphereShape3D:
			return cs.shape.radius * cs.global_transform.basis.get_scale().x
	return 0.0

func _find_direct_enemies() -> Array:
	var found: Array = []
	var body_pos := actor.global_position
	var foot_pos := body_pos + direction * 0.55
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.has_method("take_damage"):
			continue
		if "health" in enemy and enemy.health <= 0.0:
			continue
		var off_a: Vector3 = enemy.global_position - body_pos
		var off_b: Vector3 = enemy.global_position - foot_pos
		var flat_dist := minf(Vector2(off_a.x, off_a.z).length(), Vector2(off_b.x, off_b.z).length())
		var effective_dist := maxf(0.0, flat_dist - _enemy_radius(enemy))
		var height_tol := 2.8 if ("spider_scale" in enemy and enemy.spider_scale > 1.8) else 2.45
		if effective_dist <= direct_hit_radius and absf(off_a.y) <= height_tol:
			found.append(enemy)
	return found

func _trigger_impact() -> void:
	if impact_triggered:
		return
	impact_triggered = true
	phase = "recovering"
	elapsed = 0.0

	var impact_pos := actor.global_position
	var phys_mult := Progression.physical_multiplier()
	var direct_count := 0
	var aoe_count := 0
	var last_target_name := ""
	var last_dealt := 0

	# Collect any enemies right under/at Nael's landing point as direct targets too.
	for e in _find_direct_enemies():
		direct_hit_ids[e.get_instance_id()] = e

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.has_method("take_damage"):
			continue
		if "health" in enemy and enemy.health <= 0.0:
			continue
		var id := enemy.get_instance_id()
		var is_direct := direct_hit_ids.has(id)
		var offset: Vector3 = enemy.global_position - impact_pos
		var flat := Vector3(offset.x, 0.0, offset.z)
		var effective_dist := maxf(0.0, flat.length() - _enemy_radius(enemy))
		var height_tol := 3.0 if ("spider_scale" in enemy and enemy.spider_scale > 1.8) else 2.5
		if not is_direct and (effective_dist > aoe_radius or absf(offset.y) > height_tol):
			continue
		# Avoid hitting enemies behind thick walls for AoE (direct hits already made contact).
		if not is_direct:
			var ray := PhysicsRayQueryParameters3D.create(impact_pos + Vector3.UP * 0.7, enemy.global_position + Vector3.UP * 0.8, 1, [actor.get_rid()])
			var obs := actor.get_world_3d().direct_space_state.intersect_ray(ray)
			if not obs.is_empty():
				continue

		var health_before: float = enemy.health if "health" in enemy else 0.0
		var dmg := (direct_damage if is_direct else aoe_damage) * phys_mult
		var kind := "dive_kick_direct" if is_direct else "dive_kick_aoe"
		enemy.take_damage(dmg, impact_pos, kind)
		if is_direct:
			direct_count += 1
		else:
			aoe_count += 1
		last_target_name = enemy.enemy_name if "enemy_name" in enemy else "Ennemi"
		if "health" in enemy:
			last_dealt = maxi(last_dealt, int(health_before - enemy.health))

	# Switch animation straight to the heroic ground-impact compression phase!
	var model = actor.get_node_or_null("Nael")
	if model and model.animator and model.animator.has_animation(CLIP_NAME):
		var anim: AnimationPlayer = model.animator
		if anim.assigned_animation != CLIP_NAME:
			anim.play(CLIP_NAME, 0.02)
		anim.seek(LAND_START_TIME, true)
		anim.speed_scale = land_playback_speed
		if not anim.is_playing():
			anim.play()

	# Audio impact shockwave
	if impact_player and impact_sound:
		impact_player.stream = impact_sound
		impact_player.pitch_scale = randf_range(0.95, 1.05)
		impact_player.volume_db = -0.5
		impact_player.play()
	elif actor.has_method("_play_landing"):
		actor._play_landing()

	# Expanding ground shockwave VFX
	_spawn_shockwave_vfx(impact_pos)

	# Combat HUD feedback
	var total_hits := direct_count + aoe_count
	if total_hits > 0:
		actor.combat_feedback_time = 3.2
		actor.combat_ui.show()
		actor.health_label.text = Localization.tf("hud.health", [ceili(actor.health), int(actor.max_health)])
		if total_hits == 1:
			actor.attack_feedback.text = Localization.tf("hud.dive_kick_hit", [Localization.enemy_name(last_target_name), last_dealt])
		else:
			actor.attack_feedback.text = Localization.tf("hud.dive_kick_aoe", [total_hits])

func _spawn_shockwave_vfx(origin: Vector3) -> void:
	var parent_node := actor.get_tree().current_scene
	if parent_node == null:
		return
	var ring := MeshInstance3D.new()
	ring.name = "DiveKickShockwave"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(1.0, 1.0)
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float progress = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float outer = mix(0.18, 1.0, progress);
	float thickness = mix(0.28, 0.09, progress);
	float ring_mask = smoothstep(outer - thickness, outer - thickness * 0.35, r) * (1.0 - smoothstep(outer - 0.03, outer + 0.03, r));
	float core_flash = (1.0 - smoothstep(0.0, 0.55, r)) * max(0.0, 1.0 - progress * 2.4);
	float alpha = (ring_mask * 0.92 + core_flash * 0.65) * (1.0 - progress);
	vec3 col = mix(vec3(1.0, 0.72, 0.28), vec3(0.78, 0.52, 1.0), smoothstep(0.25, 0.95, r));
	ALBEDO = col;
	EMISSION = col * 2.2;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("progress", 0.0)
	ring.material_override = mat
	parent_node.add_child(ring)
	var ground_y := origin.y
	var down_ray := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.4, origin - Vector3.UP * 4.0, 1, [actor.get_rid()])
	var down_hit := actor.get_world_3d().direct_space_state.intersect_ray(down_ray)
	if not down_hit.is_empty():
		ground_y = down_hit.position.y
	ring.global_position = Vector3(origin.x, ground_y + 0.08, origin.z)
	ring.scale = Vector3.ONE * (aoe_radius * 2.0)

	var tween := ring.create_tween()
	tween.tween_method(func(v: float) -> void: mat.set_shader_parameter("progress", v), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(ring.queue_free)
