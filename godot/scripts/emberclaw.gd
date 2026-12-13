extends CharacterBody3D
## Scorpion des sables. Les actions exportées restent en place, le corps gère le déplacement.
const FIRE := preload("res://scenes/emberclaw_fire.tscn")
const Feedback := preload("res://scripts/hit_feedback.gd")
const RELEASE := 18.0 / 30.0 # Marqueur Blender à l'image 19, première image à 1.
const AIM_LOCK := 0.38
const WALK_SPEED := 1.28 / (20.0 / 30.0) # Vitesse du cycle avant mise à l'échelle.
const MELEE_CLIPS := [&"Melee/PincerLeft", &"Melee/PincerRight", &"Melee/TailSweep"]
const PINCER_IMPACT := 0.42
const SWEEP_START := 0.62
const SWEEP_END := 0.81

@export var enemy_name := "Scorpion des sables"
@export var max_health := 95.0
@export var damage := 18.0
@export var experience_reward := 35
@export var melee_distance := 4.5
@export var detection_radius := 17.0
@export var attack_range := 12.0
@export var leash_radius := 23.0
@export var chase_speed := 2.35
@export var attack_interval := 3.1

@onready var visual: Node3D = $Visual
const VISIBLE_RANGE := 100.0
@onready var _model := $Visual/Scorpion
var animator: AnimationPlayer
var skeleton: Skeleton3D
var _tip := -1
@onready var _radius: float = $CollisionShape3D.shape.radius
@onready var _size: float = $Visual/Scorpion.scale.x
@onready var _walk_speed := WALK_SPEED * _size
@onready var home := global_position
@onready var health := max_health
var player: Node3D
var state := "idle"
var _forward := Vector3.BACK
var _aim := Vector3.ZERO
var _charge: Node3D
var _time := 0.0
var _cooldown := 0.0
var _label_time := 0.0
var _returning := false
var _up := Vector3.UP
var _next_melee := 0
var _impact_pending := false
var _tail: Array[int] = []
var _grounded_at := Vector3.INF

func _ready() -> void:
	_forward = global_basis.z.normalized()
	_model.attached.connect(_attach_model)
	_model.detached.connect(_detach_model)

func _detach_model() -> void:
	animator = null
	skeleton = null
	_tail.clear()

