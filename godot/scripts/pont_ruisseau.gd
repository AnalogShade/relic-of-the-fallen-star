@tool
extends Node3D
## Pont médiéval rustique en bois de chêne et culées de pierre enjambant le ruisseau
## près du départ du joueur (Z ≈ +2.0, X ∈ [-6.8, +6.4]).
## Utilise les textures PBR bois/pierre du projet avec UV explicites orientés
## dans le sens de la longueur sur chaque rampe, poutre, poteau et madrier.

const WORLD_TEX_DIR := "res://assets/environment/world/"

const BRIDGE_POS := Vector3(-0.2, 1.72, 2.0)
const HALF_SPAN := 6.6        # Longueur totale du tablier : 13.2 m (X = -6.8 à +6.4)
const APPROACH_EXT := 1.0     # Rampes douces d'accès ancrées dans les berges
const DECK_HALF_W := 2.25     # Largeur totale : 4.5 m (voie utile ~4.0 m)
const ARCH_HEIGHT := 0.42     # Flèche douce au centre du pont (Y ≈ 2.14 m)
const RAIL_HEIGHT := 1.08     # Hauteur des garde-corps

# Axes locaux d'allongement d'une pièce de bois
const AXIS_X := 0
const AXIS_Y := 1
const AXIS_Z := 2

var _built := false

func _ready() -> void:
	if _built:
		return
	_built = true
	position = BRIDGE_POS
	_build_bridge()

# Same footprint for the vegetation batches and their harvest prompts.
static func covers_plant(x: float, z: float) -> bool:
	return absf(x - BRIDGE_POS.x) <= HALF_SPAN + APPROACH_EXT and absf(z - BRIDGE_POS.z) <= DECK_HALF_W

static func deck_surface_y(local_x: float) -> float:
	var ax := absf(local_x)
	if ax <= HALF_SPAN:
		var t := clampf(ax / HALF_SPAN, 0.0, 1.0)
		return ARCH_HEIGHT * pow(cos(t * PI * 0.5), 1.35)
	var over := clampf((ax - HALF_SPAN) / APPROACH_EXT, 0.0, 1.0)
	return -0.24 * over

static func deck_slope_angle(local_x: float) -> float:
	var eps := 0.15
	var y0 := deck_surface_y(local_x - eps)
	var y1 := deck_surface_y(local_x + eps)
	return atan2(y1 - y0, 2.0 * eps)

func _load_tex(filename: String) -> Texture2D:
	var path := WORLD_TEX_DIR + filename
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _make_pbr_mat(albedo_file: String, normal_file: String, rough_file: String, tint: Color, rough_val: float, normal_strength: float = 0.90, triplanar: bool = false, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	var alb := _load_tex(albedo_file)
	if alb:
		mat.albedo_texture = alb
	if not normal_file.is_empty():
		var nrm := _load_tex(normal_file)
		if nrm:
			mat.normal_enabled = true
			mat.normal_texture = nrm
			mat.normal_scale = normal_strength
	if not rough_file.is_empty():
		var rgh := _load_tex(rough_file)
		if rgh:
			mat.roughness_texture = rgh
	mat.roughness = rough_val
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	mat.uv1_world_triplanar = false
	return mat

func _make_iron_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.13, 0.125)
	mat.metallic = 0.72
	mat.roughness = 0.48
	return mat

