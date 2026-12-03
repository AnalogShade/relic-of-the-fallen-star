class_name FlightWindVFX
extends Node3D

## Effet visuel 3D de rubans blancs de déplacement d'air pour Naël.
## - En vol plané (gliding) : les rubans se forment devant Naël et filent vers
##   la caméra en passant sur les côtés/haut/bas, donnant l'impression de fendre l'air.
## - En chute rapide : les rubans basculent à la verticale et remontent le long
##   de Naël et de la caméra.

const RIBBON_SHADER_PATH := "res://shaders/flight_wind_ribbon.gdshader"

@export_group("Rubans de Vent")
## Nombre total de rubans 3D simultanés dans le tunnel d'air
@export_range(6, 40, 1) var ribbon_count: int = 26
## Couleur et transparence globale des rubans blancs
@export var ribbon_color: Color = Color(0.97, 0.99, 1.0, 0.68)
## Largeur de base des rubans (en mètres)
@export_range(0.01, 0.15, 0.002) var base_width: float = 0.048
## Longueur minimale / maximale d'un ruban (en mètres)
@export var ribbon_length_range: Vector2 = Vector2(3.2, 6.2)
## Vitesse de défilement des rubans en vol plané (m/s)
@export_range(4.0, 40.0, 0.5) var glide_flow_speed: float = 17.5
## Vitesse de défilement des rubans en chute rapide (m/s)
@export_range(4.0, 45.0, 0.5) var fall_flow_speed: float = 21.5

@export_group("Déclenchement & Transitions")
## Activer également les rubans verticaux lors d'une chute rapide
@export var enable_fast_fall: bool = true
## Vitesse de chute verticale (-velocity.y) à partir de laquelle l'effet de chute apparaît
@export_range(6.0, 22.0, 0.5) var fast_fall_threshold: float = 11.5
## Vitesse de chute pour atteindre l'intensité maximale en chute libre
@export_range(12.0, 32.0, 0.5) var fast_fall_full_speed: float = 19.0
## Vitesse d'apparition / disparition (fondu)
@export_range(1.0, 12.0, 0.1) var fade_in_speed: float = 4.2
@export_range(1.0, 12.0, 0.1) var fade_out_speed: float = 3.2

@export_group("Couloir autour de la Caméra")
## Rayon horizontal min/max du tunnel en vol plané (cadre bien l'écran tout en laissant Naël dégagé)
@export var glide_radius_x: Vector2 = Vector2(0.90, 2.65)
## Rayon vertical min/max du tunnel en vol plané
@export var glide_radius_y: Vector2 = Vector2(0.68, 1.65)
## Distance d'apparition devant la caméra et de sortie derrière elle (mètres)
@export var glide_spawn_ahead: float = 14.5
@export var glide_despawn_behind: float = -1.5
## Rayon du cylindre vertical autour de Naël pendant une chute rapide
@export var fall_radius: Vector2 = Vector2(1.45, 3.6)

var multimesh_instance: MultiMeshInstance3D
var multimesh: MultiMesh
var shader_material: ShaderMaterial

var current_intensity: float = 0.0
var glide_weight: float = 0.0
var fall_weight: float = 0.0
var smoothed_forward: Vector3 = Vector3.FORWARD
var current_flow_axis: Vector3 = Vector3.FORWARD

# État interne par ruban
var _along: PackedFloat32Array = PackedFloat32Array()
var _angle: PackedFloat32Array = PackedFloat32Array()
var _rad_t: PackedFloat32Array = PackedFloat32Array()
var _length: PackedFloat32Array = PackedFloat32Array()
var _speed_mul: PackedFloat32Array = PackedFloat32Array()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _width_mul: PackedFloat32Array = PackedFloat32Array()
var _wave_amp: PackedFloat32Array = PackedFloat32Array()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	_rng.seed = 48151623
	_build_multimesh()
	_init_ribbons()
	if multimesh_instance:
		multimesh_instance.visible = false


func _build_multimesh() -> void:
	var mesh := _create_ribbon_mesh(24)

	shader_material = ShaderMaterial.new()
	if ResourceLoader.exists(RIBBON_SHADER_PATH):
		shader_material.shader = load(RIBBON_SHADER_PATH)
	shader_material.set_shader_parameter("ribbon_color", ribbon_color)
	shader_material.set_shader_parameter("base_width", base_width)

	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = ribbon_count

	multimesh_instance = MultiMeshInstance3D.new()
	multimesh_instance.name = "WindRibbonsMultiMesh"
	multimesh_instance.multimesh = multimesh
	multimesh_instance.material_override = shader_material
	multimesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh_instance.ignore_occlusion_culling = true
	multimesh_instance.extra_cull_margin = 32.0
	multimesh_instance.custom_aabb = AABB(Vector3(-30.0, -30.0, -30.0), Vector3(60.0, 60.0, 60.0))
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
	_angle.resize(ribbon_count)
	_rad_t.resize(ribbon_count)
	_length.resize(ribbon_count)
	_speed_mul.resize(ribbon_count)
	_phase.resize(ribbon_count)
	_width_mul.resize(ribbon_count)
	_wave_amp.resize(ribbon_count)

	for i in range(ribbon_count):
		_respawn_ribbon(i, true)


