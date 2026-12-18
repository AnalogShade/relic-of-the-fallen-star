extends Node3D

var _lantern_light: OmniLight3D
var _abyss_light: OmniLight3D
var _flicker_time := 0.0

func _ready() -> void:
	var access := preload("res://scripts/cave_access.gd")
	access.remember(self, access.ENTERED)
	_build_environment()
	_build_lighting()
	_build_depths_opening()
	_build_warning_sign()
	preload("res://scripts/healing_aloe.gd").plant(self, "entrance", [
		Vector3(-1.5, 0, -2.6), Vector3(1.45, 0, -8.8),
	])
	_build_atmosphere()
	preload("res://scripts/cave_crystals.gd").apply(self)
	var player := $Player
	player.world_bounds = Rect2(-5.7, -14.0, 11.4, 18.0)
	player.pivot.rotation.y = 0.0
	player.arm.spring_length = 3.0
	player.arm.rotation.x = -0.18
	player.get_node("CameraPivot/SpringArm3D/Camera3D").fov = 76.0
	player.get_node("CameraPivot/SpringArm3D/Camera3D").far = 55.0
	player.get_node("CameraPivot/SpringArm3D/Camera3D").make_current()

func _process(delta: float) -> void:
	_flicker_time += delta
	if is_instance_valid(_lantern_light):
		var flame := 1.0 + 0.07 * sin(_flicker_time * 7.3) + 0.04 * sin(_flicker_time * 13.9 + 1.1)
		_lantern_light.light_energy = 1.65 * flame
	if is_instance_valid(_abyss_light):
		var pulse := 1.0 + 0.14 * sin(_flicker_time * 1.45)
		_abyss_light.light_energy = 1.15 * pulse

func _build_environment() -> void:
	var environment := WorldEnvironment.new()
	environment.name = "CaveEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("081016")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5e8091")
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.ssao_enabled = true
	env.ssao_radius = 1.35
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.05
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("13242d")
	env.fog_light_energy = 0.75
	env.fog_depth_begin = 2.5
	env.fog_depth_end = 26.0
	env.fog_depth_curve = 1.15
	environment.environment = env
	add_child(environment)

func _build_lighting() -> void:
	# Cool forest daylight spilling in from the entrance behind the player
	light(Vector3(0.0, 2.5, 2.0), Color("9ec5d4"), 0.85, 8.5, true)
	# Subtle cool cavern vault fill so ceiling strata & stalactites read crisply
	light(Vector3(0.0, 4.7, -5.2), Color("70a4b8"), 0.65, 11.5, false)
	light(Vector3(0.0, 4.1, -10.4), Color("5d94aa"), 0.55, 9.5, false)

	# Bioluminescent cyan crystal cluster pools along both sides of the path
	var crystal_lights := [
		[Vector3(-2.35, 0.80, -0.9), 0.78, 6.0, false],
		[Vector3(2.35, 0.80, -1.5), 0.78, 6.0, false],
		[Vector3(-2.70, 0.90, -5.1), 0.95, 7.2, true],
		[Vector3(2.70, 0.90, -4.7), 0.90, 7.0, false],
		[Vector3(-2.60, 0.90, -9.2), 0.95, 7.2, true],
		[Vector3(2.70, 0.90, -10.1), 0.85, 6.8, false],
		[Vector3(-1.95, 0.75, -12.1), 0.72, 5.8, false],
		[Vector3(1.95, 0.75, -12.1), 0.72, 5.8, false],
	]
	for spec in crystal_lights:
		light(spec[0], Color("4cd6d2"), float(spec[1]), float(spec[2]), bool(spec[3]))

	# Warm amber hanging lantern illuminating the warning signpost
	_lantern_light = light(Vector3(1.06, 1.82, -7.28), Color("ffaa4c"), 1.65, 6.8, true)

