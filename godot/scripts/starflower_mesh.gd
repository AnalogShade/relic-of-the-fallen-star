extends RefCounted
## One vertex-coloured surface per clump, built only when flowers appear.
static func build(cool: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := Color("96f9ff") if cool else Color("ffc676")
	var throat := Color("475fc3") if cool else Color("d45343")
	for i in 7:
		var angle := 2.4 * i
		var ray := Vector3(cos(angle), 0, sin(angle))
		var base := ray * sqrt(float(i)) * 0.115
		var top := base + ray * (0.04 + i * 0.012) + Vector3.UP * (0.76 - 0.061 * i)
		var axis := (Vector3.UP + ray * 0.6).normalized()
		var across := axis.cross(ray).normalized()
		var along := across.cross(axis)
		for j in 5:
			var a := TAU * j / 5.0
			var b := TAU * (j + 1) / 5.0
			var p := Vector3(cos(a), 0, sin(a)) * 0.011
			var q := Vector3(cos(b), 0, sin(b)) * 0.011
			_quad(st, base + p - Vector3.UP * 0.18, base + q - Vector3.UP * 0.18,
				top + q, top + p, Color("184136"), Color("89b851"))
			var leaf := Vector3(cos(a + angle), 0, sin(a + angle))
			var join := base.lerp(top, j * 0.105)
			_blade(st, join, leaf * 0.25, Vector3.UP * 0.145, 0.053, Color("12413c"), Color("96ce62"))
		for j in 8:
			var a := angle + TAU * j / 8.0
			var outward := along * cos(a) + across * sin(a)
			var length := 0.155 if j % 2 == 0 else 0.117
			_blade(st, top, outward * length, axis * 0.067, 0.043, throat, rim)
			var next := along * cos(a + PI/4) + across * sin(a + PI/4)
			_quad(st, top + outward * 0.033, top + next * 0.033,
				top + next * 0.015 + axis * 0.051, top + outward * 0.015 + axis * 0.051,
				Color("fcab32"), Color("fff9bd"))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.72
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission = Color.WHITE
	mat.emission_energy_multiplier = 0.42
	st.set_material(mat)
	st.generate_normals()
	return st.commit()

static func _blade(st: SurfaceTool, base: Vector3, span: Vector3, lift: Vector3, width: float, start: Color, end: Color) -> void:
	var crosswise := lift.cross(span).normalized() * width
	var prev := base
	var edge := crosswise * 0.04
	var tint := start
	for j in range(1, 5):
		var t := j * 0.25
		var point := base + span * t + lift * (t + 0.21 * sin(t * PI))
		var next := crosswise * (0.04 + 0.96 * sin(t * PI))
		var color := start.lerp(end, sqrt(t))
		_quad(st, prev - edge, prev + edge, point + next, point - next, tint, color)
		prev = point
		edge = next
		tint = color

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, low: Color, high: Color) -> void:
	for p in [a, b, c, a, c, d]:
		st.set_color(low if p == a or p == b else high)
		st.add_vertex(p)
