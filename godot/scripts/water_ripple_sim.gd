extends Node
## Real-time GPU 2D shallow-water ripple & wake simulator centered on the player.
## Runs in GL Compatibility using 16-bit RG/BA ping-pong SubViewports and publishes
## a bilinear-filtered normal+height+foam map via global shader uniforms so all
## water bodies (ocean, lake, moat, stream, estuary, oasis) react automatically.

const SIM_SHADER = preload("res://shaders/water_ripple_sim.gdshader")
const NORMAL_SHADER = preload("res://shaders/water_ripple_normal.gdshader")

const GRID_RES := 256
const WORLD_EXTENT := 22.0
const TEXEL_WORLD := WORLD_EXTENT / float(GRID_RES)
const SIM_STEP_DT := 1.0 / 60.0
const IDLE_SLEEP_TIME := 5.5

var player: CharacterBody3D
var skeleton: Skeleton3D
var left_hand_bone := -1
var right_hand_bone := -1

var vp_a: SubViewport
var vp_b: SubViewport
var vp_normal: SubViewport
var mat_a: ShaderMaterial
var mat_b: ShaderMaterial
var mat_normal: ShaderMaterial
var neutral_tex: ImageTexture

var write_to_a := true
var sim_initialized := false
var step_count := 0
var accum_time := 0.0
var phase_time := 0.0
var sleep_timer := 0.0
var active_weight := 0.0

var center_texel := Vector2i.ZERO
var prev_center_texel := Vector2i.ZERO
var was_swimming := false
var prev_left_hand := Vector3.ZERO
var prev_right_hand := Vector3.ZERO
var hands_initialized := false

# Queued one-shot impulses from footsteps / splashes / water entries: {pos: Vector2, radius: float, amp: float}
var pending_impulses: Array[Dictionary] = []

func _ready() -> void:
	player = get_parent() as CharacterBody3D
	if player != null:
		var nael := player.get_node_or_null("Nael")
		if nael != null:
			skeleton = nael.find_child("Skeleton3D", true, false) as Skeleton3D
			if skeleton != null:
				left_hand_bone = _find_bone("LeftHand")
				right_hand_bone = _find_bone("RightHand")

	_build_viewports()
	_publish_bounds(Vector2.ZERO, 0.0)

func _exit_tree() -> void:
	_publish_bounds(Vector2.ZERO, 0.0)
	RenderingServer.global_shader_parameter_set("water_ripple_map", null)

func _find_bone(suffix: String) -> int:
	if skeleton == null:
		return -1
	for i in skeleton.get_bone_count():
		var bname := skeleton.get_bone_name(i)
		if bname == suffix or bname.ends_with(suffix):
			return i
	return -1

func _build_viewports() -> void:
	var init_img := Image.create(GRID_RES, GRID_RES, false, Image.FORMAT_RGBA8)
	# 16-bit encoded 0.0 -> hi=128, lo=0 (128*256 / 65535 = 0.5000076)
	init_img.fill(Color(128.0 / 255.0, 0.0, 128.0 / 255.0, 0.0))
	neutral_tex = ImageTexture.create_from_image(init_img)

	var a := _create_vp("WaterRippleSimA", SIM_SHADER)
	vp_a = a[0]
	mat_a = a[1]
	var b := _create_vp("WaterRippleSimB", SIM_SHADER)
	vp_b = b[0]
	mat_b = b[1]
	var n := _create_vp("WaterRippleNormal", NORMAL_SHADER)
	vp_normal = n[0]
	mat_normal = n[1]

	var texel_vec := Vector2(1.0 / float(GRID_RES), 1.0 / float(GRID_RES))
	mat_a.set_shader_parameter("texel_size", texel_vec)
	mat_b.set_shader_parameter("texel_size", texel_vec)
	mat_normal.set_shader_parameter("texel_size", texel_vec)
	mat_a.set_shader_parameter("prev_state", neutral_tex)
	mat_b.set_shader_parameter("prev_state", neutral_tex)
	mat_normal.set_shader_parameter("sim_state", neutral_tex)

	RenderingServer.global_shader_parameter_set("water_ripple_map", vp_normal.get_texture())

func _create_vp(vp_name: String, shader: Shader) -> Array:
	var vp := SubViewport.new()
	vp.name = vp_name
	vp.size = Vector2i(GRID_RES, GRID_RES)
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var rect := ColorRect.new()
	rect.position = Vector2.ZERO
	rect.size = Vector2(GRID_RES, GRID_RES)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	vp.add_child(rect)
	add_child(vp)
	return [vp, mat]