## Crée un pavé de bois dont les UV des 4 faces longitudinales suivent TOUJOURS
## le sens réel du fil du bois le long de `long_axis` (AXIS_X, AXIS_Y ou AXIS_Z).
## `grain_along_u = true` si la texture a ses fibres horizontales (ex: sill_wood),
## `grain_along_u = false` si ses fibres sont verticales (ex: oak_wood, dark_timber).
func _create_grained_box_mesh(size: Vector3, long_axis: int, grain_along_u: bool, uv_density: float, mat: Material, uv_seed: float = 0.0) -> ArrayMesh:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)

	# 6 faces : [normale, axe U face, axe V face, demi-largeur U, demi-hauteur V, demi-profondeur, index axe U, index axe V]
	var face_defs := [
		[Vector3(0, 1, 0),  Vector3(1, 0, 0),  Vector3(0, 0, 1),  hx, hz, hy, AXIS_X, AXIS_Z], # +Y (dessus)
		[Vector3(0, -1, 0), Vector3(1, 0, 0),  Vector3(0, 0, -1), hx, hz, hy, AXIS_X, AXIS_Z], # -Y (dessous)
		[Vector3(1, 0, 0),  Vector3(0, 0, -1), Vector3(0, 1, 0),  hz, hy, hx, AXIS_Z, AXIS_Y], # +X (droite)
		[Vector3(-1, 0, 0), Vector3(0, 0, 1),  Vector3(0, 1, 0),  hz, hy, hx, AXIS_Z, AXIS_Y], # -X (gauche)
		[Vector3(0, 0, 1),  Vector3(1, 0, 0),  Vector3(0, 1, 0),  hx, hy, hz, AXIS_X, AXIS_Y], # +Z (avant)
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0),  hx, hy, hz, AXIS_X, AXIS_Y], # -Z (arrière)
	]

	var off_u := fmod(absf(uv_seed * 0.37), 1.0)
	var off_v := fmod(absf(uv_seed * 0.61), 1.0)

	for f in face_defs:
		var n: Vector3 = f[0]
		var ax_u: Vector3 = f[1]
		var ax_v: Vector3 = f[2]
		var du: float = f[3]
		var dv: float = f[4]
		var dn: float = f[5]
		var u_axis_id: int = f[6]
		var v_axis_id: int = f[7]

		var len_u := du * 2.0 * uv_density
		var len_v := dv * 2.0 * uv_density

		# Décide si on échange U et V pour aligner le fil de la texture sur `long_axis`
		var swap_uv := false
		if u_axis_id == long_axis:
			swap_uv = not grain_along_u
		elif v_axis_id == long_axis:
			swap_uv = grain_along_u

		var c := n * dn
		var p0 := c - ax_u * du - ax_v * dv
		var p1 := c + ax_u * du - ax_v * dv
		var p2 := c + ax_u * du + ax_v * dv
		var p3 := c - ax_u * du + ax_v * dv

		var uv0 := Vector2(0.0, 0.0)
		var uv1 := Vector2(len_u, 0.0)
		var uv2 := Vector2(len_u, len_v)
		var uv3 := Vector2(0.0, len_v)
		if swap_uv:
			uv0 = Vector2(uv0.y, uv0.x)
			uv1 = Vector2(uv1.y, uv1.x)
			uv2 = Vector2(uv2.y, uv2.x)
			uv3 = Vector2(uv3.y, uv3.x)

		var uv_off := Vector2(off_u, off_v)
		uv0 += uv_off; uv1 += uv_off; uv2 += uv_off; uv3 += uv_off

		# En Godot (SurfaceTool), les faces avant (front-facing) sont en sens HORAIRE (CW)
		# vu depuis l'extérieur (+n), ce qui correspond à (p1 - p0).cross(p2 - p0).dot(n) <= 0.0 !
		var tri_n := (p1 - p0).cross(p2 - p0)
		if tri_n.dot(n) <= 0.0:
			st.set_normal(n); st.set_uv(uv0); st.add_vertex(p0)
			st.set_normal(n); st.set_uv(uv1); st.add_vertex(p1)
			st.set_normal(n); st.set_uv(uv2); st.add_vertex(p2)
			st.set_normal(n); st.set_uv(uv0); st.add_vertex(p0)
			st.set_normal(n); st.set_uv(uv2); st.add_vertex(p2)
			st.set_normal(n); st.set_uv(uv3); st.add_vertex(p3)
		else:
			st.set_normal(n); st.set_uv(uv0); st.add_vertex(p0)
			st.set_normal(n); st.set_uv(uv2); st.add_vertex(p2)
			st.set_normal(n); st.set_uv(uv1); st.add_vertex(p1)
			st.set_normal(n); st.set_uv(uv0); st.add_vertex(p0)
			st.set_normal(n); st.set_uv(uv3); st.add_vertex(p3)
			st.set_normal(n); st.set_uv(uv2); st.add_vertex(p2)

	st.generate_tangents()
	return st.commit()