func _respawn_ribbon(i: int, randomize_along: bool) -> void:
	var span := glide_spawn_ahead - glide_despawn_behind
	if randomize_along:
		_along[i] = glide_despawn_behind + _rng.randf() * span
	else:
		_along[i] = glide_spawn_ahead + _rng.randf_range(0.0, 3.5)

	# Répartition angulaire homogène avec légère variation pour éviter les paquets
	var sector := (float(i) / float(max(1, ribbon_count))) * TAU
	_angle[i] = sector + _rng.randf_range(-0.42, 0.42)
	_rad_t[i] = _rng.randf()
	_length[i] = _rng.randf_range(ribbon_length_range.x, ribbon_length_range.y)
	_speed_mul[i] = _rng.randf_range(0.78, 1.28)
	_phase[i] = _rng.randf_range(0.0, TAU)
	_width_mul[i] = _rng.randf_range(0.65, 1.35)
	_wave_amp[i] = _rng.randf_range(0.05, 0.14)


func update_wind(
	delta: float,
	is_gliding: bool,
	player_velocity: Vector3,
	player_pos: Vector3,
	camera: Camera3D
) -> void:
	if multimesh == null or multimesh_instance == null:
		return

	# 1. Calcul des intensités cibles (vol plané vs chute rapide)
	var horiz_speed := Vector2(player_velocity.x, player_velocity.z).length()
	var target_glide := 0.0
	if is_gliding:
		# Légèrement proportionnel à la vitesse horizontale, tout en restant bien présent en plané
		target_glide = clampf(0.72 + (horiz_speed / 12.0) * 0.28, 0.65, 1.0)

	var target_fall := 0.0
	if enable_fast_fall and not is_gliding and player_velocity.y < -fast_fall_threshold:
		var fall_speed := -player_velocity.y
		target_fall = clampf(
			(fall_speed - fast_fall_threshold) / maxf(0.1, fast_fall_full_speed - fast_fall_threshold),
			0.0,
			1.0
		)

	var g_rate := fade_in_speed if target_glide > glide_weight else fade_out_speed
	var f_rate := fade_in_speed if target_fall > fall_weight else fade_out_speed
	glide_weight = move_toward(glide_weight, target_glide, g_rate * delta)
	fall_weight = move_toward(fall_weight, target_fall, f_rate * delta)

	current_intensity = clampf(maxf(glide_weight, fall_weight), 0.0, 1.0)
	if current_intensity <= 0.002 or camera == null:
		multimesh_instance.visible = false
		return

	multimesh_instance.visible = true

	# 2. Détermination de l'axe d'écoulement et du repère de tunnel
	var cam_pos := camera.global_position
	var cam_forward := -camera.global_basis.z
	if cam_forward.length_squared() < 0.0001:
		cam_forward = Vector3.FORWARD
	cam_forward = cam_forward.normalized()

	# En vol plané : axe orienté vers l'avant de la caméra (les rubans viennent droit vers elle)
	# avec une légère inclinaison selon le mouvement réel pour un ressenti naturel en virage
	var desired_glide_forward := cam_forward
	if horiz_speed > 0.6:
		var move_dir := Vector3(player_velocity.x, player_velocity.y * 0.25, player_velocity.z).normalized()
		desired_glide_forward = cam_forward.lerp(move_dir, 0.22).normalized()

	# Lissage doux pour un léger effet d'inertie aérodynamique lors des virages
	var smooth_t := 1.0 - exp(-8.5 * delta)
	if smoothed_forward.length_squared() < 0.001:
		smoothed_forward = desired_glide_forward
	else:
		smoothed_forward = smoothed_forward.slerp(desired_glide_forward, smooth_t).normalized()

	# Pondération entre mode vol plané (horizontal vers caméra) et mode chute (vertical ascendant)
	var total_w := glide_weight + fall_weight
	var fall_blend := fall_weight / maxf(0.0001, total_w)

	# En vol plané : local +Z du ruban = smoothed_forward (tête u=0 côté caméra, queue u=1 loin devant)
	# En chute rapide : local +Z du ruban = Vector3.DOWN (tête u=0 en haut, queue u=1 en bas -> ruban remonte !)
	var flow_axis := smoothed_forward.lerp(Vector3.DOWN, fall_blend)
	if flow_axis.length_squared() < 0.001:
		flow_axis = Vector3.DOWN
	flow_axis = flow_axis.normalized()
	current_flow_axis = flow_axis

	# Construction d'un repère orthonormé stable autour de flow_axis
	var ref_up := camera.global_basis.y
	if absf(flow_axis.dot(ref_up)) > 0.94:
		ref_up = -cam_forward
		if absf(flow_axis.dot(ref_up)) > 0.94:
			ref_up = Vector3.RIGHT
	var axis_right := ref_up.cross(flow_axis).normalized()
	var axis_up := flow_axis.cross(axis_right).normalized()

	# Origine du tunnel : ancrée sur la caméra en vol plané, centrée sur Naël en chute verticale
	var glide_origin := cam_pos
	var fall_origin := player_pos + Vector3(0.0, 0.8, 0.0)
	var tunnel_origin := glide_origin.lerp(fall_origin, fall_blend)
	global_position = tunnel_origin

	# Vitesse d'écoulement et longueur dynamiques
	var speed_boost := 1.0 + clampf(horiz_speed / 18.0, 0.0, 0.45)
	var base_flow_speed := lerpf(glide_flow_speed * speed_boost, fall_flow_speed, fall_blend)
	var length_boost := lerpf(1.0, 1.25, fall_blend)
	var span := glide_spawn_ahead - glide_despawn_behind

	# Mise à jour des paramètres shader (au cas où modifiés dans l'inspecteur)
	if shader_material:
		shader_material.set_shader_parameter("ribbon_color", ribbon_color)
		shader_material.set_shader_parameter("base_width", base_width)

	# 3. Avancement et placement de chaque ruban dans le MultiMesh
	var base_basis := Basis(axis_right, axis_up, flow_axis)

	for i in range(ribbon_count):
		_along[i] -= base_flow_speed * _speed_mul[i] * delta
		if _along[i] < glide_despawn_behind:
			_respawn_ribbon(i, false)

		# Position relative au tunnel_origin (local space du MultiMesh)
		var ang := _angle[i]
		var rt := _rad_t[i]
		var rx_glide := lerpf(glide_radius_x.x, glide_radius_x.y, rt)
		var ry_glide := lerpf(glide_radius_y.x, glide_radius_y.y, rt)
		var r_fall := lerpf(fall_radius.x, fall_radius.y, rt)

		var rx := lerpf(rx_glide, r_fall, fall_blend)
		var ry := lerpf(ry_glide, r_fall, fall_blend)

		# En chute rapide, éviter de placer un ruban pile devant Naël sur la ligne caméra -> joueur
		if fall_blend > 0.5:
			var lateral_x := cos(ang)
			if absf(lateral_x) < 0.32:
				var sign_x := 1.0 if lateral_x >= 0.0 else -1.0
				ang = atan2(sin(ang), sign_x * 0.42)

		var radial_offset := axis_right * (cos(ang) * rx) + axis_up * (sin(ang) * ry)
		# En chute, centrer la plage le long de Y autour du personnage (-10m à +10m)
		var along_pos := lerpf(_along[i], _along[i] - 8.0, fall_blend)
		var local_pos := radial_offset + flow_axis * along_pos

		var rib_len := _length[i] * length_boost
		var inst_basis := Basis(
			base_basis.x,
			base_basis.y,
			base_basis.z * rib_len
		)
		multimesh.set_instance_transform(i, Transform3D(inst_basis, local_pos))

		# Fondu doux en début et fin de parcours dans le couloir
		var norm_along := clampf((_along[i] - glide_despawn_behind) / maxf(0.01, span), 0.0, 1.0)
		var path_fade := smoothstep(0.0, 0.14, norm_along) * smoothstep(1.0, 0.78, norm_along)
		var life_alpha := current_intensity * path_fade

		multimesh.set_instance_custom_data(
			i,
			Color(life_alpha, _phase[i], _width_mul[i], _wave_amp[i])
		)


func get_debug_state() -> Dictionary:
	return {
		"visible": multimesh_instance.visible if multimesh_instance else false,
		"intensity": current_intensity,
		"glide_weight": glide_weight,
		"fall_weight": fall_weight,
		"ribbon_count": ribbon_count,
		"flow_axis": current_flow_axis,
	}
