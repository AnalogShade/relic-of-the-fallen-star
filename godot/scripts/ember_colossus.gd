extends "res://scripts/golem.gd"
## Committed strikes. The warning and the hit test use the same origin, arc
## and radius. Large enough to surround, too heavy to launch with a dive.
const ARENA := Vector3(9,-7,32)
const RISE_TIME := 2.15
var skin: ShaderMaterial
var warning: MeshInstance3D
var warning_mat: ShaderMaterial
var ember: OmniLight3D
var cinders: CPUParticles3D
var impact_sparks: CPUParticles3D
var falling_rock: MeshInstance3D
var attack := ""
var strike_center: Vector3
var strike_radius := 0.0
var aim: Vector3
var timer := 0.0
var duration := 0.0
var sequence := 0
var enraged := false

func _apply_archetype() -> void:
	custom_scale = 4.35
	super()
	enemy_name = "Colosse de braise"
	max_health = 720
	damage = 22
	run_speed = 2.45
	attack_range = 4.5
	leash_radius = 12.0
	var capsule := collision_shape.shape as CapsuleShape3D
	capsule.radius = 1.55
	capsule.height = 4.30
	collision_shape.position.y = 2.16

static func lava_material(mesh: Mesh, rubble := false) -> ShaderMaterial:
	var surface := mesh.surface_get_material(0) as StandardMaterial3D
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ember_colossus.gdshader")
	mat.set_shader_parameter("stone",surface.albedo_texture)
	mat.set_shader_parameter("relief",surface.normal_texture)
	mat.set_shader_parameter("rubble",rubble)
	mat.set_shader_parameter("heat",0.8)
	return mat

func _ready() -> void:
	super()
	player = get_tree().get_first_node_in_group("player")
	var body: MeshInstance3D = visual.find_children("*","MeshInstance3D",true,false)[0]
	skin = lava_material(body.mesh)
	body.material_override = skin
	ember = OmniLight3D.new()
	ember.light_color = Color("ff722e")
	ember.position.y = 2.1
	ember.omni_range = 7
	add_child(ember)
	cinders = _sparks()
	cinders.position.y = 1.3
	warning = MeshInstance3D.new()
	warning.set_meta("ignore_hit_flash",true)
	warning.mesh = PlaneMesh.new()
	warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warning_mat = ShaderMaterial.new()
	warning_mat.shader = preload("res://shaders/ember_warning.gdshader")
	warning.material_override = warning_mat
	add_child(warning)
	warning.top_level = true
	warning.hide()
	falling_rock = MeshInstance3D.new()
	falling_rock.set_meta("ignore_hit_flash",true)
	add_child(falling_rock)
	falling_rock.top_level = true
	falling_rock.hide()
	state = "rise"
	timer = RISE_TIME
	combat.pose.rest = 1.0
	visual.position.y = -2.0
	_turn_toward(player.global_position,1)
	_slam(0.51)

func _sparks(burst := false) -> CPUParticles3D:
	var sparks := CPUParticles3D.new()
	var chip := QuadMesh.new()
	chip.size = Vector2(0.032,0.076)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	chip.material = mat
	sparks.mesh = chip
	sparks.color_ramp = Gradient.new()
	sparks.color_ramp.offsets = PackedFloat32Array([0,0.23,0.67,1.0])
	sparks.color_ramp.colors = PackedColorArray([Color("fb4e0a"),Color("ffdb6d"),Color("ff7825"),Color.BLACK])
	sparks.amount = 86 if burst else 54
	sparks.lifetime = 0.82 if burst else 1.65
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(1.25,0.14 if burst else 1.15,1.25)
	sparks.direction = Vector3.UP
	sparks.spread = 69 if burst else 24
	sparks.gravity = Vector3.DOWN*13.0 if burst else Vector3.UP*0.37
	sparks.initial_velocity_min = 3.2 if burst else 0.65
	sparks.initial_velocity_max = 7.3 if burst else 1.95
	sparks.scale_amount_min = 0.35
	sparks.one_shot = burst
	sparks.explosiveness = 0.96 if burst else 0.0
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	if burst: sparks.top_level = true
	else: sparks.restart()
	return sparks

