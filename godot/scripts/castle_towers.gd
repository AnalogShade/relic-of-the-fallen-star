@tool
extends RefCounted
## Rebuild the tower caps on the local copy of CastleArchitecture.
## Each pair is (eave, apex) in the source export. Gables and timber share
## these surfaces with the cones. Keep their geometry and the existing timber.
const CLAY := "UV • Chene_planches"
const SLATE := "UV • Ardoises_bleutees"
const FLAG := "Mat_Toile_Rouge.001"
const PROFILES := [Vector2(19.5, 22.5), Vector2(21.5, 25.5), Vector2(30.1, 32.9),
		Vector2(30.5, 33.5), Vector2(47.75, 53.25)]
const MAPS := "res://assets/environment/castle/"
const SIDES := 32
const POLE_TOP := 56.9

var _clay := SurfaceTool.new()
var _slate := SurfaceTool.new()
var _trim := SurfaceTool.new()
var _peaks := {}
var _mast := Vector3.ZERO


func rebuild(mesh: ArrayMesh, architecture: MeshInstance3D) -> void:
	for surface in [_clay, _slate, _trim]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(mesh.get_surface_count() - 1, -1, -1):
		var source := mesh.surface_get_material(index)
		if source == null:
			continue
		if source.resource_name in [CLAY, SLATE]:
			_replace_cones(mesh, index, source)

	if _peaks.is_empty():
		return
	_commit(_clay, mesh, _tiles(true))
	_commit(_slate, mesh, _tiles(false))
	var metal := StandardMaterial3D.new()
	metal.resource_name = "Tower caps and flashing"
	metal.vertex_color_use_as_albedo = true
	metal.metallic = 0.64
	metal.roughness = 0.39
	_commit(_trim, mesh, metal)
	if _mast != Vector3.ZERO:
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			if mat != null and mat.resource_name == FLAG:
				mesh.surface_remove(i)
				_add_flag(architecture)
				break


func _tiles(clay: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.resource_name = "Terracotta" if clay else "Slate"
	mat.shader = preload("res://shaders/castle_roof.gdshader")
	if clay:
		mat.set_shader_parameter("tiles", preload(MAPS + "terracotta_albedo.png"))
		mat.set_shader_parameter("normal_map", preload(MAPS + "terracotta_normal.png"))
		mat.set_shader_parameter("roughness_map", preload(MAPS + "terracotta_roughness.png"))
	else:
		mat.set_shader_parameter("tiles", preload(MAPS + "slate_albedo.png"))
		mat.set_shader_parameter("normal_map", preload(MAPS + "slate_normal.png"))
		mat.set_shader_parameter("roughness_map", preload(MAPS + "slate_roughness.png"))
	return mat


func _commit(surface: SurfaceTool, mesh: ArrayMesh, material: Material) -> void:
	surface.set_material(material)
	surface.index()
	surface.generate_tangents()
	surface.commit(mesh)


func _replace_cones(mesh: ArrayMesh, index: int, source: Material) -> void:
	var arrays := mesh.surface_get_arrays(index)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	var clay := source.resource_name == CLAY
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i + 1]]
		var c := points[indices[i + 2]]
		var low := minf(a.y, minf(b.y, c.y))
		var high := maxf(a.y, maxf(b.y, c.y))
		var roof := false
		for profile: Vector2 in PROFILES:
			if absf(low - profile.x) > 0.01:
				continue
			if absf(high - profile.x) < 0.01:
				roof = true # Flat underside of the old cone.
			elif absf(high - profile.y) < 0.01:
				roof = true
				var apex := a if a.y == high else (b if b.y == high else c)
				if not _peaks.has(apex):
					_peaks[apex] = true
					var center := Vector3(apex.x, profile.x, apex.z)
					var rim := a if a.y == low else b
					_tower(center, center.distance_to(rim), clay)
			break
		if not roof:
			keep.append(indices[i])
			keep.append(indices[i + 1])
			keep.append(indices[i + 2])
	if not clay:
		# Keep the flat blue gables and the square roof beside the keep. Lay
		# the new slate horizontally on each face, at the same scale as the cones.
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		_slate.set_color(Color(1, 0.5, 1))
		for idx in keep:
			var normal := normals[idx]
			var across := Vector3.RIGHT
			if absf(normal.y) < 0.99:
				across = Vector3.UP.cross(normal).normalized()
			var up := normal.cross(across)
			var uv := Vector2(points[idx].dot(across) / 3.2, -points[idx].dot(up) / 1.18)
			_slate.set_normal(normal)
			_slate.set_uv(uv)
			_slate.add_vertex(points[idx])
		mesh.surface_remove(index)
		return
	# Extend the authored pole to leave room for the larger cloth.
	for i in points.size():
		if points[i].y > 55.7:
			points[i].y = POLE_TOP
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = keep
	mesh.surface_remove(index)
	var slot := mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(slot, source)


