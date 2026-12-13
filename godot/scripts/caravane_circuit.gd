extends Node3D
## Caravane articulée tirée par un cheval parcourant un grand circuit circulaire continu
## autour de toute la carte (~938 m).
##
## - Articulation réaliste au niveau du palonnier / colliers de joint des brancards (Z = +2.58, Y = +0.66) :
##   * Le carrosse s'aligne uniquement sur ses 4 roues (empattement 2.65 m).
##   * Le cheval suit la courbe en avant et s'aligne de façon indépendante sur ses propres sabots
##     (empattement 1.75 m), évitant tout enfoncement des pattes dans les côtes ou les creux.
##   * Les brancards en bois et sangles de trait pivotent en tangage et en lacet autour du point
##     d'attelage pour rester reliés au harnais du cheval dans les pentes et les virages.
##   * Les rênes suivent dynamiquement le mors du cheval.
## - Fusionne les 9 pistes d'animation du GLB (cheval, 4 roues, carrosse, lanterne, cocher, rênes).
## - Combine en 3D quatre couches audio individuelles (roues, sabots, hennissements, grincements).

const CARAVAN_SCENE := preload("res://assets/props/caravan/caravane_complete.glb")
const ROUTE_DATA := preload("res://scripts/caravane_route_clearance.gd")

# Vitesse de référence de la boucle 9.6s exportée de Blender (~10.65m parcourus -> 1.11 m/s)
const BASE_ANIM_SPEED := 1.11

# Géométrie exacte du rig dans Caravane_Master (+Z avant, +Y haut)
const REAR_WHEEL_Z := -1.68
const FRONT_WHEEL_Z := 0.97
const WHEELBASE := FRONT_WHEEL_Z - REAR_WHEEL_Z # 2.65 m
const CARRIAGE_ZERO_T := -REAR_WHEEL_Z / WHEELBASE # 0.6340

const HITCH_MASTER_POS := Vector3(0.0, 0.66, 2.58)        # Milieu du palonnier
const BODY_PIVOT_REST := Vector3(0.0, 0.70, -0.35)        # Position repos de Carrosse_Body_Pivot
const HITCH_R_IN_BODY := Vector3(0.485, 0.66, 2.58) - BODY_PIVOT_REST  # Collier_Joint_Droit
const HITCH_L_IN_BODY := Vector3(-0.485, 0.66, 2.58) - BODY_PIVOT_REST # Collier_Joint_Gauche

const HORSE_CENTER_Z := 4.15                              # Centre du cheval sous le garrot
const HORSE_HARNESS_R_LOCAL := Vector3(0.53, 1.23, 0.33)  # Sangle_PorteBrancard_Droit (X=+0.53, Z=4.48)
const HORSE_HARNESS_L_LOCAL := Vector3(-0.53, 1.23, 0.33) # Sangle_PorteBrancard_Gauche (X=-0.53, Z=4.48)
const SHAFT_REST_R_VEC := Vector3(0.53 - 0.485, 1.23 - 0.66, 4.48 - 2.58)
const SHAFT_REST_L_VEC := Vector3(-0.53 + 0.485, 1.23 - 0.66, 4.48 - 2.58)
const BIT_L_HORSE_LOCAL := Vector3(0.148, 1.63, 1.12)     # Mors gauche (Z=5.27)
const BIT_R_HORSE_LOCAL := Vector3(-0.148, 1.63, 1.12)    # Mors droit (Z=5.27)

# Chemins des fichiers audio individuels assemblés en jeu
const WHEELS_LOOP_PATH := "res://assets/audio/sfx/environment/caravan/roues_bois_boucle.wav"
const HOOVES_LOOP_PATH := "res://assets/audio/sfx/environment/caravan/sabots_cheval_boucle.wav"
const WHINNY_PATHS := [
	"res://assets/audio/sfx/environment/caravan/cheval_hennissement_01.wav",
	"res://assets/audio/sfx/environment/caravan/cheval_hennissement_02.wav",
	"res://assets/audio/sfx/environment/caravan/cheval_hennissement_03.wav",
	"res://assets/audio/sfx/environment/caravan/cheval_hennissement_04.wav",
]
const CREAK_PATHS := [
	"res://assets/audio/sfx/environment/caravan/carrosse_grincement_01.wav",
	"res://assets/audio/sfx/environment/caravan/carrosse_grincement_02.wav",
	"res://assets/audio/sfx/environment/caravan/carrosse_grincement_03.wav",
]

