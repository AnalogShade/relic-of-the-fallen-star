extends SceneTree
## Run headless against the assembled world. No runtime scatter or terrain probes.
const Road = preload("res://scripts/caravane_route_clearance.gd")
const Trails = preload("res://scripts/forest_trails.gd")
const Zone = preload("res://scripts/corrupted_forest_zone.gd")
const OUT = "res://assets/environment/thicket/"
const TREES = [
	"arbre_chene_torture",
	"arbre_macabre_grand",
	"arbre_mort_penche",
	"arbre_calcine_fendu",
	"sapin_corrompu_grand",
	"sapin_squelettique_tordu"
]
const GATES = {
	"east": Vector3(-180.8, 0.13, -152.25),
	"north": Vector3(-224, 1.28, -223),
	"matriarch": Vector3(-222.65, 1.16, -146.3)
}
const NESTS = [Vector2(-182, -162), Vector2(-234, -226), Vector2(-230, -150)]
var space: PhysicsDirectSpaceState3D
var road_points := PackedVector2Array()
var cells := {}
var st: SurfaceTool
var rng = RandomNumberGenerator.new()
var trunks := PackedVector4Array()
var gates := {}
var occupied: Array[Vector2] = []
var counts := {}


func _initialize():
	run.call_deferred()


func run():
	seed(473)
	set_meta("encounter_seed", 147)
	var world = load("res://scenes/world/open_world.tscn").instantiate()
	world.set_meta("baking_thicket", true)
	root.add_child(world)
	current_scene = world
	for i in 10:
		await physics_frame
	space = world.get_world_3d().direct_space_state
	var forest = world.get_node("ForetMalefique")
	for key in ["ArbresMacabres", "SapinsCorrompus", "SouchesEtTroncs", "RochesMalefiques", "GuardianGrove"]:
		for n in forest.get_node(key).get_children():
			if n.visible:
				occupied.append(Vector2(n.global_position.x, n.global_position.z))
	DirAccess.make_dir_recursive_absolute(OUT)
	rng.seed = 77198
	var caravan = world.get_node("CaravaneCircuit")
	for i in ceili(caravan.get_route_length() * 2):
		var p = caravan._sample_wrapped(i * 0.5)
		if p.x < -115 and p.z < -60:
			road_points.append(Vector2(p.x, p.z))
	place_gates()
	place_woods()
	var layout = Resource.new()
	layout.set_meta("cells", cells)
	layout.set_meta("trunks", trunks)
	layout.set_meta("gates", gates)
	save(layout, "layout")
	print("THICKET ", counts, " cells ", cells.size(), " gates ", gates)
	bake_twigs()
	bake_roots()
	world.queue_free()
	await preload("res://tests/finish_audio.gd").drain(self)
	quit()


func save(res, key):
	var err = ResourceSaver.save(res, OUT + key + ".res", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("Could not save " + key)
		quit(1)


func ground(p):
	var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 36, p.y), Vector3(p.x, 0, p.y), 1))
	if hit.is_empty() or hit.normal.y < 0.82 or not "Terrain" in str(hit.collider.get_path()):
		return {}
	return hit


func near_curve(p, radius):
	for point in road_points:
		if point.distance_squared_to(p) < radius * radius:
			return true
	return false


