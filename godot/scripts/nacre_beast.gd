extends CharacterBody3D
## The two custodians are freed when the stolen needle detaches.
signal freed(kind: String)

const Feedback := preload("res://scripts/hit_feedback.gd")
const CRAB := preload("res://assets/enemies/nacre/Tourteau.glb")
const RAY := preload("res://assets/enemies/nacre/Raie.glb")
const SWISH := preload("res://assets/audio/sfx/combat/griffe_whoosh_07_vent_tranchant.wav")
const SWOOP := preload("res://assets/audio/sfx/combat/dive_kick_whoosh.wav")
const SNAP_CONTACT := 0.75
const DIVE_DURATION := 0.70
const RANGE := 19.0

enum State { WATCH, SEEK, SNAP, GATHER, DIVE, REST, RECOIL, FREE }
var state := State.WATCH
var kind := "crab"
var enemy_name := "Tourteau de verre"
var max_health := 145.0
var health := 145.0
var home: Vector3
var player: CharacterBody3D
var visual: Node3D
var animator: AnimationPlayer
var health_label := Label3D.new()
var cue := AudioStreamPlayer3D.new()
var collider := CollisionShape3D.new()
var clock := 0.0
var cooldown := 0.0
var label_time := 0.0
var heading := Vector3.FORWARD
var dash_speed := 0.0
var hit_done := false
var flying := false
var altitude := 1.65
var _ground_ray := PhysicsRayQueryParameters3D.new()
var _up := Vector3.UP
var _yaw := PI

func _ready() -> void:
	flying = kind == "ray"
	home = global_position
	player = get_tree().get_first_node_in_group("player")
	collision_layer = 4
	collision_mask = 1 if flying else 3
	floor_constant_speed = true
	floor_snap_length = 0.45
	_ground_ray.collision_mask = 1
	if flying:
		enemy_name = "Raie d’éclipse"
		max_health = 175.0
		health = max_health
		motion_mode = MOTION_MODE_FLOATING
		global_position.y += altitude
		var sphere := SphereShape3D.new()
		sphere.radius = 0.66
		collider.shape = sphere
	else:
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.78
		capsule.height = 1.75
		collider.shape = capsule
		collider.position.y = 0.875
	collider.name = "CollisionShape3D"
	add_child(collider)
	visual = (RAY if flying else CRAB).instantiate()
	visual.rotation.y = PI
	if not flying: visual.position.y = -0.045
	add_child(visual)
	animator = visual.get_node("AnimationPlayer")
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in animator.get_animation_list():
		if clip in ["Idle", "Scuttle", "Glide"]:
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	health_label.font_size = 30
	health_label.outline_size = 8
	health_label.position.y = 1.65 if flying else 2.74
	health_label.hide()
	add_child(health_label)
	cue.bus = &"SFX"
	cue.stream = SWOOP if flying else SWISH
	cue.unit_size = 5.0
	cue.max_distance = 28.0
	cue.volume_db = -5.0
	add_child(cue)
	add_to_group("enemies")
	_enter(State.WATCH)
	animator.advance(0)

func _enter(next: State) -> void:
	state = next
	clock = 0.0
	var clip := "Glide" if flying else "Idle"
	match state:
		State.SEEK:
			if not flying: clip = "Scuttle"
		State.SNAP, State.GATHER:
			clip = "Gather" if flying else "Snap"
			hit_done = false
		State.DIVE:
			clip = "Dive"
			cue.play()
		State.REST:
			cooldown = 0.3
		State.RECOIL:
			clip = "Recoil"
		State.FREE:
			clip = "Settle" if flying else "Collapse"
	if animator.current_animation != clip:
		animator.play(clip, 0.095)

