extends Node3D
## The wave stays at the impact point. The rising light follows Naël.
const RADIUS := 4.0
const WAVE_HEIGHT := -0.22
const ELITE_DAMAGE_FRACTION := 0.10
const EXPANSION := 0.42
const SHAKE_TIME := 0.24
const CHIME := preload("res://assets/audio/sfx/character/level_up.ogg")

var wave := MeshInstance3D.new()
var motes := MultiMeshInstance3D.new()
var light := OmniLight3D.new()
var sound := AudioStreamPlayer.new()
var elapsed := 0.0
var targets: Array[Node] = []
var camera: Camera3D
var base_offset: Vector2

func _ready() -> void:
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * (RADIUS * 2.2)
	wave.mesh = disc
	wave.top_level = true
	_setup_mesh(wave, preload("res://shaders/level_up_wave.gdshader"))

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = QuadMesh.new()
	batch.instance_count = 96
	batch.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 6, 4))
	motes.multimesh = batch
	_setup_mesh(motes, preload("res://shaders/level_up_motes.gdshader"))

	light.position.y = 1.35
	light.light_color = Color("ffcc74")
	light.omni_range = 5.0
	add_child(light)
	sound.bus = "SFX"
	sound.stream = CHIME
	sound.volume_db = -5.0
	add_child(sound)
	_start()

func _setup_mesh(node: GeometryInstance3D, shader: Shader) -> void:
	var material := ShaderMaterial.new()
	material.shader = shader
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func replay() -> void:
	if elapsed > EXPANSION: _start()

func _start() -> void:
	camera = get_parent().arm.get_node_or_null("Camera3D")
	if camera:
		base_offset = Vector2(camera.h_offset, camera.v_offset)
	elapsed = 0.0
	# An enemy spawned after the level was earned wasn't part of the encounter.
	targets.clear()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		# The ogre and lake monster have scripted encounters and no combat controller.
		if not "combat" in enemy or enemy.is_queued_for_deletion() or enemy.health <= 0.0: continue
		if "corrupted_carapace" in enemy and enemy.corrupted_carapace: continue
		if _in_range(enemy.global_position - global_position, RADIUS):
			targets.append(enemy)
	wave.global_position = global_position + Vector3.UP * WAVE_HEIGHT
	sound.play()
	_animate(0.0)

func _physics_process(delta: float) -> void:
	var radius := RADIUS * (1.0 - pow(1.0 - minf((elapsed + delta) / EXPANSION, 1.0), 2.0))
	# Leave the clock inside EXPANSION until the last hit has awarded its XP.
	if elapsed < EXPANSION:
		_hit_enemies(radius)
		if elapsed + delta >= EXPANSION: targets.clear()
	elapsed += delta
	_animate(radius)
	if elapsed >= 2.7: queue_free()

func _in_range(offset: Vector3, radius: float) -> bool:
	return absf(offset.y) <= 2.0 and Vector2(offset.x, offset.z).length_squared() <= radius * radius

func _hit_enemies(radius: float) -> void:
	var origin := wave.global_position - Vector3.UP * WAVE_HEIGHT
	for i in range(targets.size() - 1, -1, -1):
		var enemy := targets[i]
		if not is_instance_valid(enemy) or not enemy.is_inside_tree() or enemy.is_queued_for_deletion(): continue
		if enemy.health <= 0.0 or not enemy.is_in_group("enemies"): continue
		if not _in_range(enemy.global_position - origin, radius): continue
		targets.remove_at(i)
		var ray := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.6, enemy.global_position + Vector3.UP * 0.6, 1)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
		var elite: bool = ("golem_type" in enemy and enemy.golem_type.to_lower() == "grand") \
			or ("spider_scale" in enemy and enemy.spider_scale > 1.8)
		enemy.take_damage(enemy.max_health * ELITE_DAMAGE_FRACTION if elite else enemy.health, origin, "level_up")

func _animate(radius: float) -> void:
	wave.visible = elapsed < 1.6
	wave.material_override.set_shader_parameter("age", elapsed)
	wave.material_override.set_shader_parameter("front", radius / (RADIUS * 1.1))
	motes.visible = elapsed < 2.0
	motes.material_override.set_shader_parameter("age", elapsed)
	light.light_energy = 4.2 * exp(-elapsed * 6.0) + 0.85 * (1.0 - smoothstep(0.25, 1.45, elapsed))
	light.visible = elapsed < 1.45
	if is_instance_valid(camera) and elapsed < SHAKE_TIME:
		var strength := 0.032 * pow(1.0 - elapsed / SHAKE_TIME, 2.0)
		if get_parent().fireball_aiming: strength = 0.0
		camera.h_offset = base_offset.x + strength * sin(elapsed * 87.0)
		camera.v_offset = base_offset.y + strength * sin(elapsed * 114.0)
	elif camera:
		_restore_camera()

func _restore_camera() -> void:
	if is_instance_valid(camera):
		camera.h_offset = base_offset.x
		camera.v_offset = base_offset.y
	camera = null

func _exit_tree() -> void:
	_restore_camera()
