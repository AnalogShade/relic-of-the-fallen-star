extends CharacterBody3D
## Éline la Fermière : vit à la fermette de la plaine du château.
## Déplacement ping-pong dans la cour avec évitement d'obstacles par raycasts et anti-blocage.
## Propose la quête de récolte du blé, offre une part de blé doré et débloque la fermette.

const QUEST_ID := "wheat_harvest"
const REQUIRED_SHEAVES := 6
const BONUS_WHEAT_REWARD := 4
const QUEST_XP_REWARD := 60
const TALK_PROXIMITY := 3.6
const RESUME_DISTANCE := 4.8
const OBSTACLE_LOOKAHEAD := 1.25
const CAPSULE_CLEARANCE_RADIUS := 0.34
const PROGRESS_CHECK_WINDOW := 0.75
const PROGRESS_MIN_DISTANCE := 0.24

@export var walk_speed := 0.82
@export var active_distance := 55.0

@onready var visual := $Visual
var animator: AnimationPlayer

var player: Node3D
var waypoints: Array[Vector3] = []
var current_wp := 0
var patrol_dir := 1
var pause_timer := 2.4
var stuck_timer := 0.0
var progress_timer := 0.0
var progress_anchor := Vector3.ZERO
var is_talking := false
var is_engaged := false
var walk_clip: StringName = &""
var idle_clip: StringName = &""
var quest_marker: Label3D
var marker_time := 0.0

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("farmer_npc")
	visual.attached.connect(_attach_model)
	visual.detached.connect(_detach_model)
	_setup_quest_marker()
	if waypoints.is_empty():
		waypoints = [global_position]

func set_patrol_points(points: Array[Vector3]) -> void:
	if points.is_empty():
		return
	waypoints = points
	current_wp = 1 if points.size() > 1 else 0
	patrol_dir = 1
	global_position = points[0]
	progress_anchor = global_position
	progress_timer = 0.0
	if points.size() > 1:
		var look := points[1] - points[0]
		look.y = 0.0
		if look.length_squared() > 0.01:
			visual.rotation.y = atan2(look.x, look.z)

func _detach_model() -> void:
	animator = null
	walk_clip = &""
	idle_clip = &""

func _attach_model(model: Node3D) -> void:
	for mesh in model.find_children("*", "GeometryInstance3D", true, false):
		mesh.visibility_range_end = active_distance + 12.0
		mesh.visibility_range_end_margin = 6.0
	animator = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not animator:
		return
	for clip in animator.get_animation_list():
		var s := str(clip)
		if "Walk" in s or "walk" in s:
			walk_clip = clip
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		elif "Idle" in s or "idle" in s:
			idle_clip = clip
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if idle_clip != &"":
		animator.play(idle_clip)
	elif walk_clip != &"":
		animator.play(walk_clip)
		animator.speed_scale = 0.0

func _setup_quest_marker() -> void:
	quest_marker = Label3D.new()
	quest_marker.name = "QuestMarker"
	quest_marker.text = "!"
	quest_marker.font_size = 112
	quest_marker.pixel_size = 0.0062
	quest_marker.modulate = Color("ffd35b")
	quest_marker.outline_modulate = Color("30200d")
	quest_marker.outline_size = 14
	quest_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	quest_marker.shaded = false
	quest_marker.visibility_range_end = active_distance
	quest_marker.position.y = 2.15
	add_child(quest_marker)
	_update_quest_marker()

static func get_picked_count() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return 0
	var inv := tree.root.get_node_or_null("/root/Inventory")
	if inv == null:
		return 0
	return int(inv.collected.get("quest/wheat_harvest/picked", 0))

static func is_farmhouse_unlocked() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	var inv := tree.root.get_node_or_null("/root/Inventory")
	if inv and bool(inv.collected.get("quest/wheat_harvest/farmhouse_unlocked", false)):
		return true
	var qm := tree.root.get_node_or_null("/root/QuestManager")
	return qm != null and qm.is_quest_completed(QUEST_ID)

func _update_quest_marker() -> void:
	if not quest_marker:
		return
	var qm = get_node_or_null("/root/QuestManager")
	if qm == null or is_talking:
		quest_marker.visible = false
		return
	if qm.is_quest_completed(QUEST_ID):
		quest_marker.visible = false
	elif not qm.is_quest_active(QUEST_ID):
		quest_marker.text = "!"
		quest_marker.modulate = Color("ffd35b")
		quest_marker.visible = true
	elif get_picked_count() >= REQUIRED_SHEAVES:
		quest_marker.text = "?"
		quest_marker.modulate = Color("7ce89e")
		quest_marker.visible = true
	else:
		quest_marker.visible = false

func _process(delta: float) -> void:
	marker_time += delta
	if quest_marker and animator:
		quest_marker.position.y = 2.15 + sin(marker_time * 2.6) * 0.10
		_update_quest_marker()

