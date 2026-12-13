extends "res://scripts/collectible.gd"

static func plant(parent: Node3D, zone: String, sites: Array[Vector3]) -> void:
	var mesh := _rosette()
	for i in sites.size():
		var aloe := new()
		aloe.name = "Aloe%d" % i
		aloe.pickup_id = "aloe/%s/%d" % [zone, i]
		aloe.item_id = "aloe"
		# Keep the interaction ray above the ground.
		aloe.position = sites[i] + Vector3.UP * 0.3
		var art := MeshInstance3D.new()
		art.mesh = mesh
		art.position.y = -0.32
		art.rotation.y = i * 2.4
		aloe.add_child(art)
		aloe.add_to_group("healing_aloe")
		parent.add_child(aloe)

func interaction_text() -> String:
	return Localization.t("world.pick_aloe")

# Two spirals of fleshy, ridged leaves with luminous tips.
static func _rosette() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission = Color(0.4, 0.85, 0.55)
	surface.set_material(mat)
	for i in 17:
		var t := i / 16.0
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var side := out.cross(Vector3.UP) * (0.085 - t * 0.04)
		var base := out * 0.025
		var mid := out * lerpf(0.22, 0.05, t) + Vector3.UP * lerpf(0.16, 0.32, t)
		var tip := out * lerpf(0.49, 0.04, t) + Vector3.UP * lerpf(0.21, 0.66, t)
		var ridge := mid + Vector3.UP * 0.038 - out * 0.03
		for edge in [mid + side, mid - side]:
			for point in [base, edge, ridge, ridge, edge, tip]:
				var color := Color("28895c") if point == edge else Color("60da87")
				if point == base: color = Color("10473f")
				if point == tip: color = Color("e3ffaf")
				surface.set_color(color)
				surface.add_vertex(point)
	surface.generate_normals()
	return surface.commit()
