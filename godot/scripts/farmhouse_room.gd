extends Node3D
## Cozy interior of Éline's farmhouse, unlocked after completing "La Moisson de la Fermette".

func _ready() -> void:
	var hearth := get_node_or_null("HearthFire")
	if hearth:
		hearth.light_energy_scale = 0.55
		if hearth.get("light"):
			hearth.light.omni_range = 5.2

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.075, 0.055, 0.036)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.96, 0.91, 0.82)
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	add_child(env_node)

	var fill := OmniLight3D.new()
	fill.name = "WarmCeilingFill"
	fill.position = Vector3(-0.4, 2.95, 0.1)
	fill.light_color = Color(1.0, 0.92, 0.78)
	fill.light_energy = 0.45
	fill.omni_range = 9.0
	fill.omni_attenuation = 0.65
	fill.shadow_enabled = false
	add_child(fill)

	var player := get_node_or_null("Player")
	if player:
		player.world_bounds = Rect2(-3.3, -2.5, 6.6, 5.0)
		if player.get("pivot"):
			player.pivot.rotation.y = PI
		if player.get("arm"):
			player.arm.spring_length = 2.6
			player.arm.rotation.x = -0.20
		var cam := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
		if cam:
			cam.fov = 76.0
			cam.far = 40.0