func reset() -> void:
	sim_initialized = false
	was_swimming = false
	hands_initialized = false
	pending_impulses.clear()
	sleep_timer = 0.0
	active_weight = 0.0
	if mat_a != null and mat_b != null and mat_normal != null and neutral_tex != null:
		mat_a.set_shader_parameter("prev_state", neutral_tex)
		mat_b.set_shader_parameter("prev_state", neutral_tex)
		mat_normal.set_shader_parameter("sim_state", neutral_tex)
	_publish_bounds(Vector2.ZERO, 0.0)

func add_impulse(world_pos: Vector3, radius_meters: float = 0.45, amplitude: float = -0.24) -> void:
	pending_impulses.append({
		"pos": Vector2(world_pos.x, world_pos.z),
		"radius": clampf(radius_meters, 0.16, 1.4),
		"amp": clampf(amplitude, -0.55, 0.55),
	})
	if pending_impulses.size() > 6:
		pending_impulses.pop_front()
	sleep_timer = maxf(sleep_timer, IDLE_SLEEP_TIME)

func _publish_bounds(world_center: Vector2, weight: float) -> void:
	RenderingServer.global_shader_parameter_set(
		"water_ripple_bounds",
		Vector4(world_center.x, world_center.y, WORLD_EXTENT, clampf(weight, 0.0, 1.0))
	)

func _world_to_uv(world_xz: Vector2, c_texel: Vector2i) -> Vector2:
	var center_world := Vector2(c_texel) * TEXEL_WORLD
	return (world_xz - center_world) / WORLD_EXTENT + Vector2(0.5, 0.5)

func _make_stamp(world_xz: Vector2, c_texel: Vector2i, radius_m: float, amp: float) -> Vector4:
	var uv := _world_to_uv(world_xz, c_texel)
	if uv.x < 0.04 or uv.x > 0.96 or uv.y < 0.04 or uv.y > 0.96:
		return Vector4(0.5, 0.5, 0.0, 0.0)
	return Vector4(uv.x, uv.y, radius_m / WORLD_EXTENT, amp)

func _process(delta: float) -> void:
	if player == null:
		return
	var clamped_dt := minf(delta, 0.05)
	phase_time += clamped_dt

	var water_h: float = player.water_height
	var feet_y := player.global_position.y - 0.425
	var in_water: bool = player.swimming or (is_finite(water_h) and water_h > feet_y + 0.025)

	if player.swimming and not was_swimming:
		add_impulse(player.global_position, 0.62, -0.22)
	was_swimming = player.swimming

	if in_water:
		sleep_timer = IDLE_SLEEP_TIME
	else:
		sleep_timer = maxf(0.0, sleep_timer - clamped_dt)

	if sleep_timer <= 0.0 and pending_impulses.is_empty():
		if active_weight > 0.0:
			active_weight = 0.0
			_publish_bounds(Vector2(prev_center_texel) * TEXEL_WORLD, 0.0)
		hands_initialized = false
		return

	# Smooth fade-in and fade-out of the global ripple weight.
	var target_weight := 1.0 if (in_water or sleep_timer > 1.2) else clampf(sleep_timer / 1.2, 0.0, 1.0)
	active_weight = move_toward(active_weight, target_weight, clamped_dt * 4.5)

	accum_time += clamped_dt
	if accum_time < SIM_STEP_DT:
		return
	accum_time = fmod(accum_time, SIM_STEP_DT)

	_step_simulation(in_water, water_h, SIM_STEP_DT)