func add(kind, hit, scale, tree = false):
	var p = hit.position
	var basis = Basis(Vector3.UP, rr(-PI, PI))
	# Keep room for the third-person camera behind the player on the approach.
	# Still reserve this gap in the spacing grid so adjacent trunks can't fill it.
	for pose in gates.values():
		var local = pose.affine_inverse() * p
		if absf(local.x) < 2.85 and local.z > 7.5 and local.z < 12.8:
			if tree:
				occupied.append(Vector2(p.x, p.z))
			return
	if tree:
		if near_curve(Vector2(p.x, p.z), 5.65):
			return
		occupied.append(Vector2(p.x, p.z))
		trunks.append(Vector4(p.x, p.y, p.z, 0.49 * scale))
		p.y -= 0.12
	else:
		basis = Basis(Quaternion(Vector3.UP, hit.normal)) * basis
	var cell = Vector2i(floor(p.x / 30), floor(p.z / 30))
	if not cells.has(cell):
		cells[cell] = {}
	if not cells[cell].has(kind):
		cells[cell][kind] = PackedFloat32Array()
	# MultiMesh 3x4 row-major layout, ready for a single bulk upload.
	var b = basis.scaled(Vector3.ONE * scale)
	cells[cell][kind].append_array(
		PackedFloat32Array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z])
	)
	counts[kind] = counts.get(kind, 0) + 1


func place_gates():
	for id in GATES:
		var v = GATES[id]
		var p = Vector2(v.x, v.z)
		var h = ground(p)
		assert(not h.is_empty(), id)
		gates[id] = Transform3D(Basis(Vector3.UP, v.y), h.position)
		var side = Vector2(cos(v.y), -sin(v.y))
		for offset in range(-5, 6):
			var point = p + side.orthogonal() * offset
			var probe = space.intersect_ray(
				PhysicsRayQueryParameters3D.create(Vector3(point.x, 30, point.y), Vector3(point.x, 0, point.y), 1)
			)
			assert(
				not probe.is_empty() and "Terrain" in str(probe.collider.get_path()),
				"Blocked gateway approach: " + id
			)
		for k in [-1, 1]:
			for i in 3:
				var q = p + side * k * (3.75 + i * 2.55)
				var at = ground(q)
				if at.is_empty() or Road.distance_to_loop(q) < 5.8:
					continue
				add(TREES[i % 2], at, rr(1.14, 1.5), true)
				add("ronces_epineuses", at, 1.2)
		print("GATE ", id, " road=", Road.distance_to_loop(p))


func clear(p):
	if p.distance_to(Vector2(-260, -260)) < 17:
		return false
	if p.distance_to(Vector2(-187, -99)) < 4 or p.distance_to(Vector2(-215, -155)) < 4:
		return false
	for n in NESTS:
		if p.distance_to(n) < 9.6:
			return false
	for v in gates.values():
		var q = v.basis.inverse() * (Vector3(p.x, 0, p.y) - v.origin)
		if abs(q.x) < 3.6 and abs(q.z) < 8:
			return false
	return true


func place_woods():
	# Multiple staggered ranks around the perimeter, broken clumps inland.
	for i in 48:
		for j in 62:
			var p = Vector2(-281 + 3.0 * i + rr(-1, 1), -279 + 3.0 * j + rr(-1, 1))
			var depth = minf(-Zone.signed_distance(p), minf(p.x + 283, p.y + 282))
			if depth < 0.4 or not clear(p):
				continue
			var d = minf(Road.distance_to_loop(p), Trails.distance_to_path(p))
			if d < 5.8:
				continue
			var density = (
				0.84 if depth < 13.5 else (0.49 if d < 11 else 0.18 + 0.16 * sin(p.x * 0.27) * sin(p.y * 0.29))
			)
			if rr(0, 1) > density:
				continue
			var busy = false
			for q in occupied:
				if p.distance_squared_to(q) < 5.76:
					busy = true
					break
			if busy:
				continue
			var at = ground(p)
			if at.is_empty():
				continue
			add(TREES[rng.randi() % TREES.size()], at, rr(1.03, 1.6), true)
			if rr(0, 1) < 0.83:
				var under = ground(p + around() * 1.18)
				if not under.is_empty():
					add("arbuste_mort_tordu" if rr(0, 1) < 0.52 else "ronces_epineuses", under, rr(1.0, 1.62))
			scatter(p + around() * 1.45)
	# Keep the wheel tracks bare and leave spaces between clusters.
	for i in range(22, 28):
		var a = Road.LOOP_WAYPOINTS[i]
		var b = Road.LOOP_WAYPOINTS[i + 1]
		var side = (b - a).normalized().orthogonal()
		for k in [-1, 1]:
			for j in range(int(a.distance_to(b) / 1.55)):
				var p = a.lerp(b, (j * 1.55 + rr(0, 1.4)) / a.distance_to(b)) + side * k * rr(3.0, 5.3)
				if Zone.signed_distance(p) > 0 or not clear(p):
					continue
				scatter(p)
				if rr(0, 1) < 0.33:
					var h = ground(p + side * k * 1.4)
					if not h.is_empty():
						add("ronces_epineuses", h, rr(0.62, 1.1))
	# Low, forked branches break up gaps in the trees on the eastern ridge.
	for i in 64:
		var p = Vector2(rr(-187, -153), rr(-219, -175))
		if not Zone.is_in_forest(p) or not clear(p) or near_curve(p, 6.0):
			continue
		var h = ground(p)
		if not h.is_empty():
			add("arbuste_mort_tordu", h, rr(1.45, 2.15))
	for i in 580:
		var p = Vector2(rr(-281, -139), rr(-280, -94))
		if Zone.is_in_forest(p) and Road.distance_to_loop(p) > 4 and clear(p):
			scatter(p)


