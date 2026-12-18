extends SkeletonModifier3D
## Additive poses in the rig's own space (+Z forward), after the imported clip.
## Never edit a shared animation resource or accumulate offsets across frames.
@onready var rig := get_skeleton()
var kind: String
var rest := 0.0
var seat := Vector3.ZERO
var glance := 0.0
var hit := 0.0
var away := Vector3.ZERO
var side := 1.0
var death := ""
var fall := 0.0
var spring := 0.0
var seat_index := 0

func _process_modification() -> void:
	if not death.is_empty():
		match kind:
			"bandit": _bandit_fall()
			"golem": _stone_fall()
			"spider": _spider_fall()
		return
	if rest > 0:
		match kind:
			"bandit": _rest_bandit()
			"golem": _fold_stone(rest)
			"spider": _legs(rest * 0.66, 0.0)
	if spring > 0.0:
		if kind == "spider":
			_rotate("tete", -0.44 * spring)
			_legs(-0.42 * spring, 0.0)
		elif kind == "golem":
			_rotate("Bone.001", -0.25 * spring)
			for suffix in [".L", ".R"]:
				_rotate("bras" + suffix, -0.72 * spring, 0, (0.46 if suffix == ".L" else -0.46) * spring)
	if hit != 0:
		var pitch := away.z * hit
		var twist := (side * 0.7 + away.x * 0.3) * hit
		var roll := -away.x * hit
		match kind:
			"bandit":
				_rotate("Spine02", pitch * 0.42, twist * 0.52, roll * 0.46)
				_rotate("Head", pitch * 0.23, -twist * 0.34, roll * 0.28)
				_rotate("LeftArm", -hit * (0.60 + side * 0.3), 0, hit * 0.32)
				_rotate("RightArm", -hit * (0.60 - side * 0.3), 0, -hit * 0.32)
				_rotate("LeftForeArm", -hit * 0.62)
				_rotate("RightForeArm", -hit * 0.62)
			"golem":
				_rotate("Bone.001", pitch * 0.28, twist * 0.34, roll * 0.30)
				_rotate("Bone.002", pitch * 0.15, 0, roll * 0.2)
				_rotate("bras.L", -pitch * 0.45, 0, hit * 0.34)
				_rotate("bras.R", -pitch * 0.45, 0, -hit * 0.34)
			"spider":
				_shift("root", Vector3.UP * hit * 0.08)
				_rotate("root", pitch * 0.31, twist * 0.27, roll * 0.45)
				_rotate("tete", -hit * 0.32)
				_legs(-hit * 0.25, twist * 0.3)

func _pose(bone: String) -> Transform3D:
	return rig.get_bone_global_pose(rig.find_bone(bone))

func _shift(bone: String, offset: Vector3) -> void:
	var p := _pose(bone)
	p.origin += offset
	rig.set_bone_global_pose(rig.find_bone(bone), p)

func _rotate(bone: String, x: float, y := 0.0, z := 0.0) -> void:
	var p := _pose(bone)
	p.basis = Basis.from_euler(Vector3(x,y,z)) * p.basis
	rig.set_bone_global_pose(rig.find_bone(bone), p)

func _aim(bone: String, end: String, target: Vector3, weight: float) -> void:
	var p := _pose(bone)
	var delta := Quaternion(p.origin.direction_to(_pose(end).origin), target.normalized())
	p.basis = Basis(Quaternion.IDENTITY.slerp(delta, weight)) * p.basis
	rig.set_bone_global_pose(rig.find_bone(bone), p)

