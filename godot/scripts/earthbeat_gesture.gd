extends SkeletonModifier3D
## Ephemeral, evaluated after the idle animation. Never changes the imported clips.
var target: Vector3
var marks: ShaderMaterial
var rig: Skeleton3D
var hand: int
var forearm: int
var upper: int
var lift: Tween

func _ready() -> void:
	rig = get_skeleton()
	hand = rig.find_bone("RightHand")
	forearm = rig.get_bone_parent(hand)
	upper = rig.get_bone_parent(forearm)
	influence = 0.0
	lift = create_tween()
	lift.tween_property(self,"influence",1.0,0.72).set_trans(Tween.TRANS_SINE)

func release() -> void:
	lift.kill()
	lift = create_tween()
	lift.tween_property(self,"influence",0.0,0.28)
	lift.tween_callback(queue_free)

func _turn(bone: int, rotation: Quaternion) -> void:
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis
	var basis := Basis(rotation) * rig.get_bone_global_pose(bone).basis
	rig.set_bone_pose_rotation(bone, (parent.inverse()*basis).orthonormalized().get_rotation_quaternion())

func _point(bone: int, child: int, direction: Vector3) -> void:
	var p := rig.get_bone_global_pose(bone).origin
	var from := p.direction_to(rig.get_bone_global_pose(child).origin)
	_turn(bone, Quaternion(from,direction.normalized()))

func _process_modification() -> void:
	var at := rig.to_local(target)
	var low := clampf(-rig.get_bone_global_pose(upper).origin.direction_to(at).y,0,1)
	_turn(rig.find_bone("Spine"), Quaternion(Vector3.RIGHT,0.19+0.35*low))
	_turn(rig.find_bone("Head"), Quaternion(Vector3.RIGHT,0.09+0.17*low))
	var aim := rig.get_bone_global_pose(upper).origin.direction_to(at)
	# A slight bend at the elbow keeps the arm relaxed even beyond reach.
	_point(upper,forearm,aim+Vector3(-0.21,-0.32,-0.08))
	_point(forearm,hand,aim+Vector3(0.12,0.19,0.10))
	marks.set_shader_parameter("palm",rig.to_global(rig.get_bone_global_pose(hand).origin))
