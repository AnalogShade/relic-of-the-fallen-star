extends StaticBody3D
const Access = preload("res://scripts/cave_access.gd")
const KICK_ROAR := preload("res://assets/audio/sfx/combat/ogre_kick_roar.wav")
const KICK_THUD := preload("res://assets/audio/sfx/combat/dive_kick_impact.wav")
const KICK_IMPACT := 16.0 / 24.0 # Blender frame 17, action starts at frame 1.
const GUARD_POSITION := Vector3(0, 0, 1.25)
const SLEEP_POSITION := Vector3(2.0, 0, 1.65)
const TacklePose = preload("res://scripts/ogre_tackle_pose.gd")
const WINDUP := 0.38
const DRIVE_SPEED := 9.0
const RETURN_SPEED := 4.2
const BRAKE_TIME := 0.48
@export_range(2.0, 20.0, 0.5) var dart_sight_range := 9.0
@export_range(30.0, 270.0, 5.0) var dart_sight_degrees := 160.0

var tackle_pose: TacklePose
var tackle_time := 0.0
var return_path: Array[Vector3] = []
var tackle_heading := Vector3.ZERO
var tackle_yaw := 0.0
var tackle_distance := 0.0
var tackle_probe := CapsuleShape3D.new()

var state := "guard"
var health := 1000.0
var max_health := 1000.0
var enemy_name := "Ogre gardien"
var visual: Node3D
var animator: AnimationPlayer
var roar_player: AudioStreamPlayer3D
var impact_player: AudioStreamPlayer3D
var barrier: StaticBody3D
var body_shape: CollisionShape3D
var kick_applied := false
var cooldown := 0.0
var sleep_position := SLEEP_POSITION
var guard_position := GUARD_POSITION

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("cave_guardian")
	add_to_group("enemies")
	collision_layer = 5
	collision_mask = 2
	body_shape = CollisionShape3D.new()
	body_shape.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.height = 3.4
	capsule.radius = 0.93
	body_shape.shape = capsule
	body_shape.position.y = 1.7
	add_child(body_shape)
	visual = load("res://assets/characters/ogre_guardian.glb").instantiate()
	visual.name = "Visual"
	visual.scale = Vector3.ONE * 1.95
	add_child(visual)
	animator = visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip in ["Idle_Respiration", "Walk_Relaxed", "Guardian_Sleep", "Running"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	tackle_pose = TacklePose.new()
	visual.find_children("*", "Skeleton3D", true, false)[0].add_child(tackle_pose)
	tackle_probe.height = 2.85
	tackle_probe.radius = 0.88
	animator.animation_finished.connect(_animation_finished)
	animator.play("Idle_Respiration")
	roar_player = _kick_audio(KICK_ROAR, 2.8, -4.0)
	impact_player = _kick_audio(KICK_THUD, 1.1, -3.0)
	impact_player.pitch_scale = 0.8

func _kick_audio(sound: AudioStream, height: float, gain_db: float) -> AudioStreamPlayer3D:
	var emitter := AudioStreamPlayer3D.new()
	emitter.stream = sound
	emitter.bus = &"SFX"
	emitter.position.y = height
	emitter.unit_size = 6.0
	emitter.max_distance = 25.0
	emitter.volume_db = gain_db
	emitter.max_db = gain_db
	add_child(emitter)
	return emitter

func configure(cave: Node3D) -> void:
	barrier = StaticBody3D.new()
	barrier.name = "GuardianPassage"
	cave.add_child(barrier)
	barrier.position = Vector3(0, 2.8, -1.5)
	var frame := cave.get_node_or_null("EntranceFrame") as Node3D
	if frame:
		barrier.transform = frame.transform * barrier.transform
		guard_position = frame.transform * GUARD_POSITION
		sleep_position = frame.transform * SLEEP_POSITION
		position = guard_position
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.9, 6.0, 0.65)
	shape.shape = box
	barrier.add_child(shape)
	if Access.passage_open(self): _restore_sleep()
	_settle_on_ground()