func scatter(p):
	for i in rng.randi_range(2, 4):
		var q = p + around() * rr(0, 0.84)
		var d = Road.distance_to_loop(q)
		if d < 2.75 or (d < 6.5 and near_curve(q, 2.85)):
			continue
		var h = ground(q)
		if h.is_empty():
			continue
		if i == 0:
			add(
				"feuilles_mortes_brindilles" if rr(0, 1) < 0.62 else "nappe_feuilles_dispersees",
				h,
				rr(0.4, 0.62 if d < 4 else 0.85)
			)
		else:
			add("twig", h, rr(0.55, 1.12))


func bake_twigs():
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	stick(Vector2(-0.42, 0), 1.06)
	stick(Vector2(-0.24, -0.18), 0.47)
	st.generate_normals()
	st.index()
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_color = Color(0.71, 0.64, 0.59, 1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.95
	st.set_material(mat)
	save(st.commit(), "twig")


func rr(a, b):
	return rng.randf_range(a, b)


func around():
	return Vector2.from_angle(rr(-PI, PI))


func vertex(p, c):
	st.set_color(c)
	st.add_vertex(p)


func tri(a, b, c, col):
	vertex(a, col)
	vertex(b, col)
	vertex(c, col)


func limb(a, b, r, t, col):
	var x = (b - a).normalized().cross(Vector3.UP).normalized()
	var y = x.cross((b - a).normalized())
	for i in 6:
		var q = x * cos(i * PI / 3) + y * sin(i * PI / 3)
		var w = x * cos((i + 1) * PI / 3) + y * sin((i + 1) * PI / 3)
		var shade = col * rr(0.8, 1.15)
		tri(a + q * r, b + q * t, b + w * t, shade)
		tri(a + q * r, b + w * t, a + w * r, shade)
		tri(a, a + w * r, a + q * r, Color("b08a62"))


func stick(p, l):
	var d = Vector2.from_angle(rr(-0.4, 0.4))
	var v = Vector3(d.x, 0, d.y) * l
	var r = l * rr(0.018, 0.036)
	var a = Vector3(p.x, r + 0.008, p.y)
	var b = a + v * 0.42 + Vector3.UP * r
	var c = b + v.rotated(Vector3.UP, rr(-0.37, 0.37)) * 0.33 - Vector3.UP * r
	var col = [Color("45332a"), Color("665447"), Color("4c413c"), Color("352c27")][rng.randi() % 4]
	limb(a, b, r, r * 0.78, col)
	limb(b, c, r * 0.78, r * 0.55, col)
	limb(c, c + v * 0.25 + Vector3.UP * 0.018, r * 0.55, r * 0.14, col)
	if l > 0.48:
		var f = v.rotated(Vector3.UP, rr(0.52, 1.12) * sign(rr(-1, 1))) * 0.28
		var e = b + f + Vector3.UP * rr(0, 0.075)
		limb(b, e, r * 0.59, r * 0.33, col)
		limb(e, e + f.rotated(Vector3.UP, -0.56) * 0.62, r * 0.33, r * 0.09, col)


func tube(points, r0, r1, surface):
	var prev = []
	var axis = Vector3.FORWARD
	for i in points.size():
		var tang = (points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]).normalized()
		axis = axis.slide(tang).normalized()
		var up = axis.cross(tang)
		var u = i / float(points.size() - 1)
		var ring = []
		for k in 13:
			var t = k * TAU / 12.0
			var rad = lerpf(r0, r1, u) * (1 + 0.09 * sin(t * 5 + u * 7))
			ring.append(points[i] + (axis * cos(t) + up * sin(t)) * rad)
			if i > 0 and k > 0:
				for pair in [[0, k - 1], [1, k - 1], [0, k], [0, k], [1, k - 1], [1, k]]:
					surface.set_uv(Vector2(pair[1] / 12.0, (i + pair[0]) * 0.086))
					surface.add_vertex([prev, ring][pair[0]][pair[1]])
		prev = ring


