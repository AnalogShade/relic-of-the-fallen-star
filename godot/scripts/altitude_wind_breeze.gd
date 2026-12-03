class_name AltitudeWindBreeze
extends Node3D

## Brises de vent intermittentes en altitude et dans les cols de montagne.
## Fait passer par moments quelques rubans blancs d'air courbes (même au sol,
## sans voler) accompagnés d'un doux souffle de vent pour donner une vraie
## sensation d'altitude, notamment entre les flancs de montagne vers l'oasis
## et le long de l'ascension de la Vigie.

const RIBBON_SHADER_PATH := "res://shaders/flight_wind_ribbon.gdshader"
const BREEZE_SFX_PATH := "res://assets/audio/sfx/movement/vol_vent_boucle.wav"

@export_group("Zones d'Altitude & Cols")
## Altitude (Y en mètres) à partir de laquelle les petites brises commencent
@export_range(2.0, 30.0, 0.5) var altitude_start_y: float = 8.5
## Altitude où la présence des brises atteint sa pleine intensité
@export_range(12.0, 60.0, 0.5) var altitude_full_y: float = 26.0
## Renforcement naturel dans le col entre les deux flancs de montagne vers l'oasis
@export var oasis_pass_bounds: Rect2 = Rect2(-12.0, -158.0, 62.0, 50.0)
## Renforcement sur l'ascension rocheuse / escalier de la Vigie
@export var vigie_ascent_bounds: Rect2 = Rect2(32.0, -104.0, 56.0, 62.0)

@export_group("Cycle des Rafales (Intermittent)")
## Durée d'une accalmie entre deux brises (secondes, min/max)
@export var calm_duration_range: Vector2 = Vector2(3.6, 7.6)
## Durée d'une petite brise (secondes, min/max)
@export var gust_duration_range: Vector2 = Vector2(3.4, 5.4)
## Délai court lors de l'entrée en zone d'altitude pour ressentir la brise rapidement
@export var entry_gust_delay_range: Vector2 = Vector2(0.8, 1.8)

@export_group("Visuel des Rubans de Brise")
## Nombre de rubans simultanés dans une brise (élégant et lisible sur la roche claire)
@export_range(4, 24, 1) var ribbon_count: int = 16
## Couleur et transparence des rubans de brise
@export var ribbon_color: Color = Color(0.98, 0.995, 1.0, 0.74)
## Largeur de base des rubans de brise (en mètres)
@export_range(0.01, 0.12, 0.002) var base_width: float = 0.046
## Longueur min/max des rubans de brise (en mètres)
@export var ribbon_length_range: Vector2 = Vector2(3.4, 6.2)
## Vitesse de déplacement de la brise (m/s)
@export var breeze_speed_range: Vector2 = Vector2(5.8, 8.8)

@export_group("Audio de Brise")
## Volume maximal du souffle doux en altitude (dB)
@export_range(-36.0, -6.0, 0.5) var breeze_volume_db: float = -18.5
## Plage de hauteur tonale (plus douce et posée que le vol rapide)
@export var breeze_pitch_range: Vector2 = Vector2(0.78, 0.90)

var player: Node3D = null
var multimesh_instance: MultiMeshInstance3D
var multimesh: MultiMesh
var shader_material: ShaderMaterial
var audio_player: AudioStreamPlayer
var breeze_sound: AudioStream

# État de zone et de rafale
var zone_factor: float = 0.0
var in_high_zone: bool = false
var gust_active: bool = false
var gust_timer: float = 0.0
var gust_duration: float = 4.0
var calm_timer: float = 1.5
var gust_peak_strength: float = 0.8
var gust_envelope: float = 0.0
var current_intensity: float = 0.0
var current_wind_dir: Vector3 = Vector3(0.45, 0.08, -0.89).normalized()
var current_breeze_speed: float = 7.0
var current_breeze_pitch: float = 0.84

# État interne par ruban
var _along: PackedFloat32Array = PackedFloat32Array()
var _lateral: PackedFloat32Array = PackedFloat32Array()
var _height_off: PackedFloat32Array = PackedFloat32Array()
var _length: PackedFloat32Array = PackedFloat32Array()
var _speed_mul: PackedFloat32Array = PackedFloat32Array()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _width_mul: PackedFloat32Array = PackedFloat32Array()
var _wave_amp: PackedFloat32Array = PackedFloat32Array()
var _rng := RandomNumberGenerator.new()

