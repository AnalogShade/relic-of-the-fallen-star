extends Node
## Shared combat states. Locomotion/patrol remain in each enemy's script.
## Animation slots use exact AnimationPlayer names and can be set on each enemy.
signal action_started(action: String)
const Temperaments = preload("res://scripts/combat_temperaments.gd")
const HitFeedback = preload("res://scripts/hit_feedback.gd")
var temperament := "equilibre"
var profile: Dictionary
var rng := RandomNumberGenerator.new()
var rhythm := 1.0
var flee_cooldown := 0.0
var flee_blocked := 0.0

var actor
var kind := "bandit"
var phase := ""
var remaining := 0.0
var elapsed := 0.0
var aggression := 0.0
var posture := 0.0
var stagger_guard := 0.0
var dodge_cooldown := 1.0
var special_cooldown := 0.0
var direction := Vector3.ZERO
var attack_direction := Vector3.FORWARD
var heavy := false
var counter := false
var counter_window := 0.0
var follow_up := ""
var hit_done := false
var saw_player_attack := false
var dodge_delay := -1.0
var dodge_side := 1.0
var knockdown_duration := 0.0
var knockdown_tilt := 0.0
var status_label: Label3D
var pose: SkeletonModifier3D
var entrance: RefCounted
var flinch: Tween
var last_side := 1.0

func setup(body, archetype: String) -> void:
	actor = body
	kind = archetype
	rng.seed = actor.behavior_seed if actor.behavior_seed != 0 else hash(str(actor.get_path()))
	temperament = actor.temperament
	if temperament == "auto":
		temperament = Temperaments.AUTOMATIC[rng.randi_range(0, Temperaments.AUTOMATIC.size() - 1)]
	profile = Temperaments.PROFILES.get(temperament, Temperaments.PROFILES["equilibre"])
	# Stable per-instance nuance in auto mode; explicit profiles remain predictable.
	rhythm = rng.randf_range(0.92, 1.08) if actor.temperament == "auto" else 1.0
	name = "Combat"
	status_label = Label3D.new()
	status_label.name = "CombatStatus"
	status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	status_label.font_size = 27
	status_label.outline_size = 7
	status_label.position = actor.health_label.position + Vector3.UP * 0.38
	actor.add_child(status_label)
	status_label.hide()
	pose = preload("res://scripts/enemy_pose.gd").new()
	pose.kind = kind
	var rig: Skeleton3D = actor.visual.find_child("Skeleton3D", true, false)
	rig.add_child(pose)

func _home() -> Vector3:
	return actor.home if kind == "bandit" else actor.home_position

func _target_valid() -> bool:
	return is_instance_valid(actor.player) and actor.player.global_position.distance_to(_home()) < actor.leash_radius and actor.global_position.distance_to(_home()) < actor.leash_radius

func _flat_target() -> Vector3:
	var offset: Vector3 = actor.player.global_position - actor.global_position
	offset.y = 0.0
	return offset

func _face(dir: Vector3) -> void:
	if dir.length_squared() > 0.001 and actor.visual:
		actor.visual.rotation.y = atan2(dir.x, dir.z)

func _enter(next: String, duration: float, text: String, color := Color.WHITE) -> void:
	phase = next
	actor.state = next
	remaining = duration
	elapsed = 0.0
	status_label.text = text
	status_label.modulate = color
	status_label.visible = not text.is_empty()
	_play_action(next, duration)
	action_started.emit(next)

func _play_action(action: String, duration: float) -> void:
	var anim: AnimationPlayer = actor.animator
	if anim == null: return
	anim.speed_scale = 1.0
	var clip: String = actor.combat_animations.get(action, "")
	if not clip.is_empty() and anim.has_animation(clip):
		anim.play(clip, 0.08)
		return
	# Existing attacks are retimed so their authored impact matches the wind-up.
	if action == "windup":
		var impact := 0.375
		if kind == "bandit": clip = "Punch"
		elif kind == "spider":
			clip = actor.attack_anim_name
			impact = actor.ATTACK_HIT_TIME
		else:
			for candidate in anim.get_animation_list():
				if actor._clean_anim_name(candidate) == "attaque": clip = candidate
		if anim.has_animation(clip):
			anim.play(clip, 0.08, impact / maxf(duration, 0.01))
			return
	# A stopped attack cannot visually continue after being interrupted.
	if action == "knockdown":
		if kind == "bandit" and anim.has_animation("Death_Fall_Back"):
			anim.play("Death_Fall_Back", 0.06, 1.35)
		else:
			anim.stop()
			if kind == "golem": actor._play_anim("rest_position")
			elif kind == "spider": actor._play_anim(actor.walk_anim_name, 0.08, 0.0)
			else: actor._play("Idle")
		return
	if action in ["stagger", "dodge", "retreat", "flee", "charge_windup", "charge", "recover"]:
		anim.stop()
		if kind == "bandit": actor._play("Running" if action in ["charge", "flee"] else "Idle")
		elif kind == "golem": actor._play_anim("marche" if action in ["charge", "flee"] else "rest_position")
		else: actor._play_anim(actor.walk_anim_name, 0.08, 1.0 if action in ["dodge", "retreat", "charge", "flee"] else 0.0)