func _add_stone_or_iron_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _add_wood_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot: Vector3, mat: Material, long_axis: int, grain_along_u: bool, uv_density: float = 0.65, uv_seed: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _create_grained_box_mesh(size, long_axis, grain_along_u, uv_density, mat, uv_seed)
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _add_wood_beam_between(parent: Node3D, node_name: String, a: Vector3, b: Vector3, width: float, height: float, mat: Material, grain_along_u: bool, uv_density: float = 0.65, uv_seed: float = 0.0) -> MeshInstance3D:
	var delta := b - a
	var length := delta.length()
	if length < 0.01:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	# La longueur de la poutre est TOUJOURS sur AXIS_Z -> fil du bois garanti sur toute la longueur !
	mi.mesh = _create_grained_box_mesh(Vector3(width, height, length), AXIS_Z, grain_along_u, uv_density, mat, uv_seed)
	mi.position = (a + b) * 0.5
	var dir := delta / length
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	mi.basis = Basis.looking_at(dir, up_ref)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _build_bridge() -> void:
	# 1. Matériaux PBR fidèles au style médiéval du jeu
	# - cabin_door_oak_wood_albedo.png : grain VERTICAL (grain_along_u = false)
	# - cabin_interior_Bois miel - charpente brun très sombre.png : grain VERTICAL (grain_along_u = false)
	# - cabin_window_sill_wood_albedo.png : grain HORIZONTAL (grain_along_u = true)
	var plank_mat_a := _make_pbr_mat(
		"cabin_door_oak_wood_albedo.png",
		"cabin_door_oak_wood_normal.png",
		"cabin_door_oak_wood_roughness.png",
		Color(0.84, 0.74, 0.62),
		0.86, 0.95, false
	)
	var plank_mat_b := _make_pbr_mat(
		"cabin_door_oak_wood_albedo.png",
		"cabin_door_oak_wood_normal.png",
		"cabin_door_oak_wood_roughness.png",
		Color(0.75, 0.65, 0.53),
		0.90, 0.95, false
	)
	var timber_mat := _make_pbr_mat(
		"cabin_interior_Bois miel - charpente brun très sombre.png",
		"cabin_dark_timber_normal.png",
		"",
		Color(0.82, 0.72, 0.62),
		0.84, 0.90, false
	)
	var rail_wood_mat := _make_pbr_mat(
		"cabin_window_sill_wood_albedo.png",
		"cabin_window_sill_wood_normal.png",
		"",
		Color(0.76, 0.64, 0.50),
		0.82, 0.85, false
	)
	var stone_mat := _make_pbr_mat(
		"cabin_hearth_stone_albedo.png",
		"cabin_hearth_stone_normal.png",
		"cabin_hearth_stone_roughness.png",
		Color(0.78, 0.76, 0.72),
		0.92, 1.05, true, Vector3(0.42, 0.42, 0.42)
	)
	var iron_mat := _make_iron_mat()

	var visuals := Node3D.new()
	visuals.name = "BridgeVisuals"
	add_child(visuals)

	# 2. Culées en pierre ancrées dans les deux berges
	for side_sign in [-1.0, 1.0]:
		var sx: float = side_sign * (HALF_SPAN - 0.55)
		var tag := "West" if side_sign < 0.0 else "East"
		_add_stone_or_iron_box(
			visuals, "AbutmentCore_%s" % tag,
			Vector3(1.85, 2.55, DECK_HALF_W * 2.0 + 0.50),
			Vector3(sx, -1.28, 0.0),
			Vector3.ZERO, stone_mat
		)
		for z_sign in [-1.0, 1.0]:
			var wing_tag := "%s_%s" % [tag, "N" if z_sign < 0.0 else "S"]
			_add_stone_or_iron_box(
				visuals, "WingWall_%s" % wing_tag,
				Vector3(1.65, 1.45, 0.52),
				Vector3(side_sign * (HALF_SPAN + 0.42), -0.45, z_sign * (DECK_HALF_W + 0.24)),
				Vector3(0.0, -side_sign * z_sign * 0.24, 0.0), stone_mat
			)
			_add_stone_or_iron_box(
				visuals, "WingCap_%s" % wing_tag,
				Vector3(1.75, 0.14, 0.62),
				Vector3(side_sign * (HALF_SPAN + 0.42), 0.30, z_sign * (DECK_HALF_W + 0.24)),
				Vector3(0.0, -side_sign * z_sign * 0.24, 0.0), stone_mat
			)

	# 3. Quatre grandes poutres longitudinales en arche (grain dans la longueur !)
	var stringer_zs := [-1.96, -0.68, 0.68, 1.96]
	var seg_count := 12
	for iz in range(stringer_zs.size()):
		var sz: float = stringer_zs[iz]
		var is_outer := (iz == 0 or iz == stringer_zs.size() - 1)
		var beam_w := 0.24 if is_outer else 0.20
		var beam_h := 0.34 if is_outer else 0.28
		for s in range(seg_count):
			var x0 := lerpf(-HALF_SPAN - 0.15, HALF_SPAN + 0.15, float(s) / float(seg_count))
			var x1 := lerpf(-HALF_SPAN - 0.15, HALF_SPAN + 0.15, float(s + 1) / float(seg_count))
			var p0 := Vector3(x0, deck_surface_y(x0) - 0.24, sz)
			var p1 := Vector3(x1, deck_surface_y(x1) - 0.24, sz)
			_add_wood_beam_between(visuals, "Stringer_%d_%d" % [iz, s], p0, p1, beam_w, beam_h, timber_mat, false, 0.50, float(iz * 13 + s))

	# Contrefiches obliques médiévales (grain le long de la contrefiche)
	for side_sign in [-1.0, 1.0]:
		var foot_x: float = side_sign * (HALF_SPAN - 1.25)
		var head_x: float = side_sign * 2.15
		var foot_y := -0.92
		var head_y := deck_surface_y(head_x) - 0.26
		for iz in [0, 3]:
			var sz: float = stringer_zs[iz]
			_add_wood_beam_between(
				visuals, "KneeBrace_%s_%d" % ["W" if side_sign < 0.0 else "E", iz],
				Vector3(foot_x, foot_y, sz),
				Vector3(head_x, head_y, sz),
				0.22, 0.24, timber_mat, false, 0.50, float(iz) + side_sign * 3.0
			)
		_add_wood_box(
			visuals, "LowerTie_%s" % ("W" if side_sign < 0.0 else "E"),
			Vector3(0.24, 0.24, DECK_HALF_W * 2.0 - 0.18),
			Vector3(foot_x, foot_y + 0.05, 0.0),
			Vector3.ZERO, timber_mat, AXIS_Z, false, 0.50, side_sign
		)

	# Traverses transversales sous le tablier (longues sur AXIS_Z)
	var post_xs := [-6.2, -4.15, -2.08, 0.0, 2.08, 4.15, 6.2]
	for px in post_xs:
		_add_wood_box(
			visuals, "CrossBeam_%.1f" % px,
			Vector3(0.22, 0.22, DECK_HALF_W * 2.0 + 0.14),
			Vector3(px, deck_surface_y(px) - 0.36, 0.0),
			Vector3.ZERO, timber_mat, AXIS_Z, false, 0.50, px
		)

	# 4. Madriers transversaux en chêne du tablier (longueur sur AXIS_Z -> grain dans la longueur du madrier)
	var plank_count := 48
	var total_deck_len := (HALF_SPAN + 0.45) * 2.0
	var pitch := total_deck_len / float(plank_count)
	for i in range(plank_count):
		var lx := -HALF_SPAN - 0.45 + (float(i) + 0.5) * pitch
		var ly := deck_surface_y(lx)
		var slope := deck_slope_angle(lx)
		var h_var := sin(float(i) * 3.71) * 0.006
		var len_var := cos(float(i) * 2.13) * 0.04
		var p_mat := plank_mat_a if (i % 2 == 0) else plank_mat_b
		_add_wood_box(
			visuals, "DeckPlank_%02d" % i,
			Vector3(pitch - 0.018, 0.10, DECK_HALF_W * 2.0 + len_var),
			Vector3(lx, ly - 0.05 + h_var, 0.0),
			Vector3(0.0, 0.0, slope),
			p_mat, AXIS_Z, false, 0.52, float(i) * 1.7
		)

	# Bordures chasse-roues en bois (grain dans la longueur de la poutre !)
	for z_sign in [-1.0, 1.0]:
		var cz: float = z_sign * (DECK_HALF_W - 0.24)
		for s in range(seg_count):
			var x0 := lerpf(-HALF_SPAN - 0.25, HALF_SPAN + 0.25, float(s) / float(seg_count))
			var x1 := lerpf(-HALF_SPAN - 0.25, HALF_SPAN + 0.25, float(s + 1) / float(seg_count))
			var p0 := Vector3(x0, deck_surface_y(x0) + 0.07, cz)
			var p1 := Vector3(x1, deck_surface_y(x1) + 0.07, cz)
			_add_wood_beam_between(visuals, "WheelCurb_%s_%d" % ["N" if z_sign < 0.0 else "S", s], p0, p1, 0.16, 0.14, timber_mat, false, 0.52, float(s) + z_sign * 5.0)

	# 5. Garde-corps médiévaux en bois (poteaux grain vertical, rampes & croisillons grain sur la longueur !)
	for z_sign in [-1.0, 1.0]:
		var rz: float = z_sign * (DECK_HALF_W - 0.10)
		var side_tag := "N" if z_sign < 0.0 else "S"

		for ip in range(post_xs.size()):
			var px: float = post_xs[ip]
			var is_end := (ip == 0 or ip == post_xs.size() - 1)
			var p_w := 0.22 if is_end else 0.17
			var p_h := (RAIL_HEIGHT + 0.16) if is_end else RAIL_HEIGHT
			var base_y := deck_surface_y(px) - 0.28
			var post_center_y := base_y + (p_h + 0.28) * 0.5
			# Poteau vertical : grain sur AXIS_Y
			_add_wood_box(
				visuals, "Post_%s_%d" % [side_tag, ip],
				Vector3(p_w, p_h + 0.28, p_w),
				Vector3(px, post_center_y, rz),
				Vector3.ZERO, timber_mat, AXIS_Y, false, 0.55, float(ip) + z_sign * 7.0
			)
			var top_y := deck_surface_y(px) + p_h
			_add_wood_box(
				visuals, "PostCapBase_%s_%d" % [side_tag, ip],
				Vector3(p_w + 0.06, 0.055, p_w + 0.06),
				Vector3(px, top_y + 0.025, rz),
				Vector3.ZERO, rail_wood_mat, AXIS_X, true, 0.65, float(ip)
			)
			_add_wood_box(
				visuals, "PostCapTop_%s_%d" % [side_tag, ip],
				Vector3(p_w * 0.72, 0.05, p_w * 0.72),
				Vector3(px, top_y + 0.07, rz),
				Vector3.ZERO, rail_wood_mat, AXIS_X, true, 0.65, float(ip) + 3.0
			)
			_add_stone_or_iron_box(
				visuals, "IronBracket_%s_%d" % [side_tag, ip],
				Vector3(p_w + 0.04, 0.11, p_w + 0.04),
				Vector3(px, deck_surface_y(px) + 0.05, rz),
				Vector3.ZERO, iron_mat
			)

		# Travées : main courante, lisse basse et croisillons en X — TOUS avec grain sur la longueur !
		for ip in range(post_xs.size() - 1):
			var xa: float = post_xs[ip]
			var xb: float = post_xs[ip + 1]
			var ya := deck_surface_y(xa)
			var yb := deck_surface_y(xb)
			_add_wood_beam_between(
				visuals, "TopRail_%s_%d" % [side_tag, ip],
				Vector3(xa, ya + RAIL_HEIGHT - 0.06, rz),
				Vector3(xb, yb + RAIL_HEIGHT - 0.06, rz),
				0.14, 0.10, rail_wood_mat, true, 0.58, float(ip * 5) + z_sign
			)
			_add_wood_beam_between(
				visuals, "LowRail_%s_%d" % [side_tag, ip],
				Vector3(xa, ya + 0.28, rz),
				Vector3(xb, yb + 0.28, rz),
				0.10, 0.08, rail_wood_mat, true, 0.58, float(ip * 7) + z_sign
			)
			_add_wood_beam_between(
				visuals, "BraceA_%s_%d" % [side_tag, ip],
				Vector3(xa + 0.10, ya + 0.30, rz),
				Vector3(xb - 0.10, yb + RAIL_HEIGHT - 0.10, rz),
				0.08, 0.08, rail_wood_mat, true, 0.62, float(ip * 11) + z_sign
			)
			_add_wood_beam_between(
				visuals, "BraceB_%s_%d" % [side_tag, ip],
				Vector3(xa + 0.10, ya + RAIL_HEIGHT - 0.10, rz),
				Vector3(xb - 0.10, yb + 0.30, rz),
				0.08, 0.08, rail_wood_mat, true, 0.62, float(ip * 13) + z_sign
			)

	_build_collisions()

