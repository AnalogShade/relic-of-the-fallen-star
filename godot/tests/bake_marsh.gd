extends SceneTree
## Run headless. Rebuild the small shared resources only when editing the wetland.
const M = preload("res://scripts/marsh_shape.gd")
const DIR = "res://assets/environment/marsh/"
var soil = SurfaceTool.new()
var water = SurfaceTool.new()
var reeds = SurfaceTool.new()
var wood = preload("res://scripts/earthbeat_plants.gd").new()


func _initialize():
	run.call_deferred()


func run():
	DirAccess.make_dir_recursive_absolute(DIR)
	seed(7531)
	for st in [soil, water, reeds]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	disk(M.CENTER, M.RADII, M.LEVEL, Vector2.ZERO, 28)
	for i in M.POOLS.size():
		var p = M.POOLS[i]
		disk(Vector2(p.x, p.z), Vector2(p.w, p.w * 0.62), p.y, M.SLOPES[i], 4, true)
	# A gently sloping berm closes the basin. The outer skirt sinks into the original soil.
	rings(
		M.CENTER,
		M.RADII,
		[
			Vector2(0.76, -1.14),
			Vector2(0.90, -0.54),
			Vector2(0.975, -0.04),
			Vector2(1.022, 0.17),
			Vector2(1.063, 0.20),
			Vector2(1.22, -0.90),
			Vector2(1.29, -1.55)
		]
	)
	for island in M.ISLANDS:
		rings(
			Vector2(island.x, island.z),
			Vector2(island.y, island.y * 0.88),
			[
				Vector2(0, 0.33),
				Vector2(0.42, 0.33),
				Vector2(0.69, 0.22),
				Vector2(0.91, 0.025),
				Vector2(1.18, -0.48),
				Vector2(1.55, -1.12)
			]
		)
	for i in 84:
		var a = TAU * i / 84
		var pos = M.CENTER + M.RADII * Vector2.from_angle(a) * M.edge(a) * randf_range(0.89, 0.995)
		if i % 5 != 0:
			rushes(pos)
		if i % 4 == 1:
			tangle(pos, a + PI)
	for island in M.ISLANDS:
		for i in 12:
			var a = TAU * i / 12
			var p = Vector2(island.x, island.z) + Vector2.from_angle(a) * island.y * 0.92
			if i % 4 != 0:
				rushes(p)
			if i in [2, 6, 10]:
				tangle(p, a)
	for i in 38:
		var a = randf() * TAU
		var p = M.CENTER + Vector2.from_angle(a) * M.RADII * randf_range(0.48, 0.94)
		for k in randi_range(3, 10):
			pad(p + Vector2.from_angle(randf() * TAU) * randf_range(0, 0.72))
	save(soil, "bank")
	save(water, "surface")
	save(reeds, "rushes")
	save(wood.st, "wood")
	await preload("res://tests/finish_audio.gd").drain(self)
	quit()


func save(st, key):
	st.generate_normals()
	st.index()
	var mesh = st.commit()
	print(key, " ", mesh.surface_get_array_len(0), " vertices")
	var result = ResourceSaver.save(mesh, DIR + key + ".res", ResourceSaver.FLAG_COMPRESS)
	assert(result == OK)


func ring(center, radii, f, h, slope = Vector2.ZERO):
	var row = []
	for i in 97:
		var a = TAU * i / 96
		var offset = Vector2.from_angle(a) * radii * f * M.edge(a)
		var p = center + offset
		row.append(Vector3(p.x, h + offset.dot(slope), p.y))
	return row


func strip(st, a, b):
	for i in 96:
		for p in [a[i], b[i], b[i + 1], a[i], b[i + 1], a[i + 1]]:
			st.set_uv(Vector2(p.x, p.z) * 0.34)
			st.add_vertex(p)


func disk(c, r, h, slope, n, puddle = false):
	var prev = ring(c, r, 0, h, slope)
	for j in range(1, n + 1):
		var row = ring(c, r, float(j) / n, h, slope)
		strip(water, prev, row)
		prev = row
	if puddle:
		# Close the shallow rim against uneven terrain, including under a footstep ripple.
		strip(water, prev, ring(c, r, 1.025, h - 0.14, slope))


func rings(c, r, profile):
	var prev = []
	for v in profile:
		var row = ring(c, r, v.x, M.LEVEL + v.y)
		if v.x > 0.43:
			for i in row.size():
				row[i].y += sin(i * TAU / 8) * 0.032 + cos(i * TAU / 16) * 0.029
		if not prev.is_empty():
			strip(soil, prev, row)
		prev = row


func tangle(p, a):
	var o = Vector3(p.x, M.LEVEL, p.y)
	for i in 5:
		var dir = Vector3(cos(a), 0, sin(a)).rotated(Vector3.UP, randf_range(-1.21, 1.21))
		var side = dir.cross(Vector3.UP)
		var span = randf_range(1.15, 3.35)
		wood.wood(
			o - dir * 0.8 - Vector3.UP * 0.38,
			o + side * randf_range(-1.4, 1.4) + Vector3.UP * randf_range(0.46, 1.48),
			o + dir * span - side * 0.75 + Vector3.UP * randf_range(-0.6, 0.68),
			o + dir * (span + 0.45) - Vector3.UP * 0.34,
			randf_range(0.12, 0.26),
			0.027
		)


func rushes(p):
	for i in 14:
		var a = randf() * TAU
		var d = Vector3(cos(a), 0, sin(a))
		var o = Vector3(p.x, M.LEVEL - 0.30, p.y) + d * randf_range(0, 0.57)
		var side = d.cross(Vector3.UP) * randf_range(0.012, 0.04)
		var h = randf_range(0.55, 1.45)
		var mid = o + Vector3.UP * h * 0.67 + d * 0.11
		var top = o + Vector3.UP * h + d * randf_range(0.18, 0.67)
		reeds.set_color(Color("7d783d").lerp(Color("bd8542"), randf()))
		for v in [o - side, mid - side, mid + side, o - side, mid + side, o + side, mid - side, top, mid + side]:
			reeds.add_vertex(v)


func pad(p):
	var o = Vector3(p.x, M.LEVEL + randf_range(0.013, 0.032), p.y)
	var a = randf() * TAU
	var r = randf_range(0.065, 0.21)
	reeds.set_color(Color("555e26").lerp(Color("a18736"), randf()))
	for i in 10:
		reeds.add_vertex(o)
		for j in [i, i + 1]:
			reeds.add_vertex(o + Vector3(cos(a + j * 0.58), 0.048, sin(a + j * 0.58)) * r)