func start_attack(is_counter := false) -> void:
	if not _target_valid():
		_reset()
		return
	counter = is_counter or counter_window > 0.0
	counter_window = 0.0
	heavy = kind == "golem" or aggression >= float(profile.charge)
	hit_done = false
	attack_direction = _flat_target().normalized()
	_face(attack_direction)
	var windup := 0.5
	if kind == "golem": windup = 0.9
	elif kind == "spider": windup = 0.65
	if counter: windup *= 0.85
	windup *= float(profile.windup) * rhythm
	_enter("windup", windup, Localization.t("enemy.status.counter") if counter else (Localization.t("enemy.status.heavy") if heavy else Localization.t("enemy.status.attack")), Color(1, 0.65, 0.2))

func tick(delta: float) -> bool:
	if entrance and entrance.tick(delta):
		return true
	aggression = maxf(0.0, aggression - delta * float(profile.decay))
	posture = maxf(0.0, posture - delta * 7.0)
	stagger_guard = maxf(0.0, stagger_guard - delta)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	special_cooldown = maxf(0.0, special_cooldown - delta)
	counter_window = maxf(0.0, counter_window - delta)
	flee_cooldown = maxf(0.0, flee_cooldown - delta)
	if phase == "knockdown":
		actor.velocity.x = 0.0
		actor.velocity.z = 0.0
		remaining -= delta
		elapsed += delta
		_update_knockdown_visual()
		if remaining <= 0.0:
			_clear_knockdown_visual()
			if _target_valid():
				_reset()
			else:
				phase = ""
				actor.state = "idle"
				status_label.hide()
		return true
	if not _target_valid():
		if not phase.is_empty(): _reset()
		aggression = 0.0
		dodge_delay = -1.0
		status_label.hide()
		return false
	var offset := _flat_target()
	var attacking: bool = actor.player.get("is_attacking") == true
	# Perceive the beginning of a swing, then react after 180 ms, never on impact.
	if phase.is_empty() and actor.state == "chase" and attacking and not saw_player_attack and dodge_cooldown <= 0.0 and kind != "golem" and offset.length() < 3.2 and actor._clear_sight(actor.player):
		if rng.randf() < float(profile.dodge): dodge_delay = 0.18 * rhythm
	saw_player_attack = attacking
	if dodge_delay >= 0.0:
		dodge_delay -= delta
		if dodge_delay <= 0.0:
			dodge_delay = -1.0
			if phase.is_empty(): _evade("dodge")
	if phase.is_empty():
		if actor.state == "chase" and aggression >= float(profile.charge) and special_cooldown <= 0.0 and offset.length() < 7.0 and actor._clear_sight(actor.player):
			heavy = true
			hit_done = false
			attack_direction = offset.normalized()
			_face(attack_direction)
			_enter("charge_windup", 0.75 if kind == "golem" else 0.55, Localization.t("enemy.status.fury_charge"), Color(1, 0.25, 0.2))
		else: return false
	actor.velocity.x = 0.0
	actor.velocity.z = 0.0
	remaining -= delta
	elapsed += delta
	match phase:
		"windup":
			# Only the first half tracks: sidestepping the committed attack works.
			if remaining > elapsed:
				attack_direction = offset.normalized()
				_face(attack_direction)
			if remaining <= 0.0:
				_enter("strike", 0.16, Localization.t("enemy.status.strike"), Color(1, 0.3, 0.2))
				_strike()
		"strike":
			if remaining <= 0.0: _recover()
		"recover":
			if remaining <= 0.0: _reset()
		"stagger":
			_move(direction, 1.8 * maxf(0.0, 1.0 - elapsed / 0.22), delta)
			if remaining <= 0.0:
				if not follow_up.is_empty():
					var next := follow_up
					follow_up = ""
					_evade(next)
				else: _reset()
		"dodge", "retreat":
			_move(direction, 5.2 if kind == "spider" else 3.6, delta)
			if remaining <= 0.0:
				counter_window = 1.8
				if offset.length() <= actor.attack_range + 0.5: start_attack(true)
				else: _reset()
		"flee":
			var away := -offset.normalized()
			# Try side routes when cornered; never run indefinitely into a wall.
			var escaped := false
			for angle in [0.0, 0.8, -0.8, 1.3, -1.3]:
				var escape_dir := away.rotated(Vector3.UP, angle)
				if _escape_clear(escape_dir) and _move(escape_dir, 3.0 if kind == "golem" else 4.8, delta):
					_face(escape_dir)
					escaped = true
					break
			flee_blocked = 0.0 if escaped else flee_blocked + delta
			if remaining <= 0.0 or offset.length() > 7.0 or flee_blocked > 0.25:
				_reset()
		"charge_windup":
			if remaining <= 0.0:
				aggression = 0.0
				special_cooldown = 5.0
				_enter("charge", 0.65, Localization.t("enemy.status.charge"), Color(1, 0.25, 0.2))
		"charge":
			_move(attack_direction, 6.0 if kind == "golem" else 8.0, delta)
			if offset.length() <= actor.attack_range + 0.25:
				_strike()
				_recover()
			elif remaining <= 0.0 or actor.is_on_wall(): _recover()
	return true

