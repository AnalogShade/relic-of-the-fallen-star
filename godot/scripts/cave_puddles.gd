extends Node3D
## Upgrades all cavern puddles (Water_Flaque_*) with the dynamic translucent water shader
## and feeds real-time footstep, wading, golem-stomp, and ambient ceiling-drip impulses
## into the player's GPU WaterRippleSim.

const PUDDLE_SHADER: Shader = preload("res://shaders/cave_puddle_water.gdshader")
const RIPPLE_NORMAL: Texture2D = preload("res://assets/environment/cave_depths/cave_depths_cave_water_normal.png")

var player: CharacterBody3D
var drip_points: Array[Vector3] = []
var _was_in_puddle := false
var _stride_accum := 0.0
var _foot_side := 1.0
var _drip_timer := 0.8
var _golem_timers: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func setup(cave_root: Node3D, actor: CharacterBody3D) -> void:
	name = "CavePuddles"
	player = actor
	_rng.seed = 20261211

	var mat := ShaderMaterial.new()
	mat.shader = PUDDLE_SHADER
	mat.set_shader_parameter("ripple_normal_tex", RIPPLE_NORMAL)

	var arch := cave_root.get_node_or_null("Architecture")
	if arch != null:
		for node in arch.find_children("Water_Flaque*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Collect real world-space interior puddle points for ambient ceiling drips
			for surf in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(surf)
				if arrays.is_empty():
					continue
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var step := maxi(1, verts.size() / 24)
				for i in range(0, verts.size(), step):
					drip_points.append(mi.global_transform * verts[i])

	# WaterSurface already schedules its index after the scene is ready.
	# The puddle pass above only changes materials, never the geometry.

func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var sim: Node = player.get("water_ripple_sim")
	var wsurf: Node = player.get("water_surface")
	if sim == null or wsurf == null:
		return

	var p_pos := player.global_position
	var feet_y := p_pos.y - 0.425
	var water_h: float = float(player.get("water_height"))
	var is_swim: bool = bool(player.get("swimming"))
	var in_puddle: bool = is_finite(water_h) and water_h > feet_y + 0.015 and not is_swim

	if in_puddle:
		var h_vel := Vector2(player.velocity.x, player.velocity.z)
		var speed := h_vel.length()
		if not _was_in_puddle:
			# Crisp entry splash ring the instant Nael steps into the puddle
			sim.add_impulse(Vector3(p_pos.x, water_h, p_pos.z), 0.44, -0.34)
			_stride_accum = 0.0
		elif speed > 0.25:
			_stride_accum += speed * delta
			var stride_len := 0.85 if speed < 4.0 else 1.15
			if _stride_accum >= stride_len:
				_stride_accum = 0.0
				var right := Vector3(-h_vel.y, 0.0, h_vel.x).normalized()
				var foot_pos := Vector3(p_pos.x, water_h, p_pos.z) + right * (_foot_side * 0.16)
				_foot_side = -_foot_side
				var amp := -clampf(0.24 + speed * 0.032, 0.24, 0.42)
				var rad := clampf(0.34 + speed * 0.025, 0.34, 0.52)
				sim.add_impulse(foot_pos, rad, amp)
	else:
		_stride_accum = 0.0
	_was_in_puddle = in_puddle

	# Heavy concentric ripples when nearby cave golems stomp through puddles
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var body := enemy as CharacterBody3D
		if body == null or not is_instance_valid(body):
			continue
		if body.global_position.distance_squared_to(p_pos) > 105.0:
			continue
		var g_speed := Vector2(body.velocity.x, body.velocity.z).length()
		if g_speed < 0.2:
			continue
		var gh: float = wsurf.height_at(body.global_position)
		if not is_finite(gh) or absf(gh - body.global_position.y) > 0.65:
			continue
		var id := body.get_instance_id()
		if not _golem_timers.has(id):
			body.tree_exiting.connect(_forget_golem.bind(id), CONNECT_ONE_SHOT)
		var cd := float(_golem_timers.get(id, 0.0)) - delta
		if cd <= 0.0:
			sim.add_impulse(Vector3(body.global_position.x, gh, body.global_position.z), 0.56, -0.36)
			cd = 0.44
		_golem_timers[id] = cd

	# Subtle cavern ceiling drips in nearby puddles so the water visibly lives & shimmers
	_drip_timer -= delta
	if _drip_timer <= 0.0 and not drip_points.is_empty():
		_drip_timer = _rng.randf_range(1.2, 2.3)
		var nearby: Array[Vector3] = []
		for pt in drip_points:
			if pt.distance_squared_to(p_pos) <= 95.0:
				nearby.append(pt)
		if not nearby.is_empty():
			var chosen: Vector3 = nearby[_rng.randi_range(0, nearby.size() - 1)]
			sim.add_impulse(chosen, 0.26, -0.18)

func _forget_golem(id: int) -> void:
	_golem_timers.erase(id)
