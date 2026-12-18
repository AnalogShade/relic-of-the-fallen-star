extends Node3D
## Only positions and small trunk colliders live with the world. All full-size
## tree, bramble and leaf meshes are shared with the existing ForetMalefique.
const Gate = preload("res://scripts/corrupted_root_gate.gd")
const DIR := "res://assets/environment/thicket/"
const CELL := 30.0
var cells: Dictionary
var batches := {}
var meshes := {}
var gates: Array[StaticBody3D] = []
var player: CharacterBody3D
var elapsed := 0.0
var last_cell_check := Vector3.INF


func _ready() -> void:
	var forest := get_parent()
	var layout := load(DIR + "layout.res")
	cells = layout.get_meta("cells")
	player = get_tree().get_first_node_in_group("player")
	# Find the imported mesh already in use, including its authored local transform.
	for mi in forest.find_children("*", "MeshInstance3D", true, false):
		var model: Node3D = mi
		while model != forest and not model.scene_file_path.ends_with(".glb"):
			model = model.get_parent()
		if model == forest:
			continue
		var kind := model.scene_file_path.get_file().get_basename()
		if not meshes.has(kind):
			meshes[kind] = [mi.mesh, model.get_parent().global_transform.affine_inverse() * mi.global_transform]
		if kind.begins_with("arbre_") or kind.begins_with("sapin_"):
			mi.visibility_range_end = 100.0
		elif kind.contains("feuilles") or kind.begins_with("ronces"):
			mi.visibility_range_end = 34.0
		elif kind.begins_with("arbuste"):
			mi.visibility_range_end = 56.0
	_add_trunks(layout.get_meta("trunks"))
	var poses: Dictionary = layout.get_meta("gates")
	for id in poses:
		if not forest.remaining.has(id):
			continue
		var gate := Gate.new()
		gate.name = id
		gate.transform = poses[id]
		gate.leader = forest.remaining[id]
		add_child(gate)
		gates.append(gate)
	_update_nearby()


func _add_trunks(trunks: PackedVector4Array) -> void:
	# Shared shapes and one body per sector, no individual tree nodes.
	var bodies := {}
	var shapes := {}
	for p in trunks:
		var cell := Vector2i(floor(p.x / CELL), floor(p.z / CELL))
		if not bodies.has(cell):
			var body := StaticBody3D.new()
			body.collision_mask = 0
			add_child(body)
			bodies[cell] = body
		var radius := snappedf(p.w, 0.1)
		if not shapes.has(radius):
			var capsule := CapsuleShape3D.new()
			capsule.radius = radius
			capsule.height = 5.0
			shapes[radius] = capsule
		var body: StaticBody3D = bodies[cell]
		var index := body.create_shape_owner(self)
		body.shape_owner_set_transform(index, Transform3D(Basis.IDENTITY, Vector3(p.x, p.y + 2.2, p.z)))
		body.shape_owner_add_shape(index, shapes[radius])


func _physics_process(delta: float) -> void:
	elapsed += delta
	if elapsed < 0.2:
		return
	elapsed = 0
	_update_nearby()


func _update_nearby() -> void:
	if not is_instance_valid(player):
		return
	var pos := player.global_position
	for gate in gates:
		if is_instance_valid(gate):
			gate.update_range(pos)
	if last_cell_check.distance_squared_to(pos) < 9.0:
		return
	last_cell_check = pos
	for cell: Vector2i in cells:
		var center := (Vector2(cell) + Vector2.ONE * 0.5) * CELL
		var dist := center.distance_to(Vector2(pos.x, pos.z))
		if dist < 105 and not batches.has(cell):
			_show_cell(cell)
		elif dist > 117 and batches.has(cell):
			batches[cell].queue_free()
			batches.erase(cell)


func _show_cell(cell: Vector2i) -> void:
	var group := Node3D.new()
	batches[cell] = group
	add_child(group)
	if not meshes.has("twig"):
		meshes.twig = [load(DIR + "twig.res"), Transform3D.IDENTITY]
	for kind: String in cells[cell]:
		var source: Array = meshes[kind]
		var transforms: PackedFloat32Array = cells[cell][kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = source[0]
		mm.instance_count = transforms.size() / 12
		mm.buffer = transforms
		var local: Transform3D = source[1]
		if not local.is_equal_approx(Transform3D.IDENTITY):
			for i in mm.instance_count:
				mm.set_instance_transform(i, mm.get_instance_transform(i) * local)
		var batch := MultiMeshInstance3D.new()
		batch.name = kind
		batch.multimesh = mm
		var tall := kind.begins_with("arbre_") or kind.begins_with("sapin_")
		var bush := kind.begins_with("arbuste") or kind.begins_with("ronces")
		batch.visibility_range_end = 82.0 if tall else (48.0 if bush else 34.0)
		batch.visibility_range_end_margin = 3.0
		batch.lod_bias = 0.45
		if not tall:
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(batch)