func _attach_model(model: Node3D) -> void:
	animator = model.get_node("AnimationPlayer")
	skeleton = model.get_node("Emberclaw/Skeleton3D")
	_tip = skeleton.find_bone("EmberSocket")
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.add_animation_library(&"Melee", preload("res://assets/enemies/emberclaw/melee.tres"))
	for bone in ["Tail_01", "Tail_02", "Tail_03", "Tail_04", "Tail_05", "Tail_06", "Tail_07", "Stinger", "EmberSocket"]:
		_tail.append(skeleton.find_bone(bone))
	for clip in [&"Walk", &"Idle"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_play(&"Idle")

func _play(clip: StringName, speed := 1.0) -> void:
	if not animator:
		return
	if animator.current_animation != clip:
		animator.play(clip, 0.085)
		animator.advance(0.0)
	animator.speed_scale = speed

func _physics_process(delta: float) -> void:
	var inventory := get_node_or_null("/root/Inventory")
	if inventory and inventory.is_open:
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	var distance := global_position.distance_to(player.global_position) if is_instance_valid(player) else INF
	var can_unload := state == "idle" and _label_time <= 0.0 and is_instance_valid(player)
	_model.update_distance(distance if can_unload else 0.0, VISIBLE_RANGE)
	if state == "idle" and distance > 45.0 and is_on_floor() and _label_time <= 0.0:
		visible = distance < VISIBLE_RANGE or not is_instance_valid(player)
		return
	visible = true
	_label_time -= delta
	$Health.visible = _label_time > 0.0
	_cooldown -= delta
	_time += delta
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = -0.5 if is_on_floor() else velocity.y - 25.0 * delta
	if state == "dead":
		animator.advance(delta)
		if _time >= 3.5:
			queue_free()
		return
	if state == "fire" and is_instance_valid(_charge) and _in_melee_range():
		_cancel_charge()
		_cooldown = 0.0
		state = "idle"
	if state in ["hit", "fire", "pincer", "sweep"] and not animator.is_playing():
		state = "idle"
	if state in ["idle", "walk"]:
		_decide(distance, delta)
	elif state == "fire" and _time < AIM_LOCK and is_instance_valid(player):
		_aim = player.global_position + Vector3.UP * 0.66
		_turn(_aim - global_position, delta)
	Feedback.apply_recoil(self, delta)
	_move_on_terrain()
	if is_on_floor():
		_up = _up.slerp(get_floor_normal(), minf(1.0, delta * 10.0))
		# Compense le bord du cylindre en pente.
		visual.position.y = -_radius * Vector2(_up.x, _up.z).length() / _up.y
	visual.global_basis = Basis.looking_at(_forward.slide(_up).normalized(), _up, true)
	if animator:
		animator.advance(delta)
	if state in ["pincer", "sweep"] and _impact_pending:
		_update_melee(delta)
	if is_instance_valid(_charge):
		_charge.global_position = skeleton.global_transform * skeleton.get_bone_global_pose(_tip).origin
		var progress := animator.current_animation_position / RELEASE
		_charge.set_charge(smoothstep(0.0, 1.0, progress))
		if progress >= 0.9999:
			_charge.reparent(get_parent(), true)
			_charge.launch(_charge.global_position, _aim, damage)
			_charge = null

func _move_on_terrain() -> void:
	# A planted cylinder covers dozens of triangles. Keep the last floor contact
	# on immutable terrain only. Turning, breathing and firing move the visual,
	# while walking, knockback, falling and teleports always run the full sweep.
	if is_on_floor() and global_position == _grounded_at and velocity == Vector3.DOWN * 0.5:
		velocity = Vector3.ZERO
		return
	# On gentle slopes, follow the tangent at the same walking speed. Pushing
	# into the sand each frame causes several redundant cylinder sweeps.
	var uphill := false
	if state == "walk" and is_on_floor() and not is_on_wall() and velocity.y == -0.5:
		var normal := get_floor_normal()
		if normal.y > 0.9 and get_meta("hit_recoil_time", 0.0) <= 0.0:
			velocity.y = 0.0
			var speed := velocity.length()
			velocity.y = -normal.dot(velocity) / normal.y
			velocity = velocity.normalized() * speed
			uphill = velocity.y > 0.0
	_grounded_at = Vector3.INF
	move_and_slide()
	# An uphill velocity suppresses Godot's automatic ground snap at a crest.
	if uphill and not is_on_floor():
		apply_floor_snap()
	if not is_on_floor() or get_slide_collision_count() != 1:
		return
	var floor_body := get_slide_collision(0).get_collider() as StaticBody3D
	if floor_body and floor_body.get_parent().name.begins_with("Terrain"):
		_grounded_at = global_position

func _turn(offset: Vector3, delta: float) -> void:
	offset.y = 0.0
	if offset.length_squared() < 0.0001:
		return
	var angle := _forward.signed_angle_to(offset.normalized(), Vector3.UP)
	_forward = _forward.rotated(Vector3.UP, clampf(angle, -delta * 5.0, delta * 5.0))

func _in_melee_range() -> bool:
	if not is_instance_valid(player):
		return false
	var offset := player.global_position - global_position
	return offset.slide(_up).length() <= melee_distance and absf(offset.dot(_up)) < 2.5

func _decide(distance: float, delta: float) -> void:
	var back := home - global_position
	back.y = 0.0
	if back.length() >= leash_radius or distance > detection_radius + 4.0:
		_returning = true
	if back.length() < 0.45:
		_returning = false
	var move := Vector3.ZERO
	if not _returning and distance <= detection_radius:
		var target := player.global_position + Vector3.UP * 0.66
		var offset := target - global_position
		offset.y = 0.0
		_turn(offset, delta)
		var clear := _can_see(target)
		var facing := _forward.dot(offset.normalized())
		var ready_to_strike := clear and _cooldown <= 0.0 and facing > 0.96
		if _in_melee_range():
			if clear and facing > 0.7 and offset.length() > 1.85 * _size + 0.2:
				move = _forward
			elif ready_to_strike:
				_start_melee()
				return
		elif ready_to_strike and distance <= attack_range:
			state = "fire"
			_time = 0.0
			_aim = target
			_cooldown = attack_interval
			_play(&"Fire")
			_charge = FIRE.instantiate()
			add_child(_charge)
			return
		elif distance > attack_range * 0.8 and clear:
			move = _forward
	elif back.length() >= 0.45:
		_turn(back, delta)
		move = _forward * 0.64
	if move.is_zero_approx():
		state = "idle"
		_play(&"Idle")
	else:
		state = "walk"
		velocity.x = move.x * chase_speed
		velocity.z = move.z * chase_speed
		_play(&"Walk", move.length() * chase_speed / _walk_speed)

func _can_see(target: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * _radius, target, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _start_melee() -> void:
	var clip: StringName = MELEE_CLIPS[_next_melee]
	_next_melee = (_next_melee + 1) % MELEE_CLIPS.size()
	state = "sweep" if clip == &"Melee/TailSweep" else "pincer"
	_time = 0.0
	_impact_pending = true
	_cooldown = 2.55 if state == "sweep" else 1.42
	_play(clip)

func _update_melee(delta: float) -> void:
	var sweep := state == "sweep"
	var impact := SWEEP_START if sweep else PINCER_IMPACT
	var time := animator.current_animation_position
	if time >= impact - 0.17 and time - delta < impact - 0.17:
		$Swing.pitch_scale = 0.62 if sweep else 0.92
		$Swing.play()
	if time < impact or not is_instance_valid(player):
		return
	# La pince frappe une fois. La queue balaie un arc pendant le demi-tour.
	_impact_pending = sweep and time < SWEEP_END
	var offset := player.global_position - global_position
	var flat := offset.slide(_up)
	if absf(offset.dot(_up)) > _size * 0.8 + 0.55:
		return
	if sweep:
		if not _tail_reaches(flat):
			return
	elif flat.length() > 2.1 * _size + 0.32 or _forward.dot(flat.normalized()) < 0.78:
		return
	if not _can_see(player.global_position + Vector3.UP * 0.66):
		return
	_impact_pending = false
	if player.has_method("receive_scorpion_hit"):
		player.receive_scorpion_hit(damage, global_position, sweep)
	elif player.has_method("take_damage"):
		player.take_damage(damage, global_position)

func _tail_reaches(flat: Vector3) -> bool:
	# Projection des segments animés dans le plan du sol, y compris sur les dunes.
	var previous := Vector3.ZERO
	for bone in _tail:
		var joint := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		var point := (joint - global_position).slide(_up)
		if bone != _tail[0]:
			var nearest := Geometry3D.get_closest_point_to_segment(flat, previous, point)
			if nearest.distance_to(flat) <= 0.32 + 0.24 * _size:
				return true
		previous = point
	return false

func _cancel_charge() -> void:
	if is_instance_valid(_charge):
		_charge.queue_free()
		_charge = null

func take_damage(amount: float, source: Vector3, _kind := "claw") -> void:
	if health <= 0.0 or amount <= 0.0:
		return
	_model.update_distance(0.0, VISIBLE_RANGE)
	_cancel_charge()
	_impact_pending = false
	Feedback.hit(self, source, 5.0)
	health = maxf(health - amount, 0.0)
	_time = 0.0
	if health <= 0.0:
		state = "dead"
		_label_time = 0.0
		$Health.hide()
		$CollisionShape3D.set_deferred("disabled", true)
		Progression.reward_enemy(self, experience_reward)
		_play(&"Death")
		return
	state = "hit"
	_label_time = 4.5
	$Health.text = Localization.tf("enemy.hp", [Localization.enemy_name(enemy_name), ceili(health), int(max_health)])
	animator.stop(true)
	_play(&"Hit")