func _strike() -> void:
	if hit_done or not _target_valid(): return
	hit_done = true
	var offset: Vector3 = actor.player.global_position - actor.global_position
	var flat := Vector3(offset.x, 0, offset.z)
	if flat.length() > actor.attack_range + 0.35 or absf(offset.y) > 1.4: return
	if flat.length() > 0.05 and attack_direction.dot(flat.normalized()) < 0.45: return
	if actor._clear_sight(actor.player) and actor.player.has_method("take_damage"):
		actor.player.take_damage(actor.damage * (1.35 if heavy else 1.0), actor.global_position)

func _recover() -> void:
	var duration := 1.05 if kind == "golem" else (0.55 if kind == "spider" else 0.7)
	_enter("recover", duration * float(profile.recovery) * rhythm, Localization.t("enemy.status.opening"), Color(0.35, 1, 0.65))

func _clear_knockdown_visual() -> void:
	if actor and actor.visual:
		actor.visual.rotation.x = 0.0
		actor.visual.rotation.z = 0.0
	if actor and actor.animator:
		actor.animator.speed_scale = 1.0

func _update_knockdown_visual() -> void:
	var anim: AnimationPlayer = actor.animator
	if kind == "bandit" and anim and anim.assigned_animation == "Death_Fall_Back":
		var hold_pos := maxf(0.2, anim.current_animation_length * 0.72)
		if remaining > 0.35:
			if anim.current_animation_position >= hold_pos:
				anim.seek(hold_pos, true)
				anim.pause()
		else:
			if actor.visual:
				actor.visual.rotation.z = 0.0
			if not anim.is_playing():
				actor._play("Idle")
		if actor.visual and remaining > 0.35:
			actor.visual.rotation.z = sin(elapsed * 18.0) * 0.05
		return
	if actor and actor.visual:
		var recover_window := 0.35
		var tilt := knockdown_tilt
		if elapsed < 0.16:
			tilt *= elapsed / 0.16
		elif remaining < recover_window:
			tilt *= clampf(remaining / recover_window, 0.0, 1.0)
		actor.visual.rotation.x = tilt
		actor.visual.rotation.z = sin(elapsed * 20.0) * (0.09 if remaining > recover_window else 0.0)

func _reset() -> void:
	_clear_knockdown_visual()
	phase = ""
	follow_up = ""
	actor.state = "chase"
	status_label.hide()
	if actor.animator: actor.animator.speed_scale = 1.0
	if kind == "spider": actor.attack_cooldown = float(profile.rest) * rhythm
	else: actor.cooldown = float(profile.rest) * rhythm

func _evade(action: String) -> void:
	if action == "flee":
		flee_cooldown = 6.0
		flee_blocked = 0.0
		counter_window = 0.0
		_enter("flee", 1.4, Localization.t("enemy.status.flee"), Color(0.5, 0.8, 1))
		return
	var toward := _flat_target().normalized()
	dodge_side *= -1.0
	direction = toward.cross(Vector3.UP) * dodge_side
	if action == "retreat": direction = (-toward + direction * 0.4).normalized()
	dodge_cooldown = (2.0 if kind == "spider" else 3.2) * float(profile.evade_cooldown) * rhythm
	_enter(action, 0.28, Localization.t("enemy.status.dodge") if action == "dodge" else Localization.t("enemy.status.retreat"), Color(0.5, 0.8, 1))

