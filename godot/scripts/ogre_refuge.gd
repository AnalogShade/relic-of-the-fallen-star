extends Node3D
## Build a single static mesh with one surface per material. Local +Z faces the trail.
## Albedo, tangent-space normal and roughness. Baked by tools/bake_ogre_refuge.py.
const PINE := [
	preload("res://assets/environment/ogre_refuge/pine_albedo.png"),
	preload("res://assets/environment/ogre_refuge/pine_normal.png"),
	preload("res://assets/environment/ogre_refuge/pine_roughness.png"),
]
const HEWN := [
	preload("res://assets/environment/ogre_refuge/hewn_albedo.png"),
	preload("res://assets/environment/ogre_refuge/hewn_normal.png"),
	preload("res://assets/environment/ogre_refuge/hewn_roughness.png"),
]
const RINGS := [
	preload("res://assets/environment/ogre_refuge/rings_albedo.png"),
	preload("res://assets/environment/ogre_refuge/rings_normal.png"),
	preload("res://assets/environment/ogre_refuge/rings_roughness.png"),
]
const GRANITE := [
	preload("res://assets/environment/ogre_refuge/granite_albedo.png"),
	preload("res://assets/environment/ogre_refuge/granite_normal.png"),
	preload("res://assets/environment/ogre_refuge/granite_roughness.png"),
]
const CHAR := [
	preload("res://assets/environment/ogre_refuge/char_albedo.png"),
	preload("res://assets/environment/ogre_refuge/char_normal.png"),
	preload("res://assets/environment/ogre_refuge/char_roughness.png"),
]
const LOG := "log"
const END := "end"
const BURNT := "burnt"
const TIMBER := "timber"
const BEAM := "beam"
const CUT := "cut"
const SHAKE := "shake"
const STONE := "stone"
const BRASS := "brass"
const IRON := "iron"
const LIGHT := "light"
var batches := {}
var rng := RandomNumberGenerator.new()
var grain_rng := RandomNumberGenerator.new()

func welcome_guardian() -> void:
	var friend := preload("res://scenes/ogre_friend.tscn").instantiate() as Node3D
	friend.transform = $Fireside.transform
	add_child(friend)

func _ready() -> void:
	rng.seed = 2754
	grain_rng.seed = 6242
	_material(LOG, "fff8f1", PINE, 1.15)
	_material(END, "fff7e6", RINGS, .85)
	_material(BURNT, "fffafa", CHAR, 1.2)
	_material(TIMBER, "f2e5d7", HEWN, .86)
	_material(BEAM, "b6adab", HEWN, .96)
	_material(CUT, "fff9eb", HEWN, .93)
	_material(SHAKE, "74bbcc", HEWN, .9)
	_material(STONE, "e2e0da", GRANITE, 1.13)
	_material(BRASS, "e7aa52")
	_material(IRON, "4b4541")
	_material(LIGHT, "a45c28")
	_shell()
	_roof()
	_facade()
	_hearth()
	var mesh := ArrayMesh.new()
	for id in batches:
		var batch: SurfaceTool = batches[id]
		if id in [LOG, END, BURNT, TIMBER, BEAM, CUT, SHAKE]:
			batch.index()
			batch.generate_tangents()
		batch.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count()-1, id)
	batches.clear()
	var art := MeshInstance3D.new()
	art.name = "LogCabin"
	art.mesh = mesh
	art.visibility_range_end = 150.0
	$Cabin.add_child(art)