const SPAN_MIN := -9.0
const SPAN_MAX := 9.0


func _ready() -> void:
	top_level = true
	_rng.seed = 20261202
	_build_multimesh()
	_init_ribbons()
	_init_audio()
	if multimesh_instance:
		multimesh_instance.visible = false


func _build_multimesh() -> void:
	var mesh := _create_ribbon_mesh(24)

	shader_material = ShaderMaterial.new()
	if ResourceLoader.exists(RIBBON_SHADER_PATH):
		shader_material.shader = load(RIBBON_SHADER_PATH)
	shader_material.set_shader_parameter("ribbon_color", ribbon_color)
	shader_material.set_shader_parameter("base_width", base_width)
	shader_material.set_shader_parameter("wave_frequency", 6.2)
	shader_material.set_shader_parameter("wave_speed", 5.2)
	shader_material.set_shader_parameter("near_fade_start", 0.85)
	shader_material.set_shader_parameter("near_fade_end", 2.3)
	shader_material.set_shader_parameter("far_fade_start", 17.0)
	shader_material.set_shader_parameter("far_fade_end", 28.0)

	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = ribbon_count

	multimesh_instance = MultiMeshInstance3D.new()
	multimesh_instance.name = "AltitudeBreezeMultiMesh"
	multimesh_instance.multimesh = multimesh
	multimesh_instance.material_override = shader_material
	multimesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh_instance.ignore_occlusion_culling = true
	multimesh_instance.extra_cull_margin = 36.0
	multimesh_instance.custom_aabb = AABB(Vector3(-34.0, -20.0, -34.0), Vector3(68.0, 40.0, 68.0))
	add_child(multimesh_instance)


func _create_ribbon_mesh(segments: int) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)

	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for i in range(segments + 1):
		var u := float(i) / float(segments)
		var z := u - 0.5
		verts.append(Vector3(0.0, 0.0, z))
		uvs.append(Vector2(u, 0.0))
		verts.append(Vector3(0.0, 0.0, z))
		uvs.append(Vector2(u, 1.0))

	for i in range(segments):
		var base := i * 2
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)
		indices.append(base + 1)
		indices.append(base + 3)
		indices.append(base + 2)

	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return arr_mesh


func _init_ribbons() -> void:
	_along.resize(ribbon_count)
	_lateral.resize(ribbon_count)
	_height_off.resize(ribbon_count)
	_length.resize(ribbon_count)
	_speed_mul.resize(ribbon_count)
	_phase.resize(ribbon_count)
	_width_mul.resize(ribbon_count)
	_wave_amp.resize(ribbon_count)

	for i in range(ribbon_count):
		_respawn_ribbon(i, true)


func _respawn_ribbon(i: int, randomize_along: bool) -> void:
	if randomize_along:
		_along[i] = _rng.randf_range(SPAN_MIN, SPAN_MAX)
	else:
		_along[i] = SPAN_MIN - _rng.randf_range(0.0, 3.5)

	# Répartition aérée juste autour et devant Naël (du niveau des marches jusqu'au ciel entre les flancs)
	_lateral[i] = _rng.randf_range(-5.2, 5.2)
	_height_off[i] = _rng.randf_range(0.15, 3.25)
	_length[i] = _rng.randf_range(ribbon_length_range.x, ribbon_length_range.y)
	_speed_mul[i] = _rng.randf_range(0.78, 1.24)
	_phase[i] = _rng.randf_range(0.0, TAU)
	_width_mul[i] = _rng.randf_range(0.75, 1.35)
	_wave_amp[i] = _rng.randf_range(0.14, 0.28)


func _init_audio() -> void:
	audio_player = AudioStreamPlayer.new()
	audio_player.name = "AltitudeBreezeAudio"
	audio_player.bus = "SFX"
	audio_player.volume_db = -55.0
	add_child(audio_player)
	if not audio_player.finished.is_connected(_on_audio_finished):
		audio_player.finished.connect(_on_audio_finished)

	if ResourceLoader.exists(BREEZE_SFX_PATH):
		breeze_sound = load(BREEZE_SFX_PATH)
	elif FileAccess.file_exists(BREEZE_SFX_PATH):
		breeze_sound = AudioStreamWAV.load_from_file(BREEZE_SFX_PATH)

	if breeze_sound != null:
		if breeze_sound is AudioStreamWAV:
			var wav := breeze_sound as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
		audio_player.stream = breeze_sound