func bake_roots():
	# Random stream at the start of the approved eastern barrier capture.
	rng.seed = 240
	rng.state = -5938024308982204172
	var bark = SurfaceTool.new()
	var magic = SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	magic.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood = StandardMaterial3D.new()
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	wood.albedo_texture = load(
		"res://assets/environment/vegetation_corrompue/arbre_chene_torture_corrupt_bark_dark_albedo.png"
	)
	wood.albedo_color = Color("997680")
	var glow = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("fa4a91")
	glow.emission_enabled = true
	glow.emission = Color("ff2255")
	glow.emission_energy_multiplier = 2
	for n in 13:
		var points = []
		var vein = []
		var phase = n * 2.39
		var h = rr(0.58, 2.35)
		var width = rr(0.14, 0.33)
		for i in 49:
			var u = i / 48.0
			var a = u * TAU
			var p = Vector3(
				(u - 0.5) * 9.7,
				-0.52 + sin(u * PI) * h + 0.45 * sin(a * 1.6 + phase) + 0.13 * sin(a * 4 + phase),
				0.54 * cos(phase + a) + 0.19 * sin(phase + a * 3)
			)
			points.append(p)
			var r = lerpf(width, 0.07, u)
			vein.append(p + Vector3(0, sin(phase + a * 2.3), cos(phase + a * 2.3)) * r * 1.04)
		tube(points, width, 0.07, bark)
		if n % 2 == 0:
			tube(vein, 0.023, 0.012, magic)
		for k in 4:
			var pt = points[rng.randi_range(5, 43)]
			var dv = Vector3(rr(-0.48, 0.48), rr(0.23, 0.83), rr(0.14, 0.37))
			tube([pt, pt + dv * 0.52, pt + dv + Vector3(0.11, 0, 0)], 0.124, 0.002, bark)
	for k in [-1, 1]:
		for n in 3:
			var line = []
			for i in 21:
				var t = i / 20.0
				line.append(
					Vector3(
						k * (3.8 - 2.9 * t + sin(t * 6 + n) * 0.34),
						-0.3 + sin(t * 2.12) * rr(2.1, 2.25),
						0.5 * cos(t * 8 + n * 2)
					)
				)
			tube(line, 0.32, 0.006, bark)
	bark.set_material(wood)
	magic.set_material(glow)
	for surface in [bark, magic]:
		surface.generate_normals()
		surface.index()
	var mesh = bark.commit()
	magic.commit(mesh)
	save(mesh, "roots")