func _settle_on_ground() -> void:
	await get_tree().physics_frame
	for sleeping in [false, true]:
		var target: Vector3 = sleep_position if sleeping else guard_position
		var point: Vector3 = get_parent().to_global(target)
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.4, point - Vector3.UP * 4, 1, [get_rid(), barrier.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.normal.y > 0.5:
			target.y = get_parent().to_local(hit.position).y
		if sleeping: sleep_position = target
		else: guard_position = target
	if state == "sleeping": position = sleep_position
	elif state == "guard": position = guard_position

func passage_open() -> bool:
	return state == "sleeping"

func _restore_sleep() -> void:
	state = "sleeping"
	position = sleep_position
	animator.play("Guardian_Sleep")
	animator.advance(0)
	_open_passage()

func _open_passage() -> void:
	barrier.collision_layer = 0
	body_shape.set_deferred("disabled", true)
	remove_from_group("enemies")
	get_node("/root/QuestManager").complete_guardian_search()

func _player() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("player") as CharacterBody3D

func can_interact() -> bool:
	var player := _player()
	if not player or state not in ["guard", "sleeping"]: return false
	if get_node("/root/CabinTravel").busy: return false
	if get_node("/root/DialogueManager").is_open: return false
	if player.rest_state != "" or player.is_attacking or player.swimming: return false
	return player.global_position.distance_to(global_position) <= 4.0

func interaction_text() -> String:
	return Localization.t("npc.ogre.prompt_sleep") if state == "sleeping" else Localization.t("npc.ogre.prompt_talk")

func interact() -> void:
	if not can_interact(): return
	var dm := get_node("/root/DialogueManager")
	if state == "sleeping":
		var sleeping_pages: Array[String] = [Localization.t("npc.ogre.sleep_line")]
		dm.show_dialogue(Localization.t("npc.ogre.sleep_speaker"), Localization.t("npc.ogre.sleep_title"), sleeping_pages)
		return
	Access.remember(self, Access.MET)
	var options: Array[String] = [Localization.t("npc.ogre.choice_leave"), Localization.t("npc.ogre.choice_insist")]
	if get_node("/root/Inventory").get_item_count(Access.DART) > 0:
		options.append(Localization.t("npc.ogre.choice_darts"))
	var pages: Array[String] = [Localization.t("npc.ogre.halt")]
	dm.show_choices(Localization.t("npc.ogre.name"), Localization.t("npc.ogre.role"), pages, options, _answer)

func _answer(index: int) -> void:
	if state != "guard": return
	if index == 1:
		var dm := get_node("/root/DialogueManager")
		var pages: Array[String] = [Localization.t("npc.ogre.warn_line")]
		dm.show_dialogue(Localization.t("npc.ogre.name"), Localization.t("npc.ogre.warn_title"), pages, func():
			if is_instance_valid(self): start_kick()
		)
	elif index == 2:
		var bag := get_node("/root/Inventory")
		if bag.equipped != Access.DART: bag.toggle_equipment(Access.DART)
		bag.ui.notify(Localization.t("npc.ogre.aim_tip"))

func start_kick() -> void:
	var player := _player()
	if state != "guard" or cooldown > 0 or not player: return
	if global_position.distance_to(player.global_position) > 4.6: return
	state = "kick"
	kick_applied = false
	var direction := to_local(player.global_position)
	visual.rotation.y = atan2(direction.x, direction.z)
	animator.play("Guardian_Kick", 0.12)
	roar_player.play()

func _physics_process(delta: float) -> void:
	cooldown = maxf(0, cooldown - delta)
	if state in ["brace", "tackle", "brake", "return", "settle"]:
		_tick_tackle(delta)
		return
	if state != "kick" or kick_applied: return
	if animator.current_animation_position < KICK_IMPACT: return
	kick_applied = true
	var player := _player()
	if player and player.global_position.distance_to(global_position) <= 4.8:
		impact_player.play()
		player.receive_guardian_kick(global_position)
		Access.remember(self, Access.REPELLED)

func _can_see(player: CharacterBody3D) -> bool:
	var from := global_position + Vector3.UP * 3.0
	var to := player.global_position + Vector3.UP * 0.9
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1 | 4, [get_rid(), player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func notice_dart_release(player: CharacterBody3D) -> void:
	if state not in ["guard", "kick"]:
		return
	var offset := player.global_position - global_position
	if offset.length() > dart_sight_range:
		return
	offset.y = 0.0
	var heading := offset.normalized()
	if visual.global_basis.z.normalized().dot(heading) < cos(deg_to_rad(dart_sight_degrees * 0.5)) or not _can_see(player):
		return
	# Commit to the line of the shot. A sidestep can evade the entire rush.
	state = "brace"
	kick_applied = true
	tackle_time = 0.0
	return_path.clear()
	tackle_heading = heading
	tackle_distance = offset.length() + 0.65
	var local := global_basis.inverse() * heading
	tackle_yaw = atan2(local.x, local.z)
	animator.play("Idle_Respiration", 0.12)
	roar_player.play()

func _tick_tackle(delta: float) -> void:
	tackle_time += delta
	match state:
		"brace":
			visual.rotation.y = lerp_angle(visual.rotation.y, tackle_yaw, minf(1.0, delta * 16.0))
			tackle_pose.drive = smoothstep(0.0, WINDUP, tackle_time)
			tackle_pose.crouch = smoothstep(0.0, WINDUP * 0.76, tackle_time)
			if tackle_time >= WINDUP:
				state = "tackle"
				tackle_time = 0.0
				animator.play("Running", 0.09, DRIVE_SPEED / 8.0)
		"tackle":
			_drive_shoulder(delta)
		"brake":
			tackle_pose.thrust = 1.0 - smoothstep(0.05, 0.25, tackle_time)
			tackle_pose.crouch = move_toward(tackle_pose.crouch, 0.0, delta * 6.0)
			tackle_pose.drive = 1.0 - smoothstep(0.08, BRAKE_TIME, tackle_time)
			if tackle_time >= BRAKE_TIME:
				tackle_time = 0.0
				if return_path.is_empty():
					state = "settle"
				else:
					state = "return"
					animator.play("Running", 0.16, RETURN_SPEED / 8.0)
		"return":
			visual.rotation.y = lerp_angle(tackle_yaw, tackle_yaw + PI, smoothstep(0.0, 0.26, tackle_time))
			if tackle_time < 0.22:
				return
			# Reverse the exact successful steps. No second terrain probe can
			# strand him on a lip or a seam on the way back.
			var budget := RETURN_SPEED * delta
			while budget > 0.0 and not return_path.is_empty():
				var point := return_path.back() as Vector3
				var distance := global_position.distance_to(point)
				global_position = global_position.move_toward(point, budget)
				if distance <= budget:
					return_path.pop_back()
				budget -= distance
			if return_path.is_empty():
				state = "settle"
				tackle_time = 0.0
				animator.play("Idle_Respiration", 0.2)
		"settle":
			visual.rotation.y = rotate_toward(visual.rotation.y, 0.0, delta * 10.0)
			if tackle_time >= 0.32:
				state = "guard"
				visual.rotation.y = 0.0
				cooldown = 0.6

func _ground_step(motion: Vector3) -> Vector3:
	var point := global_position + motion
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.55, point - Vector3.UP * 0.65, 1, [get_rid()])
	var ground := get_world_3d().direct_space_state.intersect_ray(ray)
	if ground.is_empty() or ground.normal.y < 0.65:
		return global_position
	return ground.position

func _drive_shoulder(delta: float) -> void:
	var player := _player()
	tackle_pose.crouch = 1.0 - smoothstep(0.0, 0.12, tackle_time)
	tackle_pose.thrust = 1.0 - smoothstep(1.95, 3.3, tackle_distance)
	var stride := minf(tackle_distance, DRIVE_SPEED * delta * smoothstep(0.0, 0.13, tackle_time))
	var next := _ground_step(tackle_heading * stride)
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = tackle_probe
	sweep.transform.origin = global_position + Vector3.UP * 1.9
	sweep.motion = next - global_position
	sweep.collision_mask = 1 | 4
	sweep.exclude = [get_rid()]
	var blocked := next == global_position or get_world_3d().direct_space_state.cast_motion(sweep)[0] < 1.0
	if not blocked:
		return_path.append(global_position)
		global_position = next
		tackle_distance -= stride
	var contact := false
	if player:
		var offset := player.global_position - global_position
		contact = Vector2(offset.x, offset.z).length() <= 1.34 and offset.y > -0.6 and offset.y < 2.5 and _can_see(player)
		if contact and not player.dodge.avoids_damage():
			impact_player.play()
			player.receive_guardian_tackle(global_position)
			Access.remember(self, Access.REPELLED)
	if blocked or contact or tackle_distance <= 0.0:
		state = "brake"
		tackle_time = 0.0
		animator.play("Idle_Respiration", 0.24)

func _animation_finished(clip: StringName) -> void:
	if clip == "Guardian_Kick" and state == "kick":
		state = "guard"
		cooldown = 1.0
		visual.rotation.y = 0
		animator.play("Idle_Respiration", 0.25)
	elif clip == "Guardian_Drowsy" and state == "drowsy":
		state = "sitting"
		animator.play("Guardian_Sit_Sleep", 0.3)
		create_tween().tween_property(self, "position", sleep_position, 3.8).set_trans(Tween.TRANS_SINE)
	elif clip == "Guardian_Sit_Sleep" and state == "sitting":
		state = "sleeping"
		position = sleep_position
		animator.play("Guardian_Sleep", 0.25)
		_open_passage()
		get_node("/root/QuestManager").refresh_journal_ui()
		get_node("/root/Inventory").ui.notify(Localization.t("npc.ogre.asleep_notify"))

func take_damage(_amount: float, _source: Vector3, _attack_kind: String = "claw") -> void:
	# A territorial response only; no chase, death, loot or XP farming.
	if state == "guard": start_kick()

func receive_sleep_dart() -> bool:
	if state not in ["guard", "kick"]: return false
	state = "drowsy"
	kick_applied = true
	roar_player.stop()
	visual.rotation.y = 0
	# Permanent encounter resolution is committed on impact, never on a missed throw.
	Access.remember(self, Access.SEDATED)
	Inventory.clear_guardian_tool()
	animator.play("Guardian_Drowsy", 0.2)
	return true