func _play_clip(clip: StringName, speed := 1.0) -> void:
	if not animator or clip == &"":
		return
	if animator.current_animation != clip:
		animator.play(clip, 0.25)
	animator.speed_scale = speed

func _play_idle() -> void:
	if idle_clip != &"":
		_play_clip(idle_clip, 1.0)
	elif walk_clip != &"":
		_play_clip(walk_clip, 0.0)

func _reset_progress_tracker() -> void:
	progress_anchor = global_position
	progress_timer = 0.0

func _is_dir_clear(dir: Vector3, dist: float) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var flat_dir := Vector3(dir.x, 0.0, dir.z)
	if flat_dir.length_squared() < 0.0001:
		return true
	flat_dir = flat_dir.normalized()
	var side := Vector3(-flat_dir.z, 0.0, flat_dir.x)
	var exclude := [get_rid()]
	# Probe capsule width (center + both shoulders) at low and chest heights to avoid clipping edges/fences/posts
	for h: float in [0.45, 1.10]:
		for lat: float in [0.0, CAPSULE_CLEARANCE_RADIUS, -CAPSULE_CLEARANCE_RADIUS]:
			var origin: Vector3 = global_position + Vector3(0.0, h, 0.0) + side * lat
			var query := PhysicsRayQueryParameters3D.create(origin, origin + flat_dir * dist, collision_mask)
			query.exclude = exclude
			if not space.intersect_ray(query).is_empty():
				return false
	return true

func _steer_around_obstacles(desired: Vector3) -> Vector3:
	if _is_dir_clear(desired, OBSTACLE_LOOKAHEAD):
		return desired
	# Probe progressively wider angles left and right to glide smoothly past posts, bales, or walls
	for deg in [28.0, 56.0, 84.0]:
		var rad := deg_to_rad(deg)
		var left := desired.rotated(Vector3.UP, rad).normalized()
		var right := desired.rotated(Vector3.UP, -rad).normalized()
		var left_ok := _is_dir_clear(left, OBSTACLE_LOOKAHEAD * 0.92)
		var right_ok := _is_dir_clear(right, OBSTACLE_LOOKAHEAD * 0.92)
		if left_ok and right_ok:
			return left if patrol_dir > 0 else right
		if left_ok:
			return left
		if right_ok:
			return right
	return Vector3.ZERO

func _advance_waypoint() -> void:
	if waypoints.size() <= 1:
		return
	var next_idx := current_wp + patrol_dir
	if next_idx >= waypoints.size() or next_idx < 0:
		patrol_dir *= -1
		next_idx = clampi(current_wp + patrol_dir, 0, waypoints.size() - 1)
	current_wp = next_idx

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D

	var dist_player := INF
	if is_instance_valid(player):
		dist_player = global_position.distance_to(player.global_position)

	# Cover the mesh's 6 m visibility margin and the third-person camera arm.
	visual.update_distance(dist_player if not is_talking else 0.0, active_distance + 28.0)
	if dist_player > active_distance + 12.0 and not is_talking:
		velocity = Vector3.ZERO
		_play_idle()
		return

	if is_talking or dist_player <= TALK_PROXIMITY:
		is_engaged = true
	elif is_engaged and dist_player > RESUME_DISTANCE:
		is_engaged = false

	if is_engaged and is_instance_valid(player):
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = -0.5 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		stuck_timer = 0.0
		_reset_progress_tracker()
		var to_player := player.global_position - global_position
		to_player.y = 0.0
		if to_player.length_squared() > 0.02:
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(to_player.x, to_player.z), minf(delta * 5.0, 1.0))
		_play_idle()
		return

	if waypoints.size() <= 1 or pause_timer > 0.0:
		pause_timer = maxf(0.0, pause_timer - delta)
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = -0.5 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		stuck_timer = 0.0
		_reset_progress_tracker()
		_play_idle()
		return

	var target := waypoints[current_wp]
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() < 0.45:
		_advance_waypoint()
		pause_timer = 3.2
		stuck_timer = 0.0
		_reset_progress_tracker()
		velocity.x = 0.0
		velocity.z = 0.0
		_play_idle()
		return

	var heading := _steer_around_obstacles(to_target.normalized())
	if heading == Vector3.ZERO:
		# Fully blocked: immediately stop walking and pause cleanly in Idle, then reverse along safe path
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = -0.5 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		patrol_dir *= -1
		_advance_waypoint()
		pause_timer = 2.4
		stuck_timer = 0.0
		_reset_progress_tracker()
		_play_idle()
		return

	velocity.x = heading.x * walk_speed
	velocity.z = heading.z * walk_speed
	velocity.y = -0.5 if is_on_floor() else velocity.y - 18.0 * delta
	var before := global_position
	move_and_slide()
	var delta_xz := Vector2(global_position.x - before.x, global_position.z - before.z)
	var moved := delta_xz.length()
	var heading_2d := Vector2(heading.x, heading.z).normalized()
	var forward_moved := delta_xz.dot(heading_2d)
	var expected_step := walk_speed * delta

	var hit_wall := false
	for ci in range(get_slide_collision_count()):
		if absf(get_slide_collision(ci).get_normal().y) < 0.7:
			hit_wall = true
			break

	var stalled_by_progress := false
	progress_timer += delta
	if progress_timer >= PROGRESS_CHECK_WINDOW:
		var net_moved := Vector2(global_position.x - progress_anchor.x, global_position.z - progress_anchor.z).length()
		if net_moved < PROGRESS_MIN_DISTANCE:
			stalled_by_progress = true
		_reset_progress_tracker()

	var obstructed := stalled_by_progress or (forward_moved < expected_step * 0.45) or (hit_wall and forward_moved < expected_step * 0.65)
	if not obstructed:
		stuck_timer = 0.0
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(heading.x, heading.z), minf(delta * 4.5, 1.0))
		if walk_clip != &"":
			_play_clip(walk_clip, clampf(moved / maxf(expected_step, 0.001), 0.45, 1.05))
	else:
		# Blocked or scraping a collider: stop walking animation immediately instead of walking in place
		velocity.x = 0.0
		velocity.z = 0.0
		_play_idle()
		stuck_timer += delta
		if stalled_by_progress or stuck_timer >= 0.25:
			patrol_dir *= -1
			_advance_waypoint()
			pause_timer = 2.2
			stuck_timer = 0.0
			_reset_progress_tracker()