func _on_audio_finished() -> void:
	if is_instance_valid(audio_player) and current_intensity > 0.01 and not audio_player.playing:
		audio_player.play()


func compute_zone_factor(world_pos: Vector3) -> float:
	# 1. Facteur continu d'altitude (valable sur tous les sommets, crêtes et escaliers)
	var alt_t := clampf(
		(world_pos.y - altitude_start_y) / maxf(1.0, altitude_full_y - altitude_start_y),
		0.0,
		1.0
	)

	# 2. Renforcement spécifique dans les deux passages montagneux clés
	var xz := Vector2(world_pos.x, world_pos.z)
	var pass_boost := 0.0
	if oasis_pass_bounds.has_point(xz) and world_pos.y >= 7.5:
		pass_boost = maxf(pass_boost, 0.72)
	if vigie_ascent_bounds.has_point(xz) and world_pos.y >= 8.0:
		pass_boost = maxf(pass_boost, 0.65)

	return clampf(maxf(alt_t, pass_boost * clampf((world_pos.y - 6.5) / 4.0, 0.0, 1.0)), 0.0, 1.0)


func _pick_wind_direction(world_pos: Vector3) -> Vector3:
	var xz := Vector2(world_pos.x, world_pos.z)
	var base_dir: Vector3
	if oasis_pass_bounds.has_point(xz):
		# Brise canalisée entre les deux flancs de montagne (légèrement diagonale dans le col)
		var sign_z := 1.0 if _rng.randf() > 0.35 else -1.0
		base_dir = Vector3(_rng.randf_range(-0.45, 0.55), _rng.randf_range(0.05, 0.14), sign_z * 0.85)
	elif vigie_ascent_bounds.has_point(xz):
		# Brise transversale qui balaie les marches et la crête rocheuse
		base_dir = Vector3(_rng.randf_range(-0.92, -0.45), _rng.randf_range(0.06, 0.16), _rng.randf_range(-0.55, 0.45))
	else:
		# Brise d'altitude orientée librement sur les hauts plateaux et sommets
		var ang := _rng.randf_range(0.0, TAU)
		base_dir = Vector3(cos(ang), _rng.randf_range(0.04, 0.14), sin(ang))
	return base_dir.normalized()


func trigger_gust_now(world_pos: Vector3, strength: float = 0.85) -> void:
	gust_active = true
	gust_timer = 0.0
	gust_duration = _rng.randf_range(gust_duration_range.x, gust_duration_range.y)
	gust_peak_strength = clampf(strength, 0.35, 1.0)
	current_wind_dir = _pick_wind_direction(world_pos)
	current_breeze_speed = _rng.randf_range(breeze_speed_range.x, breeze_speed_range.y)
	current_breeze_pitch = _rng.randf_range(breeze_pitch_range.x, breeze_pitch_range.y)
	for i in range(ribbon_count):
		_respawn_ribbon(i, true)


