extends Node3D

func _ready() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101c23")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8da9b4")
	env.ambient_light_energy = 0.20
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = env
	add_child(environment)
	for p in [Vector3(-2.8, 1.7, -1.5), Vector3(3.0, 2.0, -6), Vector3(-2.8, 1.6, -10.5)]:
		light(p, Color("77bdb4"), 0.38, 7.0)
	light(Vector3(0, 4.2, -10), Color("e8c38d"), 0.9, 8.0)
	light(Vector3(0, 2.5, 1.5), Color("afcbd5"), 0.4, 6.0)
	var chest := preload("res://scripts/echo_chest.gd").new()
	chest.name = "EchoChest"
	chest.position = Vector3(0, 0.03, -10.7)
	add_child(chest)
	var player := $Player
	player.world_bounds = Rect2(-5.7, -14.0, 11.4, 18.0)
	player.pivot.rotation.y = 0.0
	player.arm.spring_length = 3.0
	player.arm.rotation.x = -0.18
	player.get_node("CameraPivot/SpringArm3D/Camera3D").fov = 76.0
	player.get_node("CameraPivot/SpringArm3D/Camera3D").far = 45.0
	player.get_node("CameraPivot/SpringArm3D/Camera3D").make_current()

func light(p: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = true
	add_child(lamp)
