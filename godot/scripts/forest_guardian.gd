extends CharacterBody3D
## The crystal loses its hold before the guardian runs out of life.
signal yielded

const HitFeedback = preload("res://scripts/hit_feedback.gd")
const YIELD_HEALTH := 100.0
const ARENA_RADIUS := 15.0
const COMBO := &"Triple_Combo_Attack"
# Contact frames in the 30 fps source clip. Use playback time so a speed
# change or a paused inventory never separates a hit from the animation.
const CONTACTS := [0.67, 1.56, 2.37]
const SLAM_RADIUS := 5.15

enum State { WAIT, CHASE, ATTACK, FALL, REST }
var state := State.WAIT
var enemy_name := "Gardien de la forêt"
var max_health := 500.0
var health := max_health
var home: Vector3
var player: CharacterBody3D
var strike := 0
@onready var animator := $Visual.find_child("AnimationPlayer", true, false) as AnimationPlayer

func _ready() -> void:
	home = global_position
	player = get_tree().get_first_node_in_group("player")
	for clip in [&"Idle", &"Running", &"Rest", &"SpeakLeft", &"SpeakRight"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animator.animation_finished.connect(_animation_finished)
	if QuestManager.is_objective_completed("forest_guardian", "weaken"):
		health = YIELD_HEALTH
		_disarm()
		_rest()
		if QuestManager.is_quest_completed("forest_guardian"):
			soothe()
	else:
		add_to_group("enemies")
		animator.play("Idle")

func _inside_arena() -> bool:
	return is_instance_valid(player) and player.global_position.distance_to(home) <= ARENA_RADIUS

func fighting() -> bool:
	return state == State.CHASE or state == State.ATTACK

func _physics_process(delta: float) -> void:
	if state >= State.FALL: return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if not player: return
	var blocked := Inventory.is_open or DialogueManager.is_open or QuestManager.is_journal_open
	animator.speed_scale = 0.0 if blocked else 1.0
	if blocked: return
	if not _inside_arena():
		if fighting():
			state = State.WAIT
			global_position = home
			velocity = Vector3.ZERO
			health = max_health
			$Warning.hide()
			animator.play("Idle", 0.2)
		return
	if state == State.WAIT:
		state = State.CHASE
		Inventory.ui.notify(Localization.t("guardian.call"))
	var offset := player.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	var heading := offset.normalized()
	var speed := 0.0
	if state == State.CHASE:
		rotation.y = lerp_angle(rotation.y, atan2(heading.x, heading.z), minf(1.0, delta * 10.0))
		if distance <= 3.65:
			state = State.ATTACK
			strike = 0
			animator.play(COMBO, 0.15)
		else:
			if animator.current_animation != &"Running":
				animator.play("Running", 0.18, 0.76)
			speed = 6.2
	elif state == State.ATTACK:
		var time := animator.current_animation_position
		if time < 0.34 or (time > 0.82 and time < 1.24):
			rotation.y = lerp_angle(rotation.y, atan2(heading.x, heading.z), minf(1.0, delta * 7.0))
		# Two short advancing steps replace the clip's baked forward travel.
		if distance > 2.1 and ((time > 0.9 and time < 1.5) or (time > 1.7 and time < 2.2)):
			speed = 3.0
		if strike == 2 and not $Warning.visible:
			$Warning.show()
			$Warning.position.y = 0.25
			if is_on_floor():
				$Warning.global_basis = Basis(Quaternion(Vector3.UP, get_floor_normal()))
		if strike < CONTACTS.size() and time >= CONTACTS[strike]:
			_strike(strike, distance, heading)
			strike += 1
	velocity.x = basis.z.x * speed
	velocity.z = basis.z.z * speed
	velocity.y = -0.5 if is_on_floor() else velocity.y - 25.0 * delta
	move_and_slide()

func _strike(index: int, distance: float, heading: Vector3) -> void:
	if index == 2:
		$Warning.hide()
		$Impact.play()
		if distance > SLAM_RADIUS: return
	else:
		$Sweep.play()
		if distance > 4.0 or basis.z.dot(heading) < 0.25: return
	if absf(player.global_position.y - global_position.y) > 2.8: return
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.8,
			player.global_position + Vector3.UP, 1)
	if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		player.take_damage(26.0 if index == 2 else 16.0, global_position)

func take_damage(amount: float, source: Vector3, _kind := "claw") -> void:
	if state >= State.FALL or amount <= 0.0 or not _inside_arena(): return
	HitFeedback.hit(self, source, 0.0)
	health = maxf(YIELD_HEALTH, health - amount)
	if health > YIELD_HEALTH: return
	state = State.FALL
	_disarm()
	animator.speed_scale = 1.0
	# A slight turn as he loses his footing keeps Naël beside the fallen body
	# even when the last hit was directly in front of him.
	var local_player := to_local(player.global_position)
	var angle := atan2(local_player.x, local_player.z)
	if absf(angle) < 0.65:
		var turn := angle - (0.65 if angle >= 0.0 else -0.65)
		create_tween().tween_property(self, "rotation:y", rotation.y + turn, 0.52).set_trans(Tween.TRANS_SINE)
	animator.play("Yield", 0.22)
	$Impact.play()
	yielded.emit()

func _disarm() -> void:
	if is_in_group("enemies"): remove_from_group("enemies")
	collision_layer = 0
	$CollisionShape3D.set_deferred("disabled", true)
	$Warning.hide()
	velocity = Vector3.ZERO
	set_physics_process(false)

func _animation_finished(clip: StringName) -> void:
	if clip == COMBO and state == State.ATTACK:
		state = State.CHASE
	elif clip == &"Yield":
		_rest()

func _rest() -> void:
	state = State.REST
	animator.play("Rest", 0.12)
	# Follow the actual slope of the clearing where the last blow landed.
	var ground := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position - Vector3.UP * 2, 1))
	if ground and ground.normal.y > 0.85:
		var tilt := Quaternion(Vector3.UP, ground.normal)
		var target := tilt * global_basis.get_rotation_quaternion()
		create_tween().tween_property(self, "quaternion", target, 0.24)
	$CrystalLight.position = Vector3(0, 1.65, -2.9)
	$CrystalLight.light_energy = 0.75

func face_listener(listener: Node3D) -> float:
	var side := 1.0 if to_local(listener.global_position).x >= 0.0 else -1.0
	animator.play("SpeakLeft" if side > 0.0 else "SpeakRight", 0.85)
	return side

func finish_speaking() -> void:
	animator.play("Rest", 1.15)
	soothe()

func soothe() -> void:
	$CrystalLight.light_color = Color("a4ffdb")
	$CrystalLight.light_energy = 0.7