func _find_player() -> Node3D:
	if is_instance_valid(player):
		return player
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node3D:
		player = players[0] as Node3D
		return player
	var parent := get_parent()
	if parent:
		var found := parent.find_child("Player", true, false)
		if found is Node3D:
			player = found as Node3D
	return player


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	var p := _find_player()
	if p == null or multimesh == null or multimesh_instance == null:
		return

	var pos := p.global_position
	var target_zone := compute_zone_factor(pos)

	# S'efface doucement si Naël est en vol/chute rapide, dans l'eau ou au repos
	var suppress := 0.0
	if "flight_wind_intensity" in p:
		suppress = maxf(suppress, float(p.flight_wind_intensity))
	if "swimming" in p and bool(p.swimming):
		suppress = 1.0
	if "rest_state" in p and str(p.rest_state) != "":
		suppress = 1.0

	var effective_zone := target_zone * (1.0 - clampf(suppress * 1.4, 0.0, 1.0))
	zone_factor = move_toward(zone_factor, effective_zone, 1.6 * delta)

	var now_in_zone := zone_factor > 0.08
	if now_in_zone and not in_high_zone:
		# Dès qu'on arrive dans un col ou en altitude, programmer une première brise assez vite
		calm_timer = minf(calm_timer, _rng.randf_range(entry_gust_delay_range.x, entry_gust_delay_range.y))
	in_high_zone = now_in_zone

	# Machine à états des petites brises intermittentes
	if gust_active:
		gust_timer += delta
		var t := clampf(gust_timer / maxf(0.1, gust_duration), 0.0, 1.0)
		gust_envelope = pow(sin(t * PI), 1.35) * gust_peak_strength
		if gust_timer >= gust_duration or zone_factor <= 0.01:
			gust_active = false
			gust_envelope = 0.0
			var freq_scale := lerpf(1.15, 0.72, zone_factor)
			calm_timer = _rng.randf_range(calm_duration_range.x, calm_duration_range.y) * freq_scale
	else:
		gust_envelope = move_toward(gust_envelope, 0.0, 2.5 * delta)
		if in_high_zone:
			calm_timer -= delta
			if calm_timer <= 0.0:
				var strength := _rng.randf_range(0.62, 1.0)
				trigger_gust_now(pos, strength)

	var target_intensity := clampf(zone_factor * gust_envelope, 0.0, 1.0)
	current_intensity = move_toward(current_intensity, target_intensity, 2.2 * delta)

	_update_audio()

	if current_intensity <= 0.004:
		multimesh_instance.visible = false
		return

	multimesh_instance.visible = true
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	var forward_bias := Vector3.ZERO
	if cam != null:
		var cam_fwd := -cam.global_basis.z
		cam_fwd.y = 0.0
		if cam_fwd.length_squared() > 0.001:
			forward_bias = cam_fwd.normalized() * 3.2
	global_position = pos + forward_bias + Vector3(0.0, 0.25, 0.0)

	# Repère orthonormé aligné avec la direction de la brise
	# Dans le shader flight_wind_ribbon : tête u=0 à z=-0.5, queue u=1 à z=+0.5
	# Donc local +Z = -current_wind_dir afin que la pointe u=0 file devant dans le sens du vent !
	var local_z := -current_wind_dir.normalized()
	var ref_up := Vector3.UP
	if absf(local_z.dot(ref_up)) > 0.94:
		ref_up = Vector3.RIGHT
	var axis_right := ref_up.cross(local_z).normalized()
	var axis_up := local_z.cross(axis_right).normalized()
	var base_basis := Basis(axis_right, axis_up, local_z)

	if shader_material:
		shader_material.set_shader_parameter("ribbon_color", ribbon_color)
		shader_material.set_shader_parameter("base_width", base_width)

	var speed := current_breeze_speed * lerpf(0.85, 1.15, zone_factor)
	var span := SPAN_MAX - SPAN_MIN

	for i in range(ribbon_count):
		_along[i] += speed * _speed_mul[i] * delta
		if _along[i] > SPAN_MAX:
			_respawn_ribbon(i, false)

		var local_pos := (
			current_wind_dir * _along[i]
			+ axis_right * _lateral[i]
			+ Vector3.UP * _height_off[i]
		)

		var inst_basis := Basis(base_basis.x, base_basis.y, base_basis.z * _length[i])
		multimesh.set_instance_transform(i, Transform3D(inst_basis, local_pos))

		var norm_along := clampf((_along[i] - SPAN_MIN) / maxf(0.01, span), 0.0, 1.0)
		var edge_fade := smoothstep(0.0, 0.18, norm_along) * smoothstep(1.0, 0.80, norm_along)
		var life_alpha := current_intensity * edge_fade

		multimesh.set_instance_custom_data(
			i,
			Color(life_alpha, _phase[i], _width_mul[i], _wave_amp[i])
		)


func _update_audio() -> void:
	if audio_player == null or breeze_sound == null:
		return
	if current_intensity > 0.006:
		if not audio_player.playing:
			var offset := _rng.randf_range(0.0, maxf(0.0, breeze_sound.get_length() * 0.6))
			audio_player.volume_db = -55.0
			audio_player.play(offset)
		audio_player.pitch_scale = current_breeze_pitch + current_intensity * 0.04
		var peak_db := breeze_volume_db + (2.5 * zone_factor)
		audio_player.volume_db = clampf(linear_to_db(maxf(0.0001, current_intensity)) + peak_db, -55.0, -8.0)
	elif audio_player.playing:
		audio_player.stop()
		audio_player.volume_db = -55.0


func get_debug_state() -> Dictionary:
	return {
		"visible": multimesh_instance.visible if multimesh_instance else false,
		"zone_factor": zone_factor,
		"gust_active": gust_active,
		"gust_envelope": gust_envelope,
		"intensity": current_intensity,
		"wind_dir": current_wind_dir,
		"audio_playing": audio_player.playing if audio_player else false,
		"audio_db": audio_player.volume_db if audio_player else -80.0,
	}