func _build_collisions() -> void:
	var deck_body := StaticBody3D.new()
	deck_body.name = "BridgeDeckCollider"
	deck_body.collision_layer = 1
	deck_body.collision_mask = 0
	add_child(deck_body)

	var faces := PackedVector3Array()
	var col_segs := 28
	var x_start := -(HALF_SPAN + APPROACH_EXT)
	var x_end := HALF_SPAN + APPROACH_EXT
	var half_w := DECK_HALF_W - 0.08
	for s in range(col_segs):
		var x0 := lerpf(x_start, x_end, float(s) / float(col_segs))
		var x1 := lerpf(x_start, x_end, float(s + 1) / float(col_segs))
		var y0 := deck_surface_y(x0)
		var y1 := deck_surface_y(x1)
		var v00 := Vector3(x0, y0, -half_w)
		var v01 := Vector3(x0, y0, half_w)
		var v10 := Vector3(x1, y1, -half_w)
		var v11 := Vector3(x1, y1, half_w)
		faces.append(v00); faces.append(v10); faces.append(v11)
		faces.append(v00); faces.append(v11); faces.append(v01)

	var deck_shape := ConcavePolygonShape3D.new()
	deck_shape.set_faces(faces)
	var deck_col := CollisionShape3D.new()
	deck_col.name = "DeckSurfaceShape"
	deck_col.shape = deck_shape
	deck_body.add_child(deck_col)

	var rail_body := StaticBody3D.new()
	rail_body.name = "BridgeRailingCollider"
	rail_body.collision_layer = 4
	rail_body.collision_mask = 0
	add_child(rail_body)

	for z_sign in [-1.0, 1.0]:
		var rcol := CollisionShape3D.new()
		rcol.name = "RailBox_%s" % ("N" if z_sign < 0.0 else "S")
		var rbox := BoxShape3D.new()
		rbox.size = Vector3(HALF_SPAN * 2.0 + 0.4, 1.35, 0.28)
		rcol.shape = rbox
		rcol.position = Vector3(0.0, 0.72, z_sign * (DECK_HALF_W - 0.08))
		rail_body.add_child(rcol)