@export var cruise_speed: float = 1.75
@export var start_distance: float = 36.0
@export var enable_audio: bool = true

var _curve: Curve3D
var _curve_length: float = 0.0
var _distance: float = 0.0
var _current_speed: float = 0.0
var _flicker_time: float = 0.0
var _initialized: bool = false
var _was_yielding: bool = false

var _visual: Node3D
var _animator: AnimationPlayer
var _walk_anim_name: StringName = &""
var _wheel_nodes: Array[Node3D] = []
var _body_pivot: Node3D
var _shaft_pivot_r: Node3D
var _shaft_pivot_l: Node3D
var _horse_armature: Node3D
var _reins_skeleton: Skeleton3D
var _bit_l_idx: int = -1
var _bit_r_idx: int = -1

var _horse_world_pos: Vector3 = Vector3.ZERO
var _horse_world_basis: Basis = Basis.IDENTITY
var _shafts_rel_pitch: float = 0.0
var _shafts_rel_yaw: float = 0.0

var _lantern_light: OmniLight3D
var _collider_body: StaticBody3D
var _carriage_collider: CollisionShape3D
var _horse_collider: CollisionShape3D
var _player: Node3D

# Couches audio 3D individuelles combinées
var _loops_paused := false
var _wheels_audio: AudioStreamPlayer3D
var _hooves_audio: AudioStreamPlayer3D
var _voice_audio: AudioStreamPlayer3D
var _creak_audio: AudioStreamPlayer3D
var _whinny_streams: Array[AudioStream] = []
var _creak_streams: Array[AudioStream] = []
var _whinny_timer: float = 14.0
var _creak_timer: float = 6.0
var _last_whinny_idx: int = -1
var _last_creak_idx: int = -1

func _ready() -> void:
	_build_closed_curve()
	_build_visuals()
	_build_collision()
	if enable_audio:
		_build_audio_layers()
	call_deferred("_initialize_on_terrain")

func _build_closed_curve() -> void:
	_curve = Curve3D.new()
	_curve.bake_interval = 1.0
	var pts: Array[Vector2] = ROUTE_DATA.LOOP_WAYPOINTS
	var count := pts.size()
	for i in range(count):
		var p := Vector3(pts[i].x, 0.0, pts[i].y)
		var prev_pt := pts[(i - 1 + count) % count]
		var next_pt := pts[(i + 1) % count]
		var prev_p := Vector3(prev_pt.x, 0.0, prev_pt.y)
		var next_p := Vector3(next_pt.x, 0.0, next_pt.y)
		var tangent := (next_p - prev_p) * 0.16
		if i == 5 or i == 6:
			tangent = (next_p - prev_p) * 0.06
			tangent.z = 0.0
		_curve.add_point(p, -tangent, tangent)
	var p0 := Vector3(pts[0].x, 0.0, pts[0].y)
	var prev0 := Vector3(pts[count - 1].x, 0.0, pts[count - 1].y)
	var next0 := Vector3(pts[1].x, 0.0, pts[1].y)
	var tan0 := (next0 - prev0) * 0.16
	_curve.add_point(p0, -tan0, tan0)

	_curve_length = _curve.get_baked_length()
	_distance = fposmod(start_distance, maxf(_curve_length, 1.0))
	_current_speed = cruise_speed

func _build_visuals() -> void:
	_visual = CARAVAN_SCENE.instantiate() as Node3D
	_visual.name = "CaravanVisual"
	add_child(_visual)

	for wheel_name in ["Roue_Arriere_Droite", "Roue_Arriere_Gauche", "Roue_Avant_Droite", "Roue_Avant_Gauche"]:
		var wn := _visual.find_child(wheel_name, true, false) as Node3D
		if wn != null:
			_wheel_nodes.append(wn)

	_animator = _visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _animator != null:
		_setup_unified_walk_animation()

	# Configurer l'articulation au niveau du pivot des brancards (HITCH_IN_BODY)
	_setup_articulated_hitch()

	# Lumière chaude de lanterne suspendue au carrosse
	var lantern_node := _visual.find_child("Carrosse_Lanterne", true, false) as Node3D
	_lantern_light = OmniLight3D.new()
	_lantern_light.name = "LanternGlow"
	_lantern_light.light_color = Color(1.0, 0.74, 0.36)
	_lantern_light.light_energy = 1.25
	_lantern_light.omni_range = 9.5
	_lantern_light.omni_attenuation = 1.4
	_lantern_light.shadow_enabled = false
	if lantern_node != null:
		_lantern_light.position = Vector3(0.0, -0.45, 0.0)
		lantern_node.add_child(_lantern_light)
	else:
		_lantern_light.position = Vector3(0.0, 2.35, 1.46)
		_visual.add_child(_lantern_light)