func _escape_clear(dir: Vector3) -> bool:
	var origin: Vector3 = actor.global_position + Vector3.UP * 0.6
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 1.5, 1, [actor.get_rid()])
	return actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _move(dir: Vector3, speed: float, delta: float) -> bool:
	if speed <= 0.0: return false
	var step := dir * speed * delta
	var destination: Vector3 = actor.global_position + step
	if destination.distance_to(_home()) > actor.leash_radius - 0.5: return false
	# The caller's move_and_slide sweeps the collider, allowing a lateral escape
	# even when touching the player. Ground probing prevents stepping off cliffs.
	var query := PhysicsRayQueryParameters3D.create(destination + dir * 0.5 + Vector3.UP * 0.5, destination + dir * 0.5 - Vector3.UP * 1.2, 1, [actor.get_rid()])
	if actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty(): return false
	actor.velocity.x = dir.x * speed
	actor.velocity.z = dir.z * speed
	return true

func receive_hit(amount: float, source: Vector3, attack_kind: String) -> float:
	if entrance:
		entrance.interrupt(source)
	_react(source, attack_kind)
	var dealt := amount * (float(profile.opening) if phase == "recover" else 1.0)
	aggression = minf(100.0, aggression + float(profile.anger))
	var health_after: float = actor.health - dealt
	var frightened: bool = flee_cooldown <= 0.0 and float(profile.flee_health) > 0.0 and health_after > 0.0 and (health_after / actor.max_health <= float(profile.flee_health) or rng.randf() < float(profile.flee_chance))
	posture += 60.0 if attack_kind == "fireball" else 25.0
	dodge_delay = -1.0
	if attack_kind in ["dive_kick_direct", "dive_kick_aoe"]:
		var is_direct := attack_kind == "dive_kick_direct"
		posture = 0.0
		stagger_guard = 0.8 if kind == "golem" else 0.4
		hit_done = true
		follow_up = ""
		var launch_y := (3.2 if kind == "golem" else 6.4) if is_direct else (2.4 if kind == "golem" else 5.4)
		var push_h := (4.5 if kind == "golem" else 8.5) if is_direct else (5.5 if kind == "golem" else 11.2)
		var stun_time := (1.25 if kind == "golem" else 2.2) if is_direct else (0.85 if kind == "golem" else 1.65)
		knockdown_duration = stun_time
		knockdown_tilt = -0.35 if kind == "golem" else (-0.85 if kind == "spider" else -0.45)
		HitFeedback.launch(actor, source, push_h, launch_y, 0.45)
		var away: Vector3 = actor.global_position - source
		away.y = 0.0
		if away.length_squared() > 0.001:
			_face(-away.normalized())
		_enter("knockdown", stun_time, Localization.t("enemy.status.stunned") if is_direct else Localization.t("enemy.status.launched"), Color(1.0, 0.85, 0.25) if is_direct else Color(0.75, 0.9, 1.0))
		return dealt
	# Damage always lands. Resistance prevents infinite interruption, not damage.
	var threshold := 55.0 if kind == "golem" else 25.0
	if posture >= threshold and stagger_guard <= 0.0:
		posture = 0.0
		stagger_guard = 1.4 if kind == "golem" else 1.0
		direction = actor.global_position - source
		direction.y = 0.0
		direction = direction.normalized()
		follow_up = ("dodge" if kind == "spider" else "retreat") if kind != "golem" else ""
		if temperament == "agressif": follow_up = ""
		if frightened: follow_up = "flee"
		hit_done = true
		_enter("stagger", 0.75 if kind == "golem" else 0.23, Localization.t("enemy.status.staggered") if kind == "golem" else Localization.t("enemy.status.interrupted"), Color(0.6, 0.85, 1))
	elif frightened and phase != "flee":
		_evade("flee")
	elif phase.is_empty():
		actor.state = "chase"
		status_label.text = Localization.tf("enemy.status.armor", [int(posture), int(threshold)]) if kind == "golem" else Localization.t("enemy.status.riposte")
		status_label.modulate = Color(1, 0.65, 0.2)
		status_label.show()
	return dealt

func _react(source: Vector3, attack_kind: String) -> void:
	if flinch: flinch.kill()
	pose.hit = 0.0
	var impulse: Vector3 = (actor.global_position - source) * Vector3(1, 0, 1)
	var local: Vector3 = actor.visual.global_basis.orthonormalized().inverse() * impulse.normalized()
	pose.away = local if not local.is_zero_approx() else Vector3.FORWARD
	last_side = signf(local.x) if absf(local.x) > 0.28 else -last_side
	pose.side = last_side
	# A visual response even on armoured hits. Leave interruption, launch and
	# recovery entirely to the combat state machine.
	if attack_kind.begins_with("dive_kick"): return
	var power := 1.18 if attack_kind in ["nova", "fireball"] else 0.83
	var duration := 0.43 if kind == "golem" else (0.23 if kind == "spider" else 0.31)
	flinch = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flinch.tween_property(pose, "hit", power, duration * 0.19)
	flinch.tween_property(pose, "hit", -power * 0.15, duration * 0.5)
	flinch.tween_property(pose, "hit", 0.0, duration * 0.31)