func _build_depths_opening() -> void:
	# Keep the imported sculpted rock archway; hide only the solid rear placeholder wall.
	for node in $Architecture.find_children("*Fond*", "MeshInstance3D", true, false):
		node.hide()
		for collision in node.find_children("*", "CollisionShape3D", true, false):
			collision.set_deferred("disabled", true)

	# Pure dark abyss backdrop tucked behind the sculpted Blender rock archway
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color("020508")
	_opening_box(Vector3(0.0, 2.1, -14.15), Vector3(5.6, 5.2, 0.15), dark)

	# Subtle breathing crimson abyss halo floating inside the cavern maw
	var halo_mesh := MeshInstance3D.new()
	halo_mesh.name = "DepthsMawHalo"
	var quad := QuadMesh.new()
	quad.size = Vector2(3.6, 3.6)
	halo_mesh.mesh = quad
	halo_mesh.position = Vector3(0.0, 1.65, -13.92)
	var halo_mat := ShaderMaterial.new()
	halo_mat.shader = preload("res://shaders/cave_abyss_glow.gdshader")
	halo_mesh.material_override = halo_mat
	halo_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo_mesh)

	var portal := preload("res://scripts/cave_depths_portal.gd").new()
	portal.name = "DepthsPortal"
	portal.position = Vector3(0.0, 1.0, -12.8)
	add_child(portal)

	# Ominous deep crimson-teal glow radiating out of the depths archway
	_abyss_light = light(Vector3(0.0, 1.75, -13.45), Color("b8301e"), 1.15, 7.8, false)
	light(Vector3(0.0, 3.0, -13.1), Color("4e93ae"), 0.50, 5.8, false)

func _build_warning_sign() -> void:
	var sign_node := preload("res://scripts/cave_warning_sign.gd").new()
	sign_node.name = "CaveWarningSign"
	sign_node.position = Vector3(1.68, 1.25, -7.8)
	sign_node.reach = 2.75
	add_child(sign_node)

func _build_atmosphere() -> void:
	# Soft drifting floor mist echoing cave_depths atmosphere
	var mist_root := Node3D.new()
	mist_root.name = "AntechamberMist"
	add_child(mist_root)
	var mist_shader: Shader = preload("res://shaders/cave_ground_mist.gdshader")
	for layer in 3:
		var mat := ShaderMaterial.new()
		mat.shader = mist_shader
		mat.set_shader_parameter("round_patch", false)
		mat.set_shader_parameter("layer_phase", float(layer) * 0.43)
		mat.set_shader_parameter("mist_color", Color(0.42, 0.62, 0.68, 0.075 - float(layer) * 0.015))
		var plane := PlaneMesh.new()
		plane.size = Vector2(7.6, 15.8)
		var patch := MeshInstance3D.new()
		patch.name = "FloorMist_%d" % layer
		patch.mesh = plane
		patch.position = Vector3(0.0, 0.06 + float(layer) * 0.095, -5.6)
		patch.material_override = mat
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_root.add_child(patch)

	# Subtle floating cavern dust motes / luminous spores
	var motes := GPUParticles3D.new()
	motes.name = "CavernMotes"
	motes.position = Vector3(0.0, 2.2, -5.5)
	motes.amount = 64
	motes.lifetime = 7.5
	motes.preprocess = 3.0
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(3.4, 2.0, 7.2)
	pmat.gravity = Vector3(0.0, 0.02, 0.0)
	pmat.initial_velocity_min = 0.04
	pmat.initial_velocity_max = 0.14
	pmat.direction = Vector3(0.2, 0.5, -0.3)
	pmat.spread = 180.0
	pmat.scale_min = 0.014
	pmat.scale_max = 0.032
	pmat.color = Color(0.62, 0.90, 0.92, 0.45)
	motes.process_material = pmat
	var mote_mesh := QuadMesh.new()
	mote_mesh.size = Vector2(0.055, 0.055)
	var mote_tex := GradientTexture2D.new()
	mote_tex.width = 32
	mote_tex.height = 32
	mote_tex.fill = GradientTexture2D.FILL_RADIAL
	mote_tex.fill_from = Vector2(0.5, 0.5)
	mote_tex.fill_to = Vector2(0.5, 0.0)
	var mote_grad := Gradient.new()
	mote_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	mote_grad.colors = PackedColorArray([Color(0.82, 0.98, 1.0, 0.72), Color(0.62, 0.90, 0.94, 0.28), Color(0.50, 0.85, 0.90, 0.0)])
	mote_tex.gradient = mote_grad
	var mote_mat := StandardMaterial3D.new()
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mote_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mote_mat.vertex_color_use_as_albedo = true
	mote_mat.albedo_texture = mote_tex
	mote_mesh.material = mote_mat
	motes.draw_pass_1 = mote_mesh
	add_child(motes)

func _opening_box(p: Vector3, size: Vector3, material: Material) -> void:
	var box := CSGBox3D.new()
	box.position = p
	box.size = size
	box.material = material
	box.use_collision = true
	add_child(box)

func light(p: Vector3, color: Color, energy: float, reach: float, cast_shadows: bool = true) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = cast_shadows
	add_child(lamp)
	return lamp