func _setup_articulated_hitch() -> void:
	_body_pivot = _visual.find_child("Carrosse_Body_Pivot", true, false) as Node3D
	_horse_armature = _visual.find_child("Cheval_Armature", true, false) as Node3D

	var reins_node := _visual.find_child("Renes_Armature", true, false) as Node3D
	if reins_node != null:
		_reins_skeleton = reins_node.find_child("Skeleton3D", true, false) as Skeleton3D
		if _reins_skeleton != null:
			_bit_l_idx = _reins_skeleton.find_bone("Bit_L")
			_bit_r_idx = _reins_skeleton.find_bone("Bit_R")

	# Créer deux pivots d'attelage indépendants sur Carrosse_Body_Pivot exactement au centre
	# de chaque collier de joint (Collier_Joint_Droit & Collier_Joint_Gauche) pour qu'aucun
	# brancard ne se déboîte en tangage ni en virage !
	if _body_pivot != null:
		_shaft_pivot_r = Node3D.new()
		_shaft_pivot_r.name = "ShaftHitchPivot_R"
		_shaft_pivot_r.position = HITCH_R_IN_BODY
		_body_pivot.add_child(_shaft_pivot_r)

		_shaft_pivot_l = Node3D.new()
		_shaft_pivot_l.name = "ShaftHitchPivot_L"
		_shaft_pivot_l.position = HITCH_L_IN_BODY
		_body_pivot.add_child(_shaft_pivot_l)

		var right_parts := ["Brancard_Droit", "Sangle_Trait_Droit", "Collier_Selle_Droit", "Collier_Epaule_Droit"]
		var left_parts := ["Brancard_Gauche", "Sangle_Trait_Gauche", "Collier_Selle_Gauche", "Collier_Epaule_Gauche"]
		for part_name in right_parts:
			var part := _body_pivot.get_node_or_null(part_name) as Node3D
			if part != null:
				var old_pos := part.position
				var old_basis := part.basis
				_body_pivot.remove_child(part)
				_shaft_pivot_r.add_child(part)
				part.position = old_pos - HITCH_R_IN_BODY
				part.basis = old_basis
		for part_name in left_parts:
			var part := _body_pivot.get_node_or_null(part_name) as Node3D
			if part != null:
				var old_pos := part.position
				var old_basis := part.basis
				_body_pivot.remove_child(part)
				_shaft_pivot_l.add_child(part)
				part.position = old_pos - HITCH_L_IN_BODY
				part.basis = old_basis

func _setup_unified_walk_animation() -> void:
	var anim_names := _animator.get_animation_list()
	if anim_names.is_empty():
		return

	var unified := Animation.new()
	unified.loop_mode = Animation.LOOP_LINEAR
	var max_len := 0.0
	var best_tracks := {}

	for anim_name in anim_names:
		var src := _animator.get_animation(anim_name)
		if src == null:
			continue
		max_len = maxf(max_len, src.length)
		for t_idx in range(src.get_track_count()):
			var key := "%d|%s" % [src.track_get_type(t_idx), str(src.track_get_path(t_idx))]
			var kcount := src.track_get_key_count(t_idx)
			if not best_tracks.has(key) or kcount > best_tracks[key]["keys"]:
				best_tracks[key] = {"anim": src, "idx": t_idx, "keys": kcount}

	for entry in best_tracks.values():
		var src_anim: Animation = entry["anim"]
		src_anim.copy_track(entry["idx"], unified)

	unified.length = max_len if max_len > 0.1 else 9.6

	var lib_name := &"caravan_merged"
	if _animator.has_animation_library(lib_name):
		_animator.remove_animation_library(lib_name)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"walk_all", unified)
	_animator.add_animation_library(lib_name, lib)

	_walk_anim_name = &"caravan_merged/walk_all"
	_animator.play(_walk_anim_name)
	_animator.speed_scale = cruise_speed / BASE_ANIM_SPEED

