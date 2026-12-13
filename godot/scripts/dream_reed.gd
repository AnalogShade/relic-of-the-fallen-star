extends MeshInstance3D
## Naël's dream reed. One faceted, vertex-coloured surface along local +Y.
const LENGTH := 0.78
const SIDES := 12
const GOLD := Color("dda95c")
const WRAP := Color("14505a")
const JADE := Color("76f4d4")
const WOOD := Color("ad6036")
const DARK := Color("351e25")

func _init() -> void:
	name = "DreamReed"
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_band(surface, 0, 0.045, 0.017, 0.026, DARK)
	_band(surface, 0.045, 0.056, 0.027, 0.027, GOLD)
	_band(surface, 0.056, 0.704, 0.024, 0.021, WOOD)
	for start in [0.07, 0.252, 0.607]:
		_band(surface, start, start + 0.098, 0.026, 0.026, WRAP)
		for offset in [0.0, 0.091]:
			_band(surface, start + offset, start + offset + 0.007, 0.027, 0.027, GOLD)
		for offset in [0.018, 0.075]:
			_band(surface, start + offset, start + offset + 0.005, 0.0265, 0.0265, JADE)
	_band(surface, 0.704, 0.74, 0.022, 0.033, GOLD)
	_band(surface, 0.74, 0.762, 0.033, 0.033, WRAP)
	_band(surface, 0.747, 0.755, 0.034, 0.034, JADE)
	_band(surface, 0.762, LENGTH, 0.033, 0.036, GOLD)
	_band(surface, LENGTH, LENGTH, 0.036, 0.019, GOLD)
	_band(surface, LENGTH, LENGTH - 0.04, 0.019, 0.0, DARK)
	surface.generate_normals()
	mesh = surface.commit()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.48
	material_override = finish

func _band(surface: SurfaceTool, start: float, end: float, r1: float, r2: float, color: Color) -> void:
	for i in SIDES:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SIDES)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i+1) / SIDES)
		var points := [a*r1 + Vector3.UP*start, b*r1 + Vector3.UP*start,
				b*r2 + Vector3.UP*end, a*r2 + Vector3.UP*end]
		surface.set_color(color.darkened(0.12 if color == WOOD and i % 2 else 0.0))
		for index in [0, 3, 2, 0, 2, 1]:
			surface.add_vertex(points[index])

func exhale(origin: Vector3, direction: Vector3) -> void:
	var mist := CPUParticles3D.new()
	mist.amount = 18
	mist.lifetime = 0.24
	mist.explosiveness = 0.96
	mist.one_shot = true
	mist.direction = direction
	mist.spread = 21.0
	mist.gravity = Vector3.UP * 1.6
	mist.initial_velocity_min = 0.7
	mist.initial_velocity_max = 2.4
	mist.scale_amount_min = 0.35
	var mote := SphereMesh.new()
	mote.radius = 0.012
	mote.height = 0.024
	mote.radial_segments = 6
	mote.rings = 3
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.vertex_color_use_as_albedo = true
	mote.material = light
	mist.mesh = mote
	mist.color_ramp = Gradient.new()
	mist.color_ramp.colors = PackedColorArray([Color("cbfffa"), Color("68e7cc00")])
	get_parent().add_child(mist)
	mist.global_position = origin
	mist.finished.connect(mist.queue_free)
	mist.restart()