func _material(id: String, tint: String, maps := [], strength := 1.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.roughness = 0.86
	if not maps.is_empty():
		mat.albedo_texture = maps[0]
		mat.normal_enabled = true
		mat.normal_texture = maps[1]
		mat.normal_scale = strength
		mat.roughness = 1.0
		mat.roughness_texture = maps[2]
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.metallic_specular = .22
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		if id == STONE:
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3.ONE * .95
	if id == BURNT:
		mat.emission_enabled = true
		mat.emission_texture = preload("res://assets/environment/ogre_refuge/char_emission.png")
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = 1.75
	if id == BRASS or id == IRON:
		# A little pitting on the fittings, much shallower than on the stone.
		mat.metallic = .52 if id == BRASS else .68
		mat.normal_enabled = true
		mat.normal_texture = GRANITE[1]
		mat.normal_scale = .16
		mat.roughness_texture = GRANITE[2]
		mat.roughness = .65 if id == BRASS else .88
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3.ONE * 2.7
	if id == LIGHT:
		mat.emission_enabled = true
		mat.emission = Color("ff932b")
		mat.emission_energy_multiplier = 0.78
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch.set_material(mat)
	batches[id] = batch

func _box(id: String, at: Vector3, size: Vector3, tilt := 0.0, yaw := 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt)
	if id in [BEAM, CUT, TIMBER, SHAKE]:
		_wood(mesh, Transform3D(basis, at), id, size.max_axis_index())
	elif id == STONE:
		_stone(mesh, Transform3D(basis, at))
	else:
		batches[id].append_from(mesh, 0, Transform3D(basis, at))

func _round(id: String, at: Vector3, axis: Vector3, radius: float, length: float, sides := 10) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = sides
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	var frame := Transform3D(Basis(Quaternion(Vector3.UP, axis)), at)
	if id in [BEAM, SHAKE, BURNT]:
		var span := Vector2(.65, .65) if id == BURNT else Vector2(3.2, 1.6)
		_wood(mesh, frame, id, Vector3.AXIS_X, span)
	else:
		batches[id].append_from(mesh, 0, frame)

func _grain_offset() -> Vector2:
	return Vector2(grain_rng.randf(), grain_rng.randf())

func _wood(mesh: PrimitiveMesh, frame: Transform3D, id: String, along: int, span := Vector2(3.2, 1.6)) -> void:
	# Project in the unrotated board's own frame. The rake boards therefore
	# follow the pitch, while the stiles and the door run vertically.
	var a := mesh.get_mesh_arrays()
	var offset := _grain_offset()
	var tint := Color.WHITE.darkened(grain_rng.randf_range(0.0, .14))
	var batch: SurfaceTool = batches[id]
	var direction := Vector3.ZERO
	direction[along] = 1
	for i in a[Mesh.ARRAY_INDEX]:
		var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
		var n: Vector3 = a[Mesh.ARRAY_NORMAL][i]
		var u := direction
		if absf(n.dot(u)) > .95:
			u = Vector3.UP if along != Vector3.AXIS_Y else Vector3.RIGHT
		var uv := Vector2(p.dot(u), p.dot(u.cross(n))) / span
		batch.set_uv(uv + offset)
		batch.set_color(tint)
		batch.set_normal(frame.basis * n)
		batch.add_vertex(frame * p)

func _log(at: Vector3, axis: Vector3, radius: float, length: float, burnt := false) -> void:
	var trunk := CylinderMesh.new()
	trunk.radial_segments = 16
	trunk.rings = ceili(length * 1.8)
	trunk.height = length
	trunk.top_radius = radius * grain_rng.randf_range(.96, 1.04)
	trunk.bottom_radius = radius * grain_rng.randf_range(.96, 1.04)
	var frame := Transform3D(Basis(Quaternion(Vector3.UP, axis)), at)
	var a := trunk.get_mesh_arrays()
	var positions: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var offset := _grain_offset()
	var phase := TAU * offset.x
	var pitch := grain_rng.randf_range(.92, 1.13) / (0.67 if burnt else 3.2)
	var shade := grain_rng.randf_range(.84, 1.0)
	for i in positions.size():
		var p := positions[i]
		var radial := Vector2(p.x, p.z)
		var angle := radial.angle() + phase
		# Slightly lobed cross section, identical at the wrap seam and both cut rims.
		var swell := 1.0 + .031*sin(3*angle + p.y) + .019*cos(5*angle - p.y*2)
		positions[i] = Vector3(p.x*swell, p.y + radial.x*.045*sin(phase), p.z*swell)
		if absf(normals[i].y) > .9:
			uvs[i] = Vector2(.5, .5) + radial.rotated(phase) * (.48 / radius)
		else:
			# One full turn across V. Along U the knots retain a fixed physical scale.
			uvs[i] = offset + Vector2(p.y*pitch, uvs[i].x)
	for i in a[Mesh.ARRAY_INDEX]:
		var cap := absf(normals[i].y) > .9
		var batch: SurfaceTool = batches[BURNT if burnt else (END if cap else LOG)]
		var normal := frame.basis * normals[i]
		# Contact shading between neighbouring courses.
		var occlusion := 0.0 if cap or burnt else .48 * smoothstep(.52, .91, absf(normal.y))
		batch.set_color(Color.WHITE.darkened(1.0 - shade * (1.0 - occlusion)))
		batch.set_normal(normal)
		batch.set_uv(uvs[i])
		batch.add_vertex(frame * positions[i])

func _stone(mesh: PrimitiveMesh, frame: Transform3D, towards_fire := Vector3.ZERO) -> void:
	var a := mesh.get_mesh_arrays()
	var batch: SurfaceTool = batches[STONE]
	var tint := Color.WHITE.darkened(grain_rng.randf_range(.02, .24))
	for i in a[Mesh.ARRAY_INDEX]:
		var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
		var normal: Vector3 = frame.basis * a[Mesh.ARRAY_NORMAL][i]
		# Soot on the inner faces and different profiles for the hearth stones.
		var soot := smoothstep(.05, .95, normal.dot(towards_fire))
		if towards_fire != Vector3.ZERO:
			p.x *= 1.1 + .14*sin(28*p.y + frame.origin.x*6)
			p.z *= .86 + .1*cos(24*p.x)
		batch.set_color(tint.darkened(.72*soot))
		batch.set_normal(normal)
		batch.add_vertex(frame * p)

func _shell() -> void:
	_box(STONE, Vector3(0, 0.28, 0), Vector3(6.72, 1.56, 5.54))
	for row in 9:
		var y := 1.17 + row * 0.39
		for side in [-1.0, 1.0]:
			_log(Vector3(0, y, side*2.67), Vector3.RIGHT, .232, grain_rng.randf_range(7.12, 7.45))
			var end := rng.randf_range(3.04, 3.21)
			_log(Vector3(side*3.22, y, 0), Vector3.BACK, .234, 2*end)
	for row in 6:
		for side in [-1.0, 1.0]:
			_log(Vector3(0, 4.65 + row*0.35, side*2.67), Vector3.RIGHT, .21, 6.45-row*1.03)
	for i in 3:
		_box(STONE, Vector3(0, 0.18 + 0.1*i, 3.94 - 0.41*i), Vector3(2.62-i*.12, 0.94+0.2*i, 0.49))
	for row in 3:
		for i in 4-row:
			var p := Vector3(1.87 + i*.36 + row*.18, 1.13 + row*.32, 3.56 + rng.randf_range(-.08, .08))
			_log(p, Vector3.BACK, .185, 1.19)

func _roof() -> void:
	# Overlapping courses, staggered seams and projecting barge boards.
	var pitch := 0.59
	for side in [-1.0, 1.0]:
		var slope := Vector3(side*cos(pitch), -sin(pitch), 0)
		var crest := Vector3(0, 6.95, 0)
		_box(BEAM, crest + slope*2.47, Vector3(5.04, .25, 7.38), -side*pitch)
		for i in 10:
			for j in 13:
				var p := crest + slope*(.28+i*.49+rng.randf_range(-.04, .04))
				p += Vector3(0, .22, (j-6)*.57 + .12*(i%2))
				_box(SHAKE, p, Vector3(.68, .12, .562), -side*(pitch+.115))
		for face in [-1.0, 1.0]:
			_box(CUT, crest+slope*2.35+Vector3(0,.1,face*3.83), Vector3(5.92,.28,.27), -side*pitch)
			_box(BEAM, crest+slope*2.45+Vector3(0,-.13,face*3.76), Vector3(5.44,.23,.28), -side*pitch)
			_round(BRASS, crest+slope*4.89+Vector3(0,.1,face*3.98), Vector3.BACK, .085, .04)
		_log(Vector3(side*3.2, 4.47, 0), Vector3.BACK, .22, 7.98)
	_log(Vector3(0, 7.17, 0), Vector3.BACK, .21, 8.0)
	for i in 8:
		_box(STONE, Vector3(2.34, 5.42 + .36*i, -.94), Vector3(.89,.36,.91), 0, rng.randf_range(-.055,.055))
	_box(STONE, Vector3(2.34, 8.1, -.94), Vector3(1.13,.21,1.15))
	_box(STONE, Vector3(2.34, 8.32, -.94), Vector3(.95,.24,.97))

func _facade() -> void:
	_box(IRON, Vector3(0, 2.68, 2.89), Vector3(2.32,3.34,.32))
	for side in [-1.0, 1.0]:
		_box(BEAM, Vector3(side*1.04,2.68,2.95), Vector3(.25,3.34,.35))
	for i in 7:
		_box(TIMBER, Vector3((i-3)*.26, 2.61, 3.08), Vector3(.25,3.08,.12))
	for y in [1.47, 3.71]:
		_box(IRON, Vector3(-.32,y,3.16), Vector3(1.32,.14,.055))
		for x in [-.85,-.49,.21]:
			_round(BRASS, Vector3(x,y,3.2), Vector3.BACK,.048,.03)
	_round(BRASS, Vector3(.62,2.34,3.21), Vector3.BACK,.116,.17)
	var knocker := TorusMesh.new()
	knocker.inner_radius = .116
	knocker.outer_radius = .165
	batches[IRON].append_from(knocker, 0, Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3(.62,2.21,3.25)))
	_box(CUT, Vector3(0,4.36,3.06),Vector3(2.76,.29,.41))
	for x in [-2.05,2.05]:
		for side in [-1.0, 1.0]:
			_box(BEAM, Vector3(x+side*.615,2.99,2.92),Vector3(.155,1.55,.25))
			_box(BEAM, Vector3(x,2.99+side*.695,2.92),Vector3(1.08,.16,.25))
		_box(LIGHT, Vector3(x,2.99,3.06),Vector3(1.08,1.24,.055))
		_box(BEAM, Vector3(x,2.99,3.12),Vector3(.1,1.32,.09))
		_box(BEAM, Vector3(x,2.99,3.13),Vector3(1.18,.11,.09))
		_box(CUT, Vector3(x,2.22,3.07),Vector3(1.58,.16,.45))
		_box(BEAM, Vector3(x,2.04,3.18),Vector3(1.32,.29,.35))
		for i in 13:
			var p := Vector3(x+rng.randf_range(-.55,.55),2.25,3.29)
			_box(SHAKE, p, Vector3(.11,rng.randf_range(.27,.54),.1),rng.randf_range(-.82,.82))
			_round(BRASS, p+Vector3.UP*.18, Vector3.BACK,.074,.095,5)
	# A carved turtle sign above the door.
	_round(BEAM, Vector3(0,5.37,2.89),Vector3.BACK,.79,.25,12)
	_round(SHAKE, Vector3(0,5.37,3.02),Vector3.BACK,.68,.05,12)
	_round(BRASS, Vector3(0,5.38,3.07),Vector3.BACK,.34,.06,6)
	_round(BEAM, Vector3(0,5.38,3.105),Vector3.BACK,.23,.025,6)
	_round(BRASS, Vector3(0,5.38,3.12),Vector3.BACK,.17,.025,6)
	_round(BRASS, Vector3(0,5.85,3.07),Vector3.BACK,.106,.06,8)
	for x in [-.36,.36]:
		for y in [-.23,.23]:
			_box(BRASS, Vector3(x,5.38+y,3.07), Vector3(.17,.104,.06),signf(x*y)*.67)