func _clear_path() -> bool:
	var sight := PhysicsRayQueryParameters3D.create(collider.global_position, player.global_position + Vector3.UP * 0.48, 1)
	return get_world_3d().direct_space_state.intersect_ray(sight).is_empty()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or Inventory.is_open or DialogueManager.is_open or QuestManager.is_journal_open or CabinTravel.busy:
		return
	clock += delta
	cooldown -= delta
	label_time -= delta
	var d := player.global_position - global_position
	var flat := Vector3(d.x, 0, d.z)
	var distance := flat.length()
	velocity.x = 0.0
	velocity.z = 0.0
	if state != State.FREE and state != State.WATCH and (home.distance_to(player.global_position) > RANGE + 4.0 or global_position.distance_to(home) > RANGE):
		global_position = home + Vector3.UP * (altitude if flying else 0.04)
		Feedback.clear_recoil(self)
		velocity = Vector3.ZERO
		heading = Vector3.FORWARD
		_yaw = PI
		label_time = 0.0
		_enter(State.WATCH)
		return
	match state:
		State.WATCH:
			if d.length_squared() < (196.0 if flying else 144.0) and _clear_path():
				_enter(State.SEEK)
		State.SEEK:
			heading = flat.normalized() if distance > 0.05 else heading
			if distance <= (9.5 if flying else 2.05) and cooldown <= 0.0 and _clear_path():
				dash_speed = clampf((distance + 1.45) / DIVE_DURATION, 5.0, 16.0)
				_enter(State.GATHER if flying else State.SNAP)
			else:
				var speed := 4.35 if flying else 2.75
				velocity.x = heading.x * speed
				velocity.z = heading.z * speed
		State.SNAP:
			# Match the close of the animated upper jaw. The aim is already locked.
			if clock >= 0.56 and clock - delta < 0.56: cue.play()
			if not hit_done and clock >= SNAP_CONTACT:
				hit_done = true
				if distance < 2.52 and absf(d.y) < 1.75 and flat.normalized().dot(heading) > 0.53 and _clear_path():
					player.take_damage(19.0, global_position)
			if clock >= 1.20: _enter(State.REST)
		State.GATHER:
			if clock >= 0.90: _enter(State.DIVE)
		State.DIVE:
			velocity.x = heading.x * dash_speed
			velocity.z = heading.z * dash_speed
			if not hit_done and distance <= 1.48 and absf(d.y) < 1.3 and _clear_path():
				hit_done = true
				player.take_damage(24.0, global_position - heading)
			if clock >= DIVE_DURATION: _enter(State.REST)
		State.REST:
			if clock >= (1.8 if flying else 0.72): _enter(State.SEEK)
		State.RECOIL:
			if clock >= 0.40: _enter(State.REST)
		State.FREE:
			if clock >= 1.35:
				visual.scale = Vector3.ONE * maxf(0.001, 1.0 - smoothstep(1.35, 1.95, clock))
			if clock >= 2.0:
				queue_free()
				return
	if flying:
		_hover(delta)
	else:
		velocity.y = -0.5 if is_on_floor() else velocity.y - 24.0 * delta
	Feedback.apply_recoil(self, delta)
	move_and_slide()
	if not flying and is_on_floor(): _up = get_floor_normal()
	# Finish turning during the warning, even if approached from behind.
	_yaw = lerp_angle(_yaw, atan2(heading.x, heading.z), minf(1.0, delta * 14.0))
	visual.basis = Basis(Quaternion(Vector3.UP, _up)) * Basis(Vector3.UP, _yaw)
	animator.advance(delta)
	_update_label()

func _hover(delta: float) -> void:
	var target := altitude
	if state == State.GATHER: target = 2.43
	elif state == State.DIVE: target = 1.02
	elif state in [State.REST, State.RECOIL, State.FREE]: target = 0.83
	_ground_ray.from = global_position + Vector3.UP * 2.0
	_ground_ray.to = global_position - Vector3.UP * 8.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ground_ray)
	if hit.is_empty(): return
	var floor_y: float = maxf(0.0, hit.position.y)
	var normal: Vector3 = hit.normal
	if normal.y < 0.80 or floor_y == 0: normal = Vector3.UP
	_up = _up.slerp(normal, minf(1.0, delta * 12.0)).normalized()
	# Lead the height correction uphill without adding any more ray casts.
	var climb := maxf(0.0, -(velocity.x * normal.x + velocity.z * normal.z) / normal.y)
	var desired := floor_y + target + climb / 15.0
	velocity.y = clampf((desired - global_position.y)*15, -9.0, 5.0)

func _update_label() -> void:
	var warning := state == State.GATHER or (state == State.SNAP and not hit_done)
	health_label.visible = state != State.FREE and (warning or label_time > 0)
	if not health_label.visible: return
	health_label.modulate = Color("ff934e") if warning else Color("ffe5b0")
	health_label.text = Localization.t("nacre.dive" if flying else "nacre.snap") if warning else Localization.tf(
		"enemy.hp", [Localization.enemy_name(enemy_name), ceili(health), int(max_health)])

func take_damage(amount: float, source: Vector3, _kind := "claw") -> void:
	if health <= 0 or amount <= 0: return
	health = maxf(0, health - amount)
	label_time = 4.0
	Feedback.hit(self, source, 2.8)
	if health <= 0:
		_enter(State.FREE)
		collider.set_deferred("disabled", true)
		health_label.hide()
		remove_from_group("enemies")
		Progression.reward_enemy(self, 70 if flying else 55)
		freed.emit(kind)
	elif state not in [State.SNAP, State.GATHER, State.DIVE, State.REST, State.RECOIL]:
		_enter(State.RECOIL)
