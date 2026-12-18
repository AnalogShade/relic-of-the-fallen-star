extends Node3D
## Low-poly, continuously deforming flames and warm flickering light.
enum FireStyle { SIMPLE, CAMP, HEARTH }
const FLAME := preload("res://shaders/cozy_fire.gdshader")
const SIMPLE_FLAME := preload("res://shaders/cozy_fire_simple.gdshader")
const PARTICLES := preload("res://shaders/cozy_fire_particles.gdshader")
const FLOW := preload("res://shaders/cozy_fire_noise.tres")

@export var fire_style := FireStyle.SIMPLE
@export_range(0.0, 2.0, 0.01) var light_energy_scale := 1.0
var elapsed := 0.0
var light: OmniLight3D
var tongues: Array[MeshInstance3D] = []

func _ready() -> void:
	var shader := SIMPLE_FLAME if fire_style == FireStyle.SIMPLE else FLAME
	for i in range(5):
		var flame := MeshInstance3D.new()
		flame.name = "Flame%d" % i
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var radii := [0.19, 0.22, 0.14, 0.065, 0.001]
		for ring in range(4):
			for side in range(7):
				for point in [[ring, side], [ring + 1, side], [ring + 1, side + 1], [ring, side], [ring + 1, side + 1], [ring, side + 1]]:
					var r: int = point[0]
					var angle := float(point[1]) * TAU / 7.0
					st.set_uv(Vector2(float(point[1]) / 7.0, r / 4.0))
					st.add_vertex(Vector3(cos(angle) * radii[r] + 0.08 * sin(r * 1.4), r * 0.22, sin(angle) * radii[r]))
		st.generate_normals()
		flame.mesh = st.commit()
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("phase", i * 1.71)
		if fire_style != FireStyle.SIMPLE:
			mat.set_shader_parameter("flow", FLOW)
		flame.material_override = mat
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.position = Vector3((i - 2) * 0.15, 0, sin(i * 2.0) * 0.11)
		flame.scale = Vector3.ONE * (0.72 + 0.22 * sin(i * 1.9 + 0.4))
		add_child(flame)
		tongues.append(flame)
	light = OmniLight3D.new()
	light.name = "FireLight"
	light.position = Vector3(0, 0.43, 0.55)
	light.light_color = Color(1.0, 0.48, 0.16)
	light.light_energy = 2.8 * light_energy_scale
	light.omni_range = 6.2
	light.omni_attenuation = 1.25
	light.shadow_enabled = true
	light.shadow_bias = 0.04
	add_child(light)
	var embers := MeshInstance3D.new()
	embers.name = "Embers"
	var bed := SphereMesh.new()
	bed.radius = 0.34
	bed.height = 0.075
	bed.radial_segments = 12
	bed.rings = 4
	embers.mesh = bed
	if fire_style == FireStyle.SIMPLE:
		var coal := StandardMaterial3D.new()
		coal.albedo_color = Color(0.30, 0.025, 0.004)
		coal.emission_enabled = true
		coal.emission = Color(1.0, 0.12, 0.008)
		coal.emission_energy_multiplier = 1.4
		embers.material_override = coal
	else:
		var bed_mat := ShaderMaterial.new()
		bed_mat.shader = preload("res://shaders/cozy_coals.gdshader")
		bed_mat.set_shader_parameter("flow", FLOW)
		embers.material_override = bed_mat
	embers.position.y = -0.06
	add_child(embers)
	if fire_style != FireStyle.SIMPLE:
		_add_particles(false)
		_add_particles(true)

	# 3D Positional Campfire Audio
	var fire_audio := AudioStreamPlayer3D.new()
	fire_audio.name = "CampfireAudio"
	fire_audio.bus = "SFX"
	fire_audio.max_distance = 18.0
	fire_audio.unit_size = 2.5
	add_child(fire_audio)

func _add_particles(smoke: bool) -> void:
	var indoors := fire_style == FireStyle.HEARTH
	var particles := CPUParticles3D.new()
	particles.name = "Smoke" if smoke else "Sparks"
	particles.local_coords = true
	if smoke:
		particles.position.y = 0.36
		particles.amount = 6 if indoors else 11
		particles.lifetime = 1.25 if indoors else 2.45
		particles.initial_velocity_min = 0.44
		particles.initial_velocity_max = 0.68
	else:
		particles.position.y = 0.16
		particles.amount = 13 if indoors else 21
		particles.lifetime = 0.94 if indoors else 1.65
		particles.initial_velocity_min = 0.82
		particles.initial_velocity_max = 1.46
	particles.preprocess = particles.lifetime
	particles.lifetime_randomness = 0.24
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(0.26, 0.05, 0.11)
	particles.direction = Vector3.UP
	particles.spread = 10.0 if indoors else 19.0
	particles.gravity = Vector3(0.0 if indoors else 0.12, 0.08 if smoke else -0.32, 0)
	particles.scale_amount_min = 0.65
	particles.scale_amount_max = 1.26
	# The shader uses red for a random seed and alpha for remaining lifetime.
	particles.color_initial_ramp = Gradient.new()
	particles.color_ramp = Gradient.new()
	particles.color_ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var mat := ShaderMaterial.new()
	mat.shader = PARTICLES
	mat.set_shader_parameter("flow", FLOW)
	mat.set_shader_parameter("smoke", smoke)
	mat.render_priority = -1 if smoke else 1
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.69 if smoke else Vector2(0.041, 0.075)
	quad.material = mat
	particles.mesh = quad
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_range_end = 38.0
	add_child(particles)

func _process(delta: float) -> void:
	elapsed += delta
	light.light_energy = light_energy_scale * (0.82 + 0.055 * sin(elapsed * 7.3) + 0.035 * sin(elapsed * 11.7))
	for i in range(tongues.size()):
		tongues[i].scale.y = 0.85 + 0.17 * sin(elapsed * 3.7 + i * 1.8)
