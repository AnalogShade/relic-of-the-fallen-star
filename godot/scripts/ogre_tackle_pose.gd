extends SkeletonModifier3D
## Layer the shoulder drive over the guardian's planted stance and running
## strides. Skeleton space is +Z forward. Keep the legs on the original clip.

var drive := 0.0
var thrust := 0.0
var crouch := 0.0
@onready var rig := get_skeleton()

func _process_modification() -> void:
	if drive <= 0.0:
		return
	# Turn the right shoulder into the contact, tuck the chin and keep
	# the eyes up. The last push unwinds as the front foot takes the load.
	if crouch > 0 or thrust > 0:
		_load_legs()
	var lean := drive * 0.81 + thrust * 0.34
	_rotate("Spine", Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, drive * 0.76) * Basis(Vector3.BACK, drive * 0.18))
	_rotate("Neck", Basis.from_euler(Vector3(-lean * 0.72, -drive * 0.53, -drive * 0.25 - thrust * 0.32)))
	_aim("RightArm", "RightForeArm", Vector3(-0.38, -0.72, -0.58), drive)
	_aim("RightForeArm", "RightHand", Vector3(0.65, -0.18, 0.74), drive)
	_aim("LeftArm", "LeftForeArm", Vector3(0.7, -0.48, -0.55), drive * 0.74)
	_aim("LeftForeArm", "LeftHand", Vector3(0.12, -0.65, 0.76), drive * 0.75)

# Sink back, then drive the hips through contact. Solve each knee forward
# between hip and ankle, keeping the original sole position and orientation.
func _load_legs() -> void:
	var hips := rig.find_bone("mixamorig_Hips")
	var shift := Vector3(0, -0.12, -0.105) * crouch + Vector3(0, -0.09, 0.20) * thrust
	var pelvis := rig.get_bone_global_pose(hips)
	pelvis.origin += shift
	rig.set_bone_global_pose(hips, pelvis)
	for side in ["Left", "Right"]:
		var upper := rig.get_bone_global_pose(rig.find_bone("mixamorig_" + side + "UpLeg")).origin
		var knee := rig.get_bone_global_pose(rig.find_bone("mixamorig_" + side + "Leg")).origin
		var ankle := rig.find_bone("mixamorig_" + side + "Foot")
		var sole := rig.get_bone_global_pose(ankle)
		sole.origin -= shift
		var axis := upper.direction_to(sole.origin)
		var length := upper.distance_to(sole.origin)
		var thigh_sq := upper.distance_squared_to(knee)
		var shin_sq := knee.distance_squared_to(sole.origin + shift)
		var along := (thigh_sq - shin_sq + length * length) / (2.0 * length)
		var bend := Vector3(0.35 if side == "Left" else -0.35, 0, 1).slide(axis).normalized()
		var knee_target := upper + axis * along + bend * sqrt(maxf(0.0, thigh_sq - along * along))
		_aim(side + "UpLeg", side + "Leg", knee_target - upper, 1.0)
		_aim(side + "Leg", side + "Foot", sole.origin - knee_target, 1.0)
		# Preserve bone lengths at full extension, even on a long stride.
		sole.origin = rig.get_bone_global_pose(ankle).origin
		rig.set_bone_global_pose(ankle, sole)

func _rotate(bone: String, turn: Basis) -> void:
	var index := rig.find_bone("mixamorig_" + bone)
	var pose := rig.get_bone_global_pose(index)
	pose.basis = turn * pose.basis
	rig.set_bone_global_pose(index, pose)

func _aim(bone: String, child: String, direction: Vector3, weight: float) -> void:
	var start := rig.get_bone_global_pose(rig.find_bone("mixamorig_" + bone)).origin
	var end := rig.get_bone_global_pose(rig.find_bone("mixamorig_" + child)).origin
	var turn := Quaternion(start.direction_to(end), direction.normalized())
	_rotate(bone, Basis(Quaternion.IDENTITY.slerp(turn, weight)))
