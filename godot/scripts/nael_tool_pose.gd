extends SkeletonModifier3D
## Work in Naël's model space, in metres. Godot restores the animated pose
## after skinning, so locomotion and breathing continue underneath the grip.
var held: Node3D
var rig: Skeleton3D
var spine: int
var head: int
var right: int
var left: int
var unit: float
var body_mesh: MeshInstance3D
var relaxed: Mesh
var gripping: Mesh
var gripping_reed: Mesh
var gripping_right: Mesh
const PALM_TWIST := 0.47
const GRIP_OFFSET := 0.038
const REED_OFFSET := 0.031
const KNUCKLES := 0.108

func _ready() -> void:
	rig = get_skeleton()
	spine = rig.find_bone("Spine")
	head = rig.find_bone("Head")
	right = rig.find_bone("RightHand")
	left = rig.find_bone("LeftHand")
	unit = rig.global_basis.get_scale().x
	body_mesh = rig.get_node("char1")
	relaxed = body_mesh.mesh

func _pose(index: int) -> Transform3D:
	var t := rig.get_bone_global_pose(index)
	t.origin *= unit
	return t

func _rotate(index: int, orientation: Basis) -> void:
	var parent := rig.get_bone_parent(index)
	var local := rig.get_bone_global_pose(parent).basis.inverse() * orientation
	rig.set_bone_pose_rotation(index, local.orthonormalized().get_rotation_quaternion())

func _process_modification() -> void:
	if not is_instance_valid(held): return
	var shape := relaxed
	if held.reed.visible:
		if not gripping_reed: gripping_reed = _closed_hands([right, left], REED_OFFSET)
		shape = gripping_reed
	elif held.rod.visible:
		if not gripping: gripping = _closed_hands([right, left])
		shape = gripping
	elif held.axe.visible:
		if not gripping_right: gripping_right = _closed_hands([right])
		shape = gripping_right
	if body_mesh.mesh != shape: body_mesh.mesh = shape
	if not held.pose_active: return
	var model: Node3D = held.model
	var chest := _pose(spine).origin
	if held.reed.visible:
		var lift := smoothstep(0.0, 1.0, held.lift)
		# A small nod at release, with the mouth and both grips following it.
		if held.player.is_casting_spell:
			var breath := sin(PI * clampf(held.player.breath_time / 0.19, 0.0, 1.0))
			_rotate(spine, Basis(Vector3.RIGHT, 0.065 * breath) * _pose(spine).basis)
		var face := _pose(head)
		var target := model.to_local(held.player.fireball_target)
		var pitch := clampf(face.origin.direction_to(target).y, -0.85, 0.85)
		face.basis = Basis(Vector3.RIGHT, -asin(pitch) * lift * 0.78) * face.basis
		_rotate(head, face.basis)
		var lips := face * Vector3(-0.004, 0.045, 0.11)
		var direction := Vector3(0.53, 0.27, 0.805).normalized().slerp(lips.direction_to(target), lift)
		var base := (chest + Vector3(-0.156, -0.245, 0.156)).lerp(lips, lift)
		base.z += sin(lift * PI) * 0.065
		_place(held.reed, base, direction, 1.0)
		_grip(right, base + direction * 0.117, direction, 1.0)
		_grip(left, base + direction * 0.293, direction, -1.0)
	elif held.rod.visible:
		var cast: float = held.cast
		var angle: float = lerpf(0.54, 1.22, cast) - held.tug * 0.24
		var direction := Vector3(-0.21 * (1.0-cast), cos(angle), sin(angle)).normalized()
		var grip := chest + Vector3(-0.065, -0.27 + held.tug * 0.065, 0.28 + 0.055 * cast)
		_place(held.rod, grip, direction, 0.8)
		if is_instance_valid(held.fishing) and held.fishing.state != "idle":
			held.fishing.update_line(held.rod.to_global(Vector3(0.08, 2.05, 0.037)))
		_grip(right, grip, direction, 1.0)
		_grip(left, grip + direction * 0.163, direction, -1.0)

func _place(prop: Node3D, base: Vector3, direction: Vector3, size: float) -> void:
	var side := Vector3.RIGHT.slide(direction).normalized()
	if prop == held.reed:
		side = Vector3.UP.cross(direction).normalized()
	var frame := Basis(side, direction, side.cross(direction))
	prop.global_transform = held.model.global_transform * Transform3D(frame.scaled(Vector3.ONE * size), base)

func _grip(hand: int, center: Vector3, axis: Vector3, inward: float) -> void:
	var across := Vector3.UP.cross(axis).normalized()
	var fingers := (across * inward + axis.cross(across) * 1.15).normalized()
	if held.rod.visible:
		fingers = Vector3(inward * 0.65, -0.2, 1.0).slide(axis).normalized()
	var palm := Basis(axis.cross(fingers), fingers, -axis)
	var radius := REED_OFFSET if held.reed.visible else GRIP_OFFSET
	var wrist := center - palm * Vector3(radius * inward, KNUCKLES, 0)
	var forearm := rig.get_bone_parent(hand)
	var upper := rig.get_bone_parent(forearm)
	var shoulder := _pose(upper).origin
	var elbow := _pose(forearm).origin
	var a := shoulder.distance_to(elbow)
	var b := elbow.distance_to(_pose(hand).origin)
	var reach := shoulder.direction_to(wrist)
	var distance := clampf(shoulder.distance_to(wrist), absf(a-b)+0.001, a+b-0.001)
	var along := (a*a - b*b + distance*distance) / (2.0*distance)
	var pole := Vector3(-inward * 0.72, -1.0, -0.32).slide(reach).normalized()
	var joint := shoulder + reach * along + pole * sqrt(maxf(0.0, a*a - along*along))
	_point(upper, forearm, joint)
	_point(forearm, hand, shoulder + reach * distance)
	_rotate(hand, palm * Basis(Vector3.UP, -inward * PALM_TWIST))

func _point(bone: int, child: int, destination: Vector3) -> void:
	var t := _pose(bone)
	var from := t.origin.direction_to(_pose(child).origin)
	var to := t.origin.direction_to(destination)
	_rotate(bone, Basis(Quaternion(from, to)) * t.basis)

# The imported hands have one bone each. Bend the distal vertices around
# the handle in bind space once, retaining UVs, skin weights and materials.
func _closed_hands(hands: Array, radius := GRIP_OFFSET) -> ArrayMesh:
	var arrays := relaxed.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for hand in hands:
		var sign_x := 1.0 if hand == right else -1.0
		var rest := rig.get_bone_global_rest(hand)
		rest.origin *= unit
		rest.basis *= Basis(Vector3.UP, sign_x * PALM_TWIST)
		var inverse := rest.affine_inverse()
		for i in vertices.size():
			if vertices[i].distance_squared_to(rest.origin) > 0.0625: continue
			var p := inverse * vertices[i]
			if p.y <= KNUCKLES: continue
			var angle := -sign_x * (p.y - KNUCKLES) / radius
			var bend := Basis(Vector3.BACK, angle)
			p.y = 0
			p.x = p.x * 0.65 - radius * sign_x
			p = bend * p + Vector3(radius * sign_x, KNUCKLES, 0)
			vertices[i] = rest * p
			normals[i] = rest.basis * bend * inverse.basis * normals[i]
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, relaxed.surface_get_material(0))
	return result