func _build_collision() -> void:
	_collider_body = StaticBody3D.new()
	_collider_body.name = "CaravanCollider"
	_collider_body.collision_layer = 4
	_collider_body.collision_mask = 0
	add_child(_collider_body)

	_carriage_collider = CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(2.15, 2.9, 4.3)
	_carriage_collider.shape = cbox
	_carriage_collider.position = Vector3(0.0, 1.55, -0.4)
	_collider_body.add_child(_carriage_collider)

	_horse_collider = CollisionShape3D.new()
	var hbox := BoxShape3D.new()
	hbox.size = Vector3(1.15, 2.0, 2.65)
	_horse_collider.shape = hbox
	_horse_collider.position = Vector3(0.0, 1.05, HORSE_CENTER_Z)
	_collider_body.add_child(_horse_collider)

func _load_wav_stream(path: String, looping: bool) -> AudioStream:
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	elif FileAccess.file_exists(path):
		stream = AudioStreamWAV.load_from_file(path)
	if stream != null and looping and stream is AudioStreamWAV:
		var wav := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
		return wav
	return stream

func _make_audio_3d(node_name: String, local_pos: Vector3, unit_sz: float, max_dist: float, base_db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = node_name
	p.position = local_pos
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	p.unit_size = unit_sz
	p.max_distance = max_dist
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.panning_strength = 1.0
	p.volume_db = base_db
	add_child(p)
	return p

func _build_audio_layers() -> void:
	_wheels_audio = _make_audio_3d("WheelsAudio3D", Vector3(0.0, 0.75, -0.35), 7.5, 48.0, -4.5)
	var wheels_stream := _load_wav_stream(WHEELS_LOOP_PATH, true)
	if wheels_stream != null:
		_wheels_audio.stream = wheels_stream
		_wheels_audio.play()

	_hooves_audio = _make_audio_3d("HoovesAudio3D", Vector3(0.0, 0.30, HORSE_CENTER_Z), 5.5, 34.0, -11.5)
	var hooves_stream := _load_wav_stream(HOOVES_LOOP_PATH, true)
	if hooves_stream != null:
		_hooves_audio.stream = hooves_stream
		_hooves_audio.play()

	_voice_audio = _make_audio_3d("HorseVoiceAudio3D", Vector3(0.0, 1.85, 5.20), 7.0, 52.0, -8.0)
	for path in WHINNY_PATHS:
		var s := _load_wav_stream(path, false)
		if s != null:
			_whinny_streams.append(s)

	_creak_audio = _make_audio_3d("CarriageCreakAudio3D", Vector3(0.0, 1.35, -0.45), 5.0, 32.0, -12.5)
	for path in CREAK_PATHS:
		var s := _load_wav_stream(path, false)
		if s != null:
			_creak_streams.append(s)

func _initialize_on_terrain() -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var pt := _sample_wrapped(_distance)
	var gy := _raycast_ground_broad(pt.x, pt.z, 2.0)
	global_position = Vector3(pt.x, gy, pt.z)
	var ph := _sample_wrapped(_distance + HORSE_CENTER_Z)
	var gy_h := _raycast_ground_broad(ph.x, ph.z, gy)
	_horse_world_pos = Vector3(ph.x, gy_h, ph.z)
	_initialized = true
	_update_pose_on_route(1.0)

func _physics_process(delta: float) -> void:
	if not _initialized or _curve_length <= 1.0:
		return

	_flicker_time += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D

	var yielding := _is_player_blocking_front()
	var target_speed := 0.0 if yielding else cruise_speed

	_current_speed = lerpf(_current_speed, target_speed, minf(delta * 3.5, 1.0))
	if _current_speed < 0.02:
		_current_speed = 0.0

	if yielding and not _was_yielding and _whinny_timer > 4.0:
		_whinny_timer = 0.35
	_was_yielding = yielding

	_distance = fposmod(_distance + _current_speed * delta, _curve_length)
	_update_pose_on_route(minf(delta * 6.0, 1.0))

	if _animator != null and _walk_anim_name != &"":
		_animator.speed_scale = _current_speed / BASE_ANIM_SPEED

	if _lantern_light != null:
		var flicker := 1.0 + 0.08 * sin(_flicker_time * 7.3) + 0.05 * sin(_flicker_time * 13.1)
		_lantern_light.light_energy = 1.15 * flicker

	if enable_audio:
		_update_audio_layers(delta)

func _update_audio_layers(delta: float) -> void:
	# Let the route, hitch, obstacles and one-shot timers advance everywhere.
	# Suspend both loops only well beyond their 48 m and 34 m audible ranges.
	var ear: Node3D = get_viewport().get_audio_listener_3d()
	if not ear:
		ear = get_viewport().get_camera_3d()
	var pause_distance := 68.0 if _loops_paused else 78.0
	var distant := ear != null and global_position.distance_squared_to(ear.global_position) > pause_distance * pause_distance
	if distant != _loops_paused:
		_loops_paused = distant
		_wheels_audio.stream_paused = distant
		_hooves_audio.stream_paused = distant
	var speed_ratio := clampf(_current_speed / maxf(cruise_speed, 0.1), 0.0, 1.4)
	var on_bridge := absf(global_position.x + 0.2) < 7.2 and absf(global_position.z - 2.0) < 3.2

	if not _loops_paused and is_instance_valid(_wheels_audio) and _wheels_audio.stream != null:
		if not _wheels_audio.playing:
			_wheels_audio.play()
		var base_wheels_db := -3.5 if on_bridge else -4.8
		var target_db := lerpf(-54.0, base_wheels_db, pow(speed_ratio, 0.65))
		_wheels_audio.volume_db = lerpf(_wheels_audio.volume_db, target_db, minf(delta * 5.0, 1.0))
		var bridge_pitch := 0.94 if on_bridge else 1.0
		_wheels_audio.pitch_scale = clampf((0.80 + 0.22 * speed_ratio) * bridge_pitch, 0.65, 1.35)

	if not _loops_paused and is_instance_valid(_hooves_audio) and _hooves_audio.stream != null:
		if not _hooves_audio.playing:
			_hooves_audio.play()
		var base_hooves_db := -9.5 if on_bridge else -12.0
		var target_db := lerpf(-56.0, base_hooves_db, pow(speed_ratio, 0.70))
		_hooves_audio.volume_db = lerpf(_hooves_audio.volume_db, target_db, minf(delta * 5.5, 1.0))
		_hooves_audio.pitch_scale = clampf(0.84 + 0.18 * speed_ratio, 0.70, 1.30)

	var dist_to_player := 0.0
	if is_instance_valid(_player):
		dist_to_player = global_position.distance_to(_player.global_position)

	if not _whinny_streams.is_empty() and is_instance_valid(_voice_audio):
		_whinny_timer -= delta
		if _whinny_timer <= 0.0:
			_whinny_timer = randf_range(24.0, 46.0)
			if dist_to_player < 56.0 and not _voice_audio.playing:
				var idx := randi() % _whinny_streams.size()
				if _whinny_streams.size() > 1 and idx == _last_whinny_idx:
					idx = (idx + 1) % _whinny_streams.size()
				_last_whinny_idx = idx
				_voice_audio.stream = _whinny_streams[idx]
				_voice_audio.pitch_scale = randf_range(0.95, 1.06)
				_voice_audio.volume_db = randf_range(-9.5, -7.0)
				_voice_audio.play()

	if not _creak_streams.is_empty() and is_instance_valid(_creak_audio) and speed_ratio > 0.25:
		_creak_timer -= delta
		if _creak_timer <= 0.0:
			_creak_timer = randf_range(8.5, 17.0)
			if dist_to_player < 34.0 and not _creak_audio.playing:
				var idx := randi() % _creak_streams.size()
				if _creak_streams.size() > 1 and idx == _last_creak_idx:
					idx = (idx + 1) % _creak_streams.size()
				_last_creak_idx = idx
				_creak_audio.stream = _creak_streams[idx]
				_creak_audio.pitch_scale = randf_range(0.92, 1.08)
				_creak_audio.volume_db = randf_range(-14.0, -11.0)
				_creak_audio.play()

func _is_player_blocking_front() -> bool:
	if not is_instance_valid(_player):
		return false
	# Vérification relative à la position et direction réelles du cheval articulé
	var to_player := _player.global_position - _horse_world_pos
	if absf(to_player.y) > 3.5:
		return false
	var fwd := _horse_world_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return false
	fwd = fwd.normalized()
	var right := Vector3.UP.cross(fwd).normalized()
	var along := to_player.dot(fwd)
	var side := absf(to_player.dot(right))
	return along > -0.4 and along < 4.4 and side < 2.2

func _sample_wrapped(dist: float) -> Vector3:
	return _curve.sample_baked(fposmod(dist, _curve_length))

func _build_ground_basis(fwd_flat: Vector3, pitch_rad: float, roll_rad: float) -> Basis:
	var pitched_fwd := (fwd_flat * cos(pitch_rad) + Vector3.UP * sin(pitch_rad)).normalized()
	var base_right := Vector3.UP.cross(pitched_fwd).normalized()
	var base_up := pitched_fwd.cross(base_right).normalized()
	var rolled_up := (base_up * cos(roll_rad) + base_right * sin(roll_rad)).normalized()
	var final_right := rolled_up.cross(pitched_fwd).normalized()
	return Basis(final_right, rolled_up, pitched_fwd).orthonormalized()

func _snap_height_at_distance(dist: float) -> void:
	var pt := _sample_wrapped(dist)
	var gy := _raycast_ground_broad(pt.x, pt.z, global_position.y)
	global_position = Vector3(pt.x, gy, pt.z)
	var ph := _sample_wrapped(dist + HORSE_CENTER_Z)
	var gy_h := _raycast_ground_broad(ph.x, ph.z, gy)
	_horse_world_pos = Vector3(ph.x, gy_h, ph.z)
	_update_pose_on_route(1.0)

func _update_pose_on_route(blend: float) -> void:
	# =========================================================================
	# 1. CARROSSE (ancré strictement sur ses 4 roues : Z = -1.68 m à +0.97 m)
	# =========================================================================
	var p_curr := _sample_wrapped(_distance)
	var p_ahead := _sample_wrapped(_distance + 1.8)
	var p_behind := _sample_wrapped(_distance - 1.8)
	var fwd_c := p_ahead - p_behind
	fwd_c.y = 0.0
	fwd_c = fwd_c.normalized() if fwd_c.length_squared() > 0.0001 else Vector3.BACK

	var ref_y_c := global_position.y
	var p_rear := p_curr + fwd_c * REAR_WHEEL_Z
	var p_front := p_curr + fwd_c * FRONT_WHEEL_Z
	var y_rear := _raycast_ground_near(p_rear.x, p_rear.z, ref_y_c)
	var y_front := _raycast_ground_near(p_front.x, p_front.z, ref_y_c)

	# Hauteur exacte à Z=0 sur la droite reliant roues arrière et roues avant
	var target_y_c := lerpf(y_rear, y_front, CARRIAGE_ZERO_T)
	var pitch_c := clampf(atan2(y_front - y_rear, WHEELBASE), deg_to_rad(-25.0), deg_to_rad(25.0))

	var right_c := Vector3.UP.cross(fwd_c).normalized()
	var y_left_c := _raycast_ground_near(p_curr.x + right_c.x * 0.90, p_curr.z + right_c.z * 0.90, target_y_c)
	var y_right_c := _raycast_ground_near(p_curr.x - right_c.x * 0.90, p_curr.z - right_c.z * 0.90, target_y_c)
	var roll_c := clampf(atan2(y_right_c - y_left_c, 1.80) * 0.60, deg_to_rad(-10.0), deg_to_rad(10.0))

	global_position.x = p_curr.x
	global_position.z = p_curr.z
	global_position.y = lerpf(global_position.y, target_y_c, minf(blend * 2.0, 1.0))

	var tgt_basis_c := _build_ground_basis(fwd_c, pitch_c, roll_c)
	var cur_q_c := global_transform.basis.orthonormalized().get_rotation_quaternion()
	global_transform.basis = Basis(cur_q_c.slerp(tgt_basis_c.get_rotation_quaternion(), blend))

	# =========================================================================
	# 2. CHEVAL ARTICULÉ (posé indépendamment sur ses 4 sabots à d + 4.15 m)
	# =========================================================================
	var d_horse := _distance + HORSE_CENTER_Z
	var p_h_curve := _sample_wrapped(d_horse)
	var p_h_ahead := _sample_wrapped(d_horse + 1.4)
	var p_h_behind := _sample_wrapped(d_horse - 1.4)
	var fwd_h := p_h_ahead - p_h_behind
	fwd_h.y = 0.0
	fwd_h = fwd_h.normalized() if fwd_h.length_squared() > 0.0001 else fwd_c

	# Maintenir une distance d'attelage cohérente depuis le palonnier pour que les brancards
	# ne s'arrachent jamais du harnais, même dans les fortes pentes ou virages serrés
	var hitch_world := global_transform * HITCH_MASTER_POS
	var to_horse_xz := Vector3(p_h_curve.x - hitch_world.x, 0.0, p_h_curve.z - hitch_world.z)
	var dir_hitch_xz := to_horse_xz.normalized() if to_horse_xz.length_squared() > 0.01 else fwd_h
	var rest_horiz_hitch_to_horse := HORSE_CENTER_Z - HITCH_MASTER_POS.z # 1.57 m
	var p_h_xz := Vector3(hitch_world.x, 0.0, hitch_world.z) + dir_hitch_xz * rest_horiz_hitch_to_horse

	var ref_y_h := _horse_world_pos.y if _initialized else target_y_c
	var p_h_back := p_h_xz - fwd_h * 0.90
	var p_h_front := p_h_xz + fwd_h * 0.85
	var y_h_back := _raycast_ground_near(p_h_back.x, p_h_back.z, ref_y_h)
	var y_h_front := _raycast_ground_near(p_h_front.x, p_h_front.z, ref_y_h)
	var y_h_mid := _raycast_ground_near(p_h_xz.x, p_h_xz.z, ref_y_h)

	# Empêcher les sabots de s'enfoncer tout en gardant un contact naturel avec la terre
	var target_y_h := maxf(lerpf(y_h_back, y_h_front, 0.514), y_h_mid - 0.06)
	var pitch_h := clampf(atan2(y_h_front - y_h_back, 1.75), deg_to_rad(-28.0), deg_to_rad(28.0))

	var right_h := Vector3.UP.cross(fwd_h).normalized()
	var y_h_left := _raycast_ground_near(p_h_xz.x + right_h.x * 0.45, p_h_xz.z + right_h.z * 0.45, target_y_h)
	var y_h_right := _raycast_ground_near(p_h_xz.x - right_h.x * 0.45, p_h_xz.z - right_h.z * 0.45, target_y_h)
	var roll_h := clampf(atan2(y_h_right - y_h_left, 0.90) * 0.55, deg_to_rad(-10.0), deg_to_rad(10.0))

	var tgt_pos_h := Vector3(p_h_xz.x, target_y_h, p_h_xz.z)
	var tgt_basis_h := _build_ground_basis(fwd_h, pitch_h, roll_h)
	if blend >= 0.99:
		_horse_world_pos = tgt_pos_h
		_horse_world_basis = tgt_basis_h
	else:
		_horse_world_pos.x = tgt_pos_h.x
		_horse_world_pos.z = tgt_pos_h.z
		_horse_world_pos.y = lerpf(_horse_world_pos.y, tgt_pos_h.y, minf(blend * 2.2, 1.0))
		var cur_q_h := _horse_world_basis.orthonormalized().get_rotation_quaternion()
		_horse_world_basis = Basis(cur_q_h.slerp(tgt_basis_h.get_rotation_quaternion(), blend))

	var horse_center_xform := Transform3D(_horse_world_basis, _horse_world_pos)
	if _horse_armature != null:
		# Dans Cheval_Armature, le cheval est modélisé centré à Z=+4.15, Y=0.0
		_horse_armature.global_transform = horse_center_xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -HORSE_CENTER_Z))

	# Mettre à jour la collision et l'audio du cheval sur sa position articulée réelle
	var inv_root := global_transform.affine_inverse()
	if _horse_collider != null:
		var local_h := inv_root * horse_center_xform
		_horse_collider.transform = local_h * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, 0.0))
	if is_instance_valid(_hooves_audio):
		_hooves_audio.position = inv_root * (horse_center_xform * Vector3(0.0, 0.30, 0.0))
	if is_instance_valid(_voice_audio):
		_voice_audio.position = inv_root * (horse_center_xform * Vector3(0.0, 1.85, 1.05))

	# =========================================================================
	# 3. BRANCARDS EN BOIS PIVOTANTS (chacun articulé sur son propre collier de joint !)
	# =========================================================================
	if _body_pivot != null:
		var inv_body := _body_pivot.global_transform.affine_inverse()
		var avg_pitch := 0.0
		var avg_yaw := 0.0
		var shaft_configs := [
			[_shaft_pivot_r, HITCH_R_IN_BODY, HORSE_HARNESS_R_LOCAL, SHAFT_REST_R_VEC],
			[_shaft_pivot_l, HITCH_L_IN_BODY, HORSE_HARNESS_L_LOCAL, SHAFT_REST_L_VEC],
		]
		for cfg in shaft_configs:
			var piv: Node3D = cfg[0]
			if piv == null:
				continue
			var hitch_b: Vector3 = cfg[1]
			var harness_l: Vector3 = cfg[2]
			var rest_v: Vector3 = cfg[3]
			var harness_in_body := inv_body * (horse_center_xform * harness_l)
			var v_live := harness_in_body - hitch_b
			var rest_yaw := atan2(rest_v.x, rest_v.z)
			var live_yaw := atan2(v_live.x, maxf(v_live.z, 0.45))
			var rel_yaw := clampf(live_yaw - rest_yaw, deg_to_rad(-32.0), deg_to_rad(32.0))
			var rest_pitch := atan2(rest_v.y, Vector2(rest_v.x, rest_v.z).length())
			var live_pitch := atan2(v_live.y, maxf(Vector2(v_live.x, v_live.z).length(), 0.45))
			var rel_pitch := clampf(live_pitch - rest_pitch, deg_to_rad(-28.0), deg_to_rad(28.0))
			var tgt_b := Basis(Vector3.UP, rel_yaw) * Basis(Vector3.RIGHT, -rel_pitch)
			if blend >= 0.99:
				piv.basis = tgt_b
			else:
				var cur_q := piv.basis.orthonormalized().get_rotation_quaternion()
				piv.basis = Basis(cur_q.slerp(tgt_b.get_rotation_quaternion(), minf(blend * 2.5, 1.0)))
			avg_pitch += rel_pitch * 0.5
			avg_yaw += rel_yaw * 0.5
		_shafts_rel_pitch = avg_pitch
		_shafts_rel_yaw = avg_yaw

	# =========================================================================
	# 4. RÊNES DYNAMIQUES (mors gauche/droit maintenus sur la tête du cheval)
	# =========================================================================
	if _reins_skeleton != null and _bit_l_idx >= 0 and _bit_r_idx >= 0:
		var inv_reins := _reins_skeleton.global_transform.affine_inverse()
		var bit_l_local := inv_reins * (horse_center_xform * BIT_L_HORSE_LOCAL)
		var bit_r_local := inv_reins * (horse_center_xform * BIT_R_HORSE_LOCAL)
		_reins_skeleton.set_bone_pose_position(_bit_l_idx, bit_l_local)
		_reins_skeleton.set_bone_pose_position(_bit_r_idx, bit_r_local)