func _step_simulation(in_water: bool, water_h: float, dt: float) -> void:
	var p_pos := player.global_position
	var p_xz := Vector2(p_pos.x, p_pos.z)
	var target_texel := Vector2i(roundi(p_xz.x / TEXEL_WORLD), roundi(p_xz.y / TEXEL_WORLD))

	var shift_texels := Vector2i.ZERO
	var reset_from_neutral := false
	if not sim_initialized:
		center_texel = target_texel
		prev_center_texel = target_texel
		sim_initialized = true
		reset_from_neutral = true
	else:
		shift_texels = target_texel - center_texel
		if abs(shift_texels.x) > 48 or abs(shift_texels.y) > 48:
			# Teleported/respawned far away: re-center cleanly without dragging stale waves.
			center_texel = target_texel
			prev_center_texel = target_texel
			shift_texels = Vector2i.ZERO
			reset_from_neutral = true
		else:
			prev_center_texel = center_texel
			center_texel = target_texel

	var stamps: Array[Vector4] = []
	for _i in 6:
		stamps.append(Vector4(0.5, 0.5, 0.0, 0.0))

	var h_vel := Vector2(player.velocity.x, player.velocity.z)
	var speed := h_vel.length()

	if in_water:
		if player.swimming:
			if speed > 0.15:
				var dir := h_vel / speed
				var speed_fac := clampf(speed / maxf(player.swim_speed, 0.5), 0.35, 1.30)
				# Bow crest ahead of Anaelle's shoulders + wake trough behind torso -> Kelvin V-wake!
				stamps[0] = _make_stamp(p_xz + dir * 0.38, center_texel, 0.42, 0.068 * speed_fac)
				stamps[1] = _make_stamp(p_xz - dir * 0.26, center_texel, 0.46, -0.060 * speed_fac)
				# Lively foot-kick flutter trailing behind her legs.
				var kick := sin(phase_time * 9.5) * 0.036 * speed_fac
				stamps[4] = _make_stamp(p_xz - dir * 0.82, center_texel, 0.30, kick)
			else:
				# Calm rhythmic concentric ripples while floating / treading water.
				var bob := sin(phase_time * 4.2) * 0.046
				stamps[0] = _make_stamp(p_xz, center_texel, 0.44, bob)
				var inner := cos(phase_time * 6.8) * 0.022
				stamps[1] = _make_stamp(p_xz + Vector2(sin(phase_time * 1.7), cos(phase_time * 1.3)) * 0.18, center_texel, 0.26, inner)

			# Real 3D hand-stroke ripples driven directly by Anaelle's LeftHand & RightHand bones!
			if skeleton != null and left_hand_bone >= 0 and right_hand_bone >= 0:
				var lh := skeleton.global_transform * skeleton.get_bone_global_pose(left_hand_bone).origin
				var rh := skeleton.global_transform * skeleton.get_bone_global_pose(right_hand_bone).origin
				if hands_initialized:
					stamps[2] = _hand_stamp(lh, prev_left_hand, water_h, dt)
					stamps[3] = _hand_stamp(rh, prev_right_hand, water_h, dt)
				prev_left_hand = lh
				prev_right_hand = rh
				hands_initialized = true
		else:
			hands_initialized = false
			# Wading in shallow water (stream, beach, lake edge): leg wake + gentle standing ripples.
			if speed > 0.12:
				var dir := h_vel / speed
				var w_fac := clampf(speed / 3.2, 0.28, 1.20)
				var sub_depth := clampf((water_h - (p_pos.y - 0.425)) / 0.55, 0.25, 1.0)
				stamps[0] = _make_stamp(p_xz + dir * 0.16, center_texel, 0.28, 0.048 * w_fac * sub_depth)
				stamps[1] = _make_stamp(p_xz - dir * 0.14, center_texel, 0.32, -0.042 * w_fac * sub_depth)
			else:
				var wade_idle := sin(phase_time * 3.4) * 0.016
				stamps[0] = _make_stamp(p_xz, center_texel, 0.28, wade_idle)
	else:
		hands_initialized = false

	# Inject queued footstep / splash / water-entry impulses into spare stamp slots.
	var slot_idx := 5
	while not pending_impulses.is_empty() and slot_idx >= 0:
		if stamps[slot_idx].z <= 0.0001:
			var imp: Dictionary = pending_impulses.pop_front()
			stamps[slot_idx] = _make_stamp(imp.pos, center_texel, imp.radius, imp.amp)
		slot_idx -= 1

	var uv_shift := Vector2(shift_texels) / float(GRID_RES)
	var write_vp := vp_a if write_to_a else vp_b
	var write_mat := mat_a if write_to_a else mat_b
	var read_tex: Texture2D = neutral_tex if reset_from_neutral else (vp_b.get_texture() if write_to_a else vp_a.get_texture())

	write_mat.set_shader_parameter("prev_state", read_tex)
	write_mat.set_shader_parameter("uv_shift", uv_shift)
	for i in 6:
		write_mat.set_shader_parameter("stamp%d" % i, stamps[i])
	write_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	# NormalVP always reads the already-completed previous buffer (zero same-frame FBO hazard),
	# and global bounds match that exact buffer's world center!
	mat_normal.set_shader_parameter("sim_state", read_tex)
	vp_normal.render_target_update_mode = SubViewport.UPDATE_ONCE
	_publish_bounds(Vector2(prev_center_texel) * TEXEL_WORLD, active_weight)

	write_to_a = not write_to_a
	step_count += 1

func _hand_stamp(curr: Vector3, prev: Vector3, water_h: float, dt: float) -> Vector4:
	# Only disturb the surface when the hand sweeps near or through the waterline.
	if absf(curr.y - water_h) > 0.55:
		return Vector4(0.5, 0.5, 0.0, 0.0)
	var vel := (curr - prev) / maxf(dt, 0.001)
	var speed := vel.length()
	if speed < 0.25:
		return Vector4(0.5, 0.5, 0.0, 0.0)
	var near_surface := 1.0 - clampf(absf(curr.y - water_h) / 0.55, 0.0, 1.0)
	var sign_y := -1.0 if vel.y < -0.15 else 1.0
	var amp := sign_y * clampf(speed * 0.022, 0.012, 0.065) * (0.45 + 0.55 * near_surface)
	return _make_stamp(Vector2(curr.x, curr.z), center_texel, 0.25, amp)
