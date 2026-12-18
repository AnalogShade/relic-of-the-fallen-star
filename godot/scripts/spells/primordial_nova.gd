extends Node3D
## One expanding wave; gameplay and visuals share the same radius and clock.
const RADIUS := 9.0
const EXPANSION := 0.65
const LIFETIME := 1.1
const CREST := preload("res://assets/vfx/nova/astral_crest.png")
const FOAM := preload("res://assets/vfx/nova/energy_alpha_v1.png")
const RIPPLES := preload("res://assets/environment/cave_depths/cave_depths_cave_water_normal.png")
const SPRAY := preload("res://shaders/nova_spray.gdshader")
const BOUNDS := AABB(Vector3(-11,-1,-11),Vector3(22,5,22))

var damage := 95.0
var elapsed := 0.0
var struck: Dictionary = {}
var crest := ShaderMaterial.new()
var wake := ShaderMaterial.new()
var spray := ShaderMaterial.new()
var disc := MeshInstance3D.new()
var light := OmniLight3D.new()
var gesture: SkeletonModifier3D
var caster: CharacterBody3D

func _ready() -> void:
	add_to_group("primordial_novas")
	var phase := randf_range(0.0,TAU)
	# A single bent strip. Transparent edges come from the painted foam.
	var band := MeshInstance3D.new()
	band.name = "AstralCrest"
	var strip := PlaneMesh.new()
	strip.subdivide_width = 255
	strip.subdivide_depth = 9
	band.mesh = strip
	band.custom_aabb = BOUNDS
	crest.shader = preload("res://shaders/nova_crest.gdshader")
	crest.set_shader_parameter("crest",CREST)
	crest.set_shader_parameter("phase",phase)
	crest.render_priority = 1
	_prepare(band,crest)

	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	disc.mesh = plane
	disc.name = "ShallowWater"
	disc.position.y = 0.085
	wake.shader = preload("res://shaders/nova_wake.gdshader")
	wake.set_shader_parameter("foam",FOAM)
	wake.set_shader_parameter("ripples",RIPPLES)
	_prepare(disc,wake)

	# All droplet trajectories run in the vertex shader, one batch per cast.
	var motes := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = QuadMesh.new()
	batch.instance_count = 168
	for i in batch.instance_count:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
	motes.multimesh = batch
	motes.custom_aabb = BOUNDS
	spray.shader = SPRAY
	spray.set_shader_parameter("phase",phase)
	spray.render_priority = 2
	_prepare(motes,spray)

	light.light_color = Color("53e6ff")
	light.omni_range = 6.0
	light.position.y = 1.35
	add_child(light)
	_update_visuals()

func _prepare(instance: GeometryInstance3D, skin: ShaderMaterial) -> void:
	instance.material_override = skin
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func bind_caster(rig: Skeleton3D, actor: CharacterBody3D = null) -> void:
	caster = actor
	if actor and actor.is_on_floor():
		# Follow the ground at the cast point without tilting the wave or its hits.
		var normal := actor.get_floor_normal()
		var slope := Vector2(-normal.x,-normal.z) / maxf(normal.y,0.1)
		wake.set_shader_parameter("slope",slope.limit_length(0.32))
	gesture = preload("res://scripts/spells/nova_gesture.gd").new()
	rig.add_child(gesture)
	var cloth := rig.get_node_or_null("CapeMotion")
	if cloth: cloth.nova_lift = 1.0

func _exit_tree() -> void:
	if caster != null: RenderingServer.global_shader_parameter_set("nova_wave",Vector4.ZERO)
	if is_instance_valid(gesture): gesture.queue_free()

func _physics_process(delta: float) -> void:
	var bag := get_node_or_null("/root/Inventory")
	if bag and bag.is_open: return
	elapsed += delta
	var radius := RADIUS * clampf(elapsed / EXPANSION, 0, 1)
	if elapsed <= EXPANSION + delta:
		get_tree().call_group("corrupted_roots", "try_wave", global_position, radius)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(enemy) or struck.has(enemy.get_instance_id()) or not enemy.has_method("take_damage"): continue
			if "health" in enemy and enemy.health <= 0: continue
			var offset: Vector3 = enemy.global_position - global_position
			if absf(offset.y) > 3.5 or Vector2(offset.x, offset.z).length() > radius: continue
			# Solid walls stop the wave, including enemies in another room.
			var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, enemy.global_position + Vector3.UP, 1)
			if not get_world_3d().direct_space_state.intersect_ray(query).is_empty(): continue
			struck[enemy.get_instance_id()] = true
			enemy.take_damage(damage, global_position, "nova")
			if enemy is CharacterBody3D and "health" in enemy and enemy.health > 0:
				preload("res://scripts/hit_feedback.gd").hit(enemy, global_position, 18.0)
	_update_visuals()
	if elapsed >= LIFETIME: queue_free()

func _update_visuals() -> void:
	var radius := maxf(0.04, RADIUS * clampf(elapsed/EXPANSION,0.0,1.0))
	var fade := 1.0 - smoothstep(0.58,LIFETIME,elapsed)
	if is_instance_valid(caster):
		RenderingServer.global_shader_parameter_set("nova_wave",Vector4(global_position.x,global_position.z,radius,fade))
		if is_instance_valid(gesture) and (caster.is_attacking or caster.dodge.active or caster.health <= 0 or caster.trip_remaining > 0.0):
			gesture.queue_free()
			gesture = null
	disc.scale = Vector3(2.24*radius,1.0,2.24*radius)
	wake.set_shader_parameter("radius",radius)
	for skin in [crest,wake,spray]:
		skin.set_shader_parameter("age",elapsed)
		skin.set_shader_parameter("fade",fade)
	crest.set_shader_parameter("radius",radius)
	spray.set_shader_parameter("radius",radius)
	light.light_energy = (1.0-smoothstep(0.05,0.56,elapsed))*1.35
	if is_instance_valid(gesture):
		gesture.set_time(elapsed)
		if elapsed >= 0.60:
			gesture.queue_free()
			gesture = null
