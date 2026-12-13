extends Node3D
## Chargé sur le dard puis détaché. La trajectoire est fixe dès le lâcher.
const FIRE := preload("res://shaders/emberclaw_fire.gdshader")
@export var speed := 12.5
@export var damage := 18.0
var direction := Vector3.ZERO
var age := 0.0
var impacted := false
var _trails: Array[CPUParticles3D] = []
var _sweep := PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = 0.19
	_sweep.shape = sphere
	_sweep.collision_mask = 1 | 2
	set_charge(0.0)

func set_charge(progress: float) -> void:
	$Core.scale = Vector3.ONE * maxf(0.001, progress * 0.85)
	$Glow.light_energy = progress * 1.8

func launch(origin: Vector3, target: Vector3, amount: float) -> void:
	global_position = origin
	damage = amount
	direction = origin.direction_to(target)
	if direction.is_zero_approx():
		direction = Vector3.DOWN
	$Launch.play()
	$Core.scale = Vector3.ONE
	_trails.append(_particles("Flammes", 64, 0.27, 0.68, 1.35))
	_trails.append(_particles("Fumee", 16, 0.46, 0.85, 1.1))
	_trails.append(_particles("Braises", 36, 0.42, 0.071, 3.9))

func _particles(label: String, count: int, duration: float, size: float, speed_max: float, burst := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = label
	p.local_coords = false
	p.emitting = false
	p.one_shot = burst
	p.explosiveness = 0.94 if burst else 0.0
	p.amount = count
	p.lifetime = duration
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.13
	p.spread = 180.0
	p.direction = Vector3.UP
	p.gravity = Vector3.DOWN * 6.0 if burst else Vector3.UP * 3.2
	p.initial_velocity_min = speed_max * 0.35
	p.initial_velocity_max = speed_max
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.25
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.7))
	curve.add_point(Vector2(0.23, 1.0))
	curve.add_point(Vector2(1, 0.06))
	p.scale_amount_curve = curve
	var seeds := Gradient.new()
	seeds.colors = PackedColorArray([Color.BLACK, Color.WHITE])
	p.color_initial_ramp = seeds
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0)])
	p.color_ramp = fade
	var mat := ShaderMaterial.new()
	mat.shader = FIRE
	mat.set_shader_parameter("particle", true)
	mat.set_shader_parameter("smoke", label == "Fumee")
	mat.set_shader_parameter("spark", label == "Braises")
	mat.render_priority = -1 if label == "Fumee" else 1
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = mat
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.emitting = true
	return p

func _physics_process(delta: float) -> void:
	if direction.is_zero_approx() or impacted:
		return
	var bag := get_node_or_null("/root/Inventory")
	if bag and bag.is_open:
		return
	age += delta
	if age > 3.0:
		queue_free()
		return
	$Glow.light_energy = 2.1 + 0.34 * sin(age * 49.0)
	var motion := direction * speed * delta
	var space := get_world_3d().direct_space_state
	_sweep.transform = Transform3D(Basis.IDENTITY, global_position)
	_sweep.motion = Vector3.ZERO
	# Le dard peut déjà toucher un obstacle à très courte portée.
	var hits := space.intersect_shape(_sweep, 1)
	if hits.is_empty():
		_sweep.motion = motion
		var fractions := space.cast_motion(_sweep)
		if fractions[0] >= 1.0:
			global_position += motion
			return
		global_position += motion * fractions[0]
		_sweep.transform = Transform3D(Basis.IDENTITY, global_position + direction * (motion.length() * (fractions[1] - fractions[0]) + 0.002))
		_sweep.motion = Vector3.ZERO
		hits = space.intersect_shape(_sweep, 1)
	if not hits.is_empty():
		var target: Node = hits[0].collider
		if target.is_in_group("player") and target.has_method("take_damage"):
			target.take_damage(damage, global_position - direction)
	_impact()

func _impact() -> void:
	impacted = true
	for trail in _trails:
		trail.emitting = false
	_particles("Souffle", 22, 0.36, 0.91, 3.8, true)
	_particles("Braises", 32, 0.53, 0.086, 6.8, true)
	$Glow.light_energy = 5.0
	var tween := create_tween()
	tween.tween_property($Core, "scale", Vector3.ONE * 1.65, 0.06)
	tween.tween_property($Core, "scale", Vector3.ZERO, 0.17)
	tween.parallel().tween_property($Glow, "light_energy", 0.0, 0.32)
	tween.tween_interval(0.3)
	tween.tween_callback(queue_free)