func _hearth() -> void:
	# Low stump beneath the seated hips.
	_log(Vector3(-2.75,-.06,5.66),Vector3.UP,.61,.72)
	var center := Vector3(-1.35,-.095,7.85)
	_round(BURNT,center,Vector3.UP,.7,.15,14)
	# Nest the animated coals in the charcoal, with just the hot center exposed.
	$Campfire/Embers.position.y = -.165
	for i in 13:
		var angle := i*TAU/13.0
		var p := center+Vector3(sin(angle)*.72,.012,cos(angle)*.72)
		var rock := SphereMesh.new()
		rock.radial_segments = 7
		rock.rings = 3
		rock.radius = rng.randf_range(.195,.235)
		rock.height = rng.randf_range(.43,.57)
		_stone(rock, Transform3D(Basis(Vector3.UP, angle), p), (center-p).normalized())
	for i in 3:
		_log(center+Vector3.UP*(.15+i*.063),Vector3.RIGHT.rotated(Vector3.UP,i*1.07),.09,1.04,true)
	for i in 15:
		var angle := i*TAU/15.0 + grain_rng.randf_range(-.12,.12)
		var radial := Vector3(sin(angle), 0, cos(angle))
		var p := center + radial*grain_rng.randf_range(.29,.5) + Vector3.UP*.077
		_log(p, radial.rotated(Vector3.UP, angle*2.4), grain_rng.randf_range(.032,.059),
			grain_rng.randf_range(.085,.18), true)