func collapse(hold: float, fade_time: float) -> void:
	if flinch: flinch.kill()
	pose.hit = 0
	_clear_knockdown_visual()
	actor.velocity = Vector3.ZERO
	actor.set_physics_process(false)
	HitFeedback.clear_recoil(actor)
	actor.remove_from_group("enemies")
	actor.collision_layer = 0
	actor.collision_mask = 0
	actor.get_node("CollisionShape3D").set_deferred("disabled", true)
	actor.health_label.hide()
	status_label.hide()
	actor.attack_audio_player.stop()
	_settle_on_ground()
	var anim: AnimationPlayer = actor.animator
	anim.clear_queue()
	anim.speed_scale = 1.0
	var duration := 1.1
	# Use the incoming direction for the roll, with a separate random draw
	# from the AI stream so identical attacks don't always give the same fall.
	match kind:
		"bandit":
			pose.death = ["back", "side", "knees"].pick_random()
			anim.play("Death_Fall_Back" if pose.death == "back" else "Idle", 0.08)
		"spider":
			pose.death = ["over", "fold"].pick_random()
			actor._play_anim(actor.walk_anim_name, 0.08, 0.35)
			duration = 0.84
		"golem":
			pose.death = ["crush", "side"].pick_random()
			actor._play_anim("rest_position", 0.10)
			duration = 1.24
	if pose.death == "back":
		await anim.animation_finished
	# Bind the whole sequence to the body. Leaving the room mid-fall must
	# cancel the delayed burst and cleanup along with its owner.
	var fall := create_tween()
	if pose.death != "back":
		fall.tween_property(pose, "fall", 1.0, duration)
		if kind == "golem":
			fall.parallel().tween_callback(burst.bind(actor.custom_scale)).set_delay(duration * 0.78)
		fall.tween_callback(anim.pause)
	fall.tween_interval(hold)
	if fade_time > 0.0:
		for mesh in actor.visual.find_children("*", "GeometryInstance3D", true, false):
			fall.parallel().tween_property(mesh, "transparency", 1.0, fade_time).set_delay(hold)
	fall.tween_callback(actor.queue_free)

func _settle_on_ground() -> void:
	# Physics stops on the fatal frame, sometimes mid-launch or balanced on
	# the uphill rim of a wide collider. Land the visual along the slope.
	var start: Vector3 = actor.global_position + Vector3.UP * 0.32
	var ray := PhysicsRayQueryParameters3D.create(start, start - Vector3.UP*12, 1, [actor.get_rid()])
	var ground: Dictionary = actor.get_world_3d().direct_space_state.intersect_ray(ray)
	if ground.is_empty() or ground.normal.y < 0.62: return
	var delta_y: float = ground.position.y - actor.global_position.y
	var landing := create_tween().set_parallel(true)
	var length := clampf(sqrt(absf(delta_y) * 0.1), 0.22, 0.78)
	landing.tween_property(actor.visual, "position:y", delta_y, length).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var tilt := Quaternion(Vector3.UP, ground.normal.normalized())
	landing.tween_property(actor.visual, "quaternion", tilt * actor.visual.quaternion, length)

func burst(size: float, at := Vector3.INF) -> void:
	# Chips of rock / clods of earth follow a short ballistic arc.
	var chips := CPUParticles3D.new()
	var shard := PrismMesh.new()
	shard.size = Vector3(0.125, 0.075, 0.092) * size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("72625e") if kind == "golem" else Color("624734")
	shard.material = mat
	chips.mesh = shard
	chips.amount = 23
	chips.lifetime = 0.63
	chips.one_shot = true
	chips.explosiveness = 0.94
	chips.direction = Vector3.UP
	chips.spread = 74
	chips.initial_velocity_min = 1.45
	chips.initial_velocity_max = 3.65
	chips.angular_velocity_min = -480
	chips.angular_velocity_max = 480
	chips.scale_amount_min = 0.38
	chips.position.y = 0.19 * size
	actor.add_child(chips)
	chips.top_level = true
	if at.is_finite(): chips.global_position = at + Vector3.UP * 0.16
	chips.finished.connect(chips.queue_free)
	chips.restart()