func _scatter(origin: Vector3) -> void:
	# The shortest interval between two impacts exceeds the spark lifetime.
	if not impact_sparks: impact_sparks = _sparks(true)
	impact_sparks.global_position = origin
	impact_sparks.restart()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or Inventory.is_open:
		animator.pause()
		return
	if not animator.is_playing(): animator.play()
	timer -= delta
	velocity = Vector3.ZERO
	ember.light_energy = 1.65 if enraged else 0.92
	match state:
		"rise":
			var t := 1.0 - timer / RISE_TIME
			combat.pose.rest = 1 - smoothstep(0.21,0.82,t)
			combat.pose.spring = sin(PI*smoothstep(0.42,1,t))
			visual.position.y = -2.0*(1.0-smoothstep(0.1,0.58,t))
			ember.light_energy = 2.45 * t
			if timer <= 0:
				combat.pose.spring = 0
				combat.burst(2.2)
				_scatter(global_position + Vector3.UP*0.42)
				state = "chase"
				cooldown = 0.5
		"chase":
			cooldown -= delta
			var offset := player.global_position-global_position
			offset.y = 0
			var dist := offset.length()
			if cooldown <= 0 and dist <= 3.95:
				_begin("quake" if sequence % 3 == 1 else "fist")
			elif cooldown < -1.2 and dist > 3.95:
				_begin("fall")
			elif dist > 3.1:
				_move_toward(player.global_position,run_speed,delta)
				_play_anim("marche",0.22)
			else:
				_turn_toward(player.global_position,delta*5.0)
				_play_anim("rest_position")
		"windup":
			var t := clampf(1.0-timer/duration,0,1)
			warning_mat.set_shader_parameter("progress",t)
			ember.light_energy += 2.0*t
			if attack == "fall":
				falling_rock.global_position = strike_center+Vector3.UP*7.4*(1.0-pow(t,3.0))
				falling_rock.rotate_y(delta*3)
			if timer <= 0: _impact()
		"recover":
			warning_mat.set_shader_parameter("progress",clampf((duration-timer)/0.44,0,1))
			if timer <= duration - 0.44:
				warning.hide()
				_play_anim("rest_position",0.25)
			if timer <= 0:
				state = "chase"
				cooldown = 0.24
				attack = ""
	if not is_on_floor(): velocity.y = -1.2
	# A forward charge adds recoil after take_damage. Keep the giant rooted
	# to the telegraphed impact point even on a direct charge.
	if has_meta("hit_recoil_time"): HitFeedback.clear_recoil(self)
	_move_and_animate(delta)

func _begin(kind: String) -> void:
	state = "windup"
	attack = kind
	sequence += 1
	_turn_toward(player.global_position,1)
	aim = visual.basis.z.normalized()
	strike_center = player.global_position if kind == "fall" else global_position
	strike_center.y = ARENA.y + 0.075
	match kind:
		"fist":
			duration = 1.05
			strike_radius = 4.5
		"quake":
			duration = 1.42
			strike_radius = 5.55 if enraged else 4.85
		"fall":
			duration = 1.22
			strike_radius = 2.7
			falling_rock.global_position = strike_center + Vector3.UP*7.4
			falling_rock.show()
	if enraged: duration *= 0.84
	timer = duration
	warning.global_position = strike_center
	warning.scale = Vector3(strike_radius,1,strike_radius)
	warning_mat.set_shader_parameter("aim",Vector2(aim.x,aim.z))
	warning_mat.set_shader_parameter("progress",0.0)
	warning_mat.set_shader_parameter("impact",false)
	warning_mat.set_shader_parameter("cone",kind=="fist")
	warning.show()
	_play_anim("attaque",0.12,0.375/duration)

func _impact() -> void:
	var diff := player.global_position-strike_center
	var flat := Vector3(diff.x,0,diff.z)
	var inside := flat.length() <= strike_radius and absf(diff.y) < (1.0 if attack=="quake" else 2.4)
	if attack == "fist" and aim.dot(flat.normalized()) < 0.4: inside = false
	if inside and _clear_sight(player):
		player.take_damage(damage if attack=="fist" else damage+4,strike_center)
	_slam(0.72 if attack == "fist" else 0.54)
	falling_rock.hide()
	warning_mat.set_shader_parameter("impact",true)
	warning_mat.set_shader_parameter("progress",0.0)
	combat.burst(2.2, strike_center)
	_scatter(strike_center + Vector3.UP*0.12)
	state = "recover"
	duration = 1.24 if enraged else 1.60
	timer = duration
	animator.speed_scale = 1.0

func _slam(pitch: float) -> void:
	attack_audio_player.stream = preload("res://assets/audio/sfx/combat/dive_kick_impact.wav")
	attack_audio_player.pitch_scale = pitch
	attack_audio_player.volume_db = -4
	attack_audio_player.play()

func take_damage(amount: float, source: Vector3, _kind := "claw") -> void:
	if amount <= 0 or health <= 0 or state == "rise": return
	HitFeedback.hit(self,source,0.0)
	combat._react(source,"heavy")
	health = maxf(0,health - amount * (1.35 if state == "recover" else 1.0))
	if health <= 0:
		state = "dead"
		cinders.emitting = false
		warning.hide()
		falling_rock.hide()
		Progression.reward_enemy(self,180)
		defeated.emit()
		combat.collapse(0.35,1.05)
		_slam(0.41)
		var cooling := create_tween().set_parallel(true)
		cooling.tween_method(_cool,1.8 if enraged else 0.8,0.0,1.8)
		cooling.tween_property(ember,"light_energy",0.0,1.8)
		cooling.tween_property(visual,"position:y",-1.85,1.07).set_delay(1.45).set_trans(Tween.TRANS_QUAD)
	elif not enraged and health <= max_health*0.5:
		enraged = true
		cinders.speed_scale = 1.6
		run_speed = 3.05
		skin.set_shader_parameter("heat",1.8)
		combat.burst(2.3)

func _cool(heat: float) -> void:
	skin.set_shader_parameter("heat",heat)