func _rest_bandit() -> void:
	var sitting := not seat.is_zero_approx()
	var target := seat + Vector3(0, 0.15, 0.22) if sitting else Vector3(0, 0.47, -0.22)
	var hips := _pose("Hips").origin
	# Transfer weight over the feet before extending the knees.
	var weight := smoothstep(0, 1, rest)
	var lean := sin(PI * rest)
	var off := (target - hips) * weight
	off.z += lean * 0.12
	off.y -= lean * 0.06
	_shift("Hips", off)
	var bend := 0.41 if sitting else 0.74
	if seat_index == 2: bend = 0.26
	if seat_index == 3: bend = 0.56
	_rotate("Spine02", weight * (bend + glance * 0.043) + lean * 0.42, glance * weight * 0.13)
	_rotate("Head", -weight * (0.14 if sitting else 0.55) - lean * 0.38, glance * weight * 0.52)
	for prefix in ["Left", "Right"]:
		var sign_x := 1.0 if prefix == "Left" else -1.0
		var foot := _pose(prefix + "Foot")
		foot.origin -= off
		foot.origin = foot.origin.lerp(Vector3(0.27 * sign_x, 0.135, target.z + (0.41 if sitting else 0.18 * sign_x)), weight)
		_plant(prefix, foot)
		_aim(prefix+"Arm", prefix+"ForeArm", Vector3(0.09*sign_x, -1, 0.30 + glance*sign_x*0.18), weight)
		var arm := Vector3(-0.42*sign_x, -0.14, 0.92)
		if seat_index == 2: arm = Vector3(-0.08*sign_x, -0.38, 1.0)
		if seat_index == 3 and sign_x < 0: arm = Vector3(0.25, 0.31+glance*0.22, 0.86)
		_aim(prefix+"ForeArm", prefix+"Hand", arm, weight)

func _plant(prefix: String, foot: Transform3D) -> void:
	var hip := _pose(prefix+"UpLeg").origin
	var knee := _pose(prefix+"Leg").origin
	var ankle := _pose(prefix+"Foot").origin
	var axis := hip.direction_to(foot.origin)
	var distance := maxf(0.01, hip.distance_to(foot.origin))
	var thigh := hip.distance_squared_to(knee)
	var along := (thigh - knee.distance_squared_to(ankle) + distance * distance) / (2.0 * distance)
	var bend := Vector3(0.25 if prefix == "Left" else -0.25, 0, 1).slide(axis).normalized()
	var joint := hip + along * axis + bend * sqrt(maxf(0, thigh - along * along))
	_aim(prefix+"UpLeg", prefix+"Leg", joint - hip, 1.0)
	_aim(prefix+"Leg", prefix+"Foot", foot.origin - joint, 1.0)
	foot.origin = _pose(prefix+"Foot").origin
	rig.set_bone_global_pose(rig.find_bone(prefix+"Foot"), foot)

func _bandit_fall() -> void:
	if death == "back": return # Authored full-body fall.
	var forward := death == "knees"
	var buckle := smoothstep(0.02, 0.43 if forward else 0.65, fall)
	var topple := smoothstep(0.24 if forward else 0.08, 0.82, fall)
	var bounce := sin(PI * smoothstep(0.82, 1.0, fall))
	var hip := Vector3(side * topple * (0.18 if forward else 0.46), 0.94 - buckle * 0.41 - topple * 0.34 + bounce * 0.05, buckle * 0.24 + topple * 0.22)
	_shift("Hips", hip - _pose("Hips").origin)
	_rotate("Hips", (1.52 if forward else 0.22) * topple, 0, (0.08 if forward else -1.50) * side * topple)
	_rotate("Spine02", 0.44 * (buckle-topple), side * 0.33 * buckle)
	_rotate("Head", -0.25 * buckle, side * (0.95 if forward else 0.32) * topple)
	for prefix in ["Left", "Right"]:
		var s := 1.0 if prefix == "Left" else -1.0
		if not forward:
			# The lower arm catches the fall first. Draw the upper knee up
			# and let the free arm cross the chest as the shoulder lands.
			var lower := s == side
			var knee := Vector3(-side * (0.98 if lower else 0.48), -1+topple, 0.15 if lower else 0.93)
			_aim(prefix+"UpLeg", prefix+"Leg", knee, buckle)
			_aim(prefix+"Leg", prefix+"Foot", Vector3(-side, -0.44+topple*0.46, -0.48), buckle)
			_aim(prefix+"Arm", prefix+"ForeArm", Vector3(s*0.58, -0.72+topple*0.59, 0.76), buckle)
			_aim(prefix+"ForeArm", prefix+"Hand", Vector3(side*0.62, -0.65+topple*0.60, 0.80), buckle)
			continue
		_aim(prefix+"UpLeg", prefix+"Leg", Vector3(s*0.23, -1+topple, 0.37-topple*1.28), buckle)
		_aim(prefix+"Leg", prefix+"Foot", Vector3(s*0.19, -0.23+topple*0.44, -1), buckle)
		_aim(prefix+"Arm", prefix+"ForeArm", Vector3(s*0.72, -0.66+0.55*topple, 0.75-s*side*0.54), buckle)
		_aim(prefix+"ForeArm", prefix+"Hand", Vector3(-s*0.36, -0.85+0.7*topple, 0.84), buckle)