func _tower(center: Vector3, old_radius: float, clay: bool) -> void:
	var keep := center.y > 45.0
	var radius := old_radius + 0.26
	var height := old_radius * (1.54 if clay else 1.76)
	if keep:
		height = 5.5
		_mast = Vector3(center.x, POLE_TOP, center.z)
	var dark := Color(0.19, 0.15, 0.12)
	var brass := Color(0.67, 0.49, 0.24)
	var eave := Vector2(radius, 0.0)
	_band(_trim, center, Vector2(0.01, -0.04), Vector2(radius - 0.05, -0.04), dark)
	_band(_trim, center, Vector2(radius - 0.05, -0.04), eave, dark)
	_band(_trim, center, eave, Vector2(radius, 0.10), dark)
	_band(_trim, center, Vector2(radius, 0.10), Vector2(radius + 0.02, 0.14), brass)

	# Wrap four courses at a time. Integer repeats close the seam and drop
	# with circumference, keeping tile width similar all the way to the cap.
	var bands := maxi(1, roundi(height / 1.12))
	var foot := Vector2(radius + 0.02, 0.14)
	var tone := fposmod(center.x * 0.73 + center.z, 1.0)
	for i in bands:
		var t := float(i + 1) / bands
		var r := lerpf(radius, 0.17, t) * (1.0 - 0.15 * (1.0 - exp(-7.0 * t)))
		var head := Vector2(r, lerpf(0.14, height - 0.18, t))
		var repeats := maxi(1, roundi((foot.x + r) * PI / 3.2))
		_band(_clay if clay else _slate, center, foot, head, Color(t, tone, 1), repeats)
		foot = head

	var collar := Vector2(0.19, foot.y)
	_band(_trim, center, foot, collar, dark)
	_band(_trim, center, collar, Vector2(0.135, height), brass)
	_band(_trim, center, Vector2(0.135, height), Vector2(0.035, height + 0.31), brass)
	if keep:
		# Two small brass bands clamp the cloth to the mast.
		for offset in [-0.27, -2.19]:
			_band(_trim, _mast, Vector2(0.095, offset - 0.045), Vector2(0.095, offset + 0.045), brass)
	var tip := _mast if keep else center + Vector3.UP * (height + 0.31)
	_band(_trim, tip, Vector2(0.05, -0.06), Vector2(0.12, 0.04), brass)
	_band(_trim, tip, Vector2(0.12, 0.04), Vector2(0.001, 0.26), brass)


# A surface of revolution between two (radius, height) points.
func _band(tool: SurfaceTool, center: Vector3, lower: Vector2, upper: Vector2,
		color: Color, repeats := 1) -> void:
	var slope := Vector2(upper.y - lower.y, lower.x - upper.x).normalized()
	tool.set_color(color)
	for i in SIDES:
		for corner in [0, 1, 2, 2, 1, 3]:
			var u := float(i + (corner & 1)) / SIDES
			var ring := lower if corner < 2 else upper
			var angle := TAU * u
			var radial := Vector3(cos(angle), 0.0, sin(angle))
			tool.set_normal(radial * slope.x + Vector3.UP * slope.y)
			tool.set_uv(Vector2(u * repeats, 1.0 if corner < 2 else 0.0))
			tool.add_vertex(center + radial * ring.x + Vector3.UP * ring.y)


func _add_flag(architecture: MeshInstance3D) -> void:
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.subdivide_width = 47
	cloth.subdivide_depth = 19
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/castle_flag.gdshader")
	cloth.material = material
	var flag := MeshInstance3D.new()
	flag.name = "KeepFlag"
	flag.mesh = cloth
	flag.position = _mast - Vector3.UP * 1.23
	flag.rotation.y = PI * 0.5 - 0.35
	flag.custom_aabb = AABB(Vector3(-0.1, -2, -1.2), Vector3(4.1, 3.5, 2.4))
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	architecture.add_child(flag)