func _raycast_ground_near(x: float, z: float, ref_y: float) -> float:
	var space := get_world_3d().direct_space_state
	if space == null:
		return ref_y
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(x, ref_y + 3.5, z),
		Vector3(x, ref_y - 6.0, z),
		1
	)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return hit.position.y
	return _raycast_ground_broad(x, z, ref_y)

func _raycast_ground_broad(x: float, z: float, fallback: float) -> float:
	var space := get_world_3d().direct_space_state
	if space == null:
		return fallback
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(x, 45.0, z),
		Vector3(x, -15.0, z),
		1
	)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return hit.position.y
	return fallback

# Helpers publics pour tests et débogage
func get_route_length() -> float:
	return _curve_length

func get_current_distance() -> float:
	return _distance

func get_wheel_nodes() -> Array[Node3D]:
	return _wheel_nodes

func get_horse_world_position() -> Vector3:
	return _horse_world_pos

func get_shafts_angles_deg() -> Vector2:
	return Vector2(rad_to_deg(_shafts_rel_pitch), rad_to_deg(_shafts_rel_yaw))

func get_audio_players() -> Dictionary:
	return {
		"wheels": _wheels_audio,
		"hooves": _hooves_audio,
		"voice": _voice_audio,
		"creak": _creak_audio,
	}

func teleport_to_distance(dist: float) -> void:
	_distance = fposmod(dist, maxf(_curve_length, 1.0))
	_snap_height_at_distance(_distance)