func _fold_stone(amount: float) -> void:
	_shift("root", Vector3.DOWN * 0.34 * amount)
	_rotate("Bone.001", 0.97 * amount)
	_rotate("Bone.002", 0.35 * amount)
	for suffix in [".L", ".R"]:
		var s := 1.0 if suffix == ".L" else -1.0
		_aim("bras"+suffix, "av_bras"+suffix, Vector3(s*0.71,-0.46,0.45), amount)
		_aim("av_bras"+suffix, "main"+suffix, Vector3(-s*0.91,0.12,0.44), amount)

func _stone_fall() -> void:
	var buckle := smoothstep(0.1, 0.52, fall)
	var crash := smoothstep(0.28, 0.82, fall)
	var bounce := sin(PI * smoothstep(0.82, 1, fall))
	var front := death == "crush"
	_shift("root", Vector3(0 if front else side * 0.48, -0.18, 0.38 if front else 0.0) * crash + Vector3.UP * bounce * 0.05)
	_rotate("root", (1.38 if front else 0.15) * crash, 0, 0.0 if front else -1.55 * side * crash)
	_rotate("Bone.001", -0.35 * sin(PI*buckle) + 0.34 * buckle, 0.3 * side * crash)
	for suffix in [".L", ".R"]:
		var s := 1.0 if suffix == ".L" else -1.0
		_aim("bras"+suffix, "av_bras"+suffix, Vector3(s*0.83, 0.36 - crash*0.56, 0.54), buckle)
		_aim("av_bras"+suffix, "main"+suffix, Vector3(s*0.21, -0.65+0.5*crash, 0.98), buckle)

func _legs(curl: float, asymmetry: float) -> void:
	for suffix in [".L", ".R"]:
		var s := 1.0 if suffix == ".L" else -1.0
		for n in range(1,4):
			var limb := "patte%d_pt" % n
			_rotate(limb+"1"+suffix, 0, (n-2)*s*curl*0.35, -s*curl*0.84 + asymmetry)
			_rotate(limb+"2"+suffix, 0, 0, -s*curl*0.82)
		_rotate("patte4"+suffix, 0.55*curl, s*curl*0.43, -s*curl)

func _spider_fall() -> void:
	var turn := smoothstep(0.06, 0.72, fall)
	var curl := smoothstep(0.14, 0.86, fall)
	var twitch := sin(42*fall) * (1-fall)
	var roll := death == "over"
	_shift("root", Vector3(side * turn * 0.34, sin(PI*turn)*(0.42 if roll else 0.15) - turn*0.11, 0))
	_rotate("root", twitch * 0.32, side * turn * 0.4, side * turn * (3.13 if roll else 0.27))
	_rotate("tete", 0.45*curl)
	_legs(curl*(1.28 if roll else 0.78), twitch*0.3)