func can_interact() -> bool:
	var cabin = get_node_or_null("/root/CabinTravel")
	if cabin and cabin.busy:
		return false
	var dlg = get_node_or_null("/root/DialogueManager")
	if dlg and dlg.is_open:
		return false
	if not is_instance_valid(player):
		return false
	return global_position.distance_to(player.global_position) <= TALK_PROXIMITY

func interaction_text() -> String:
	return Localization.t("npc.farmer.prompt")

func _build_dialogue_payload(kind: String, picked: int) -> Dictionary:
	var speaker := Localization.t("npc.farmer.name")
	match kind:
		"after":
			return {"speaker": speaker, "title": Localization.t("npc.farmer.after.title"), "pages": [Localization.t("npc.farmer.after.p1")]}
		"complete":
			return {"speaker": speaker, "title": Localization.t("npc.farmer.complete.title"), "pages": [Localization.t("npc.farmer.complete.p1"), Localization.t("npc.farmer.complete.p2")]}
		"intro":
			return {"speaker": speaker, "title": Localization.t("npc.farmer.intro.title"), "pages": [Localization.t("npc.farmer.intro.p1"), Localization.t("npc.farmer.intro.p2")]}
		_:
			return {"speaker": speaker, "title": Localization.t("npc.farmer.progress.title"), "pages": [Localization.tf("npc.farmer.progress.p1", [picked, REQUIRED_SHEAVES])]}

func interact() -> void:
	if not can_interact():
		return
	var qm = get_node_or_null("/root/QuestManager")
	var dm = get_node_or_null("/root/DialogueManager")
	var inv = get_node_or_null("/root/Inventory")
	if not qm or not dm:
		return

	is_talking = true
	var picked := get_picked_count()

	var kind := "progress"
	var on_done := func(): is_talking = false

	if qm.is_quest_completed(QUEST_ID):
		kind = "after"
	elif picked >= REQUIRED_SHEAVES:
		kind = "complete"
		if not qm.is_quest_active(QUEST_ID):
			qm.start_quest(QUEST_ID)
			qm.complete_objective(QUEST_ID, 0)
			qm.complete_objective(QUEST_ID, 1)
		on_done = func():
			is_talking = false
			if inv:
				inv.collected["quest/wheat_harvest/farmhouse_unlocked"] = true
				if inv.add_item("wheat", BONUS_WHEAT_REWARD) and inv.ui:
					inv.ui.notify("+ %d  %s" % [BONUS_WHEAT_REWARD, inv.get_item_name("wheat")])
			qm.complete_objective(QUEST_ID, 1)
			qm.complete_objective(QUEST_ID, 2)
			qm.complete_quest(QUEST_ID)
			var prog = get_node_or_null("/root/Progression")
			if prog and prog.has_method("add_xp"):
				prog.add_xp(QUEST_XP_REWARD)
	elif not qm.is_quest_active(QUEST_ID):
		kind = "intro"
		on_done = func():
			is_talking = false
			qm.start_quest(QUEST_ID)
			qm.complete_objective(QUEST_ID, 0)

	var provider := func() -> Dictionary: return _build_dialogue_payload(kind, picked)
	var payload: Dictionary = provider.call()
	var pages: Array[String] = []
	for p in payload.pages:
		pages.append(str(p))
	dm.show_dialogue(str(payload.speaker), str(payload.title), pages, on_done, provider)
