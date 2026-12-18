extends SkeletonModifier3D
## Three spring-driven strips. Angles are relative to the animated chest,
## so the cloak follows flips, turns and the horizontal glide pose.
const SEGMENTS := 5
const STRIPS := ["R", "C", "L"]
var body: CharacterBody3D
var rig: Skeleton3D
var spine: int
var joints: Array[int] = []
var rests: Array[Basis] = []
var legs: Array[int] = []
var pitch := PackedFloat32Array()
var rates := PackedFloat32Array()
var phase := 0.0
var clearance := -0.04
var sway := 0.0
var spread := 0.0
var nova_lift := 0.0
var last_forward := Vector3.ZERO

func _ready() -> void:
	rig = get_skeleton()
	spine = rig.find_bone("Spine")
	for strip in STRIPS:
		for i in SEGMENTS:
			var bone := rig.find_bone("Cape_" + strip + str(i))
			joints.append(bone)
			rests.append(rig.get_bone_global_rest(bone).basis.orthonormalized())
			pitch.append(0.04)
			rates.append(0.0)
	for side in ["Left", "Right"]:
		legs.append(rig.find_bone(side + "Leg"))
		legs.append(rig.find_bone(side + "Foot"))

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if dt <= 0.0:
		return
	clearance = move_toward(clearance, -0.04, 3.6 * dt)
	var forward := rig.global_basis.z.normalized()
	var turn := clampf(last_forward.cross(forward).y / dt, -4.0, 4.0)
	last_forward = forward
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	var drive := clampf(speed / 5.0, 0.0, 1.0)
	var flying: bool = body.gliding
	var water: bool = body.swimming
	var seated: bool = body.rest_state in ["sitting_down", "seated", "standing_up"]
	var falling := clampf(-body.velocity.y / 10.0, 0.0, 1.0)
	var wind := 1.0 if flying else maxf(drive, falling)
	var lift := 0.04 + 0.52 * drive + 0.64 * falling
	if nova_lift > 0.0:
		wind = maxf(wind,nova_lift)
		lift += 0.94*nova_lift
		nova_lift = move_toward(nova_lift,0.0,dt*2.35)
	if flying:
		# The animated torso already rotates 90 degrees into the wind.
		lift = 0.08
	elif water:
		lift = 0.28 + drive * 0.92
	elif seated:
		lift = 0.03
		wind = 0.0
	phase = fmod(phase + dt * (2.1 + wind * (12.0 if flying else 8.0)), TAU)
	sway = lerpf(sway, -turn * 0.043, 1.0 - exp(-dt * 5.5))
	spread = lerpf(spread, 0.16 if flying else drive * 0.04, 1.0 - exp(-dt * 6.0))
	for k in joints.size():
		var row := k % SEGMENTS
		var side := floorf(float(k) / SEGMENTS) - 1.0
		var t := row / 4.0
		var wave := sin(phase - 1.5 * row + side * 0.94) + 0.34 * sin(phase * 2.0 - row + side)
		var target := lift + wave * (0.016 + wind * (0.29 if flying else 0.14)) * (0.32 + t)
		if seated:
			target += smoothstep(0.36, 0.99, t) * 1.45
		# Implicit damped springs, with the longest response at the hem.
		var omega := 25.0 - 10.0 * t
		var damping := 1.6 if water else 1.12
		rates[k] = (rates[k] + dt * omega * omega * (target - pitch[k])) / (1.0 + dt * omega * (damping + dt * omega))
		pitch[k] += rates[k] * dt

func _process_modification() -> void:
	# Project each knee and ankle into the chest's bind frame. A raised heel
	# pushes the cloth back immediately, even before the springs catch up.
	var chest := rig.get_bone_global_rest(spine) * rig.get_bone_global_pose(spine).affine_inverse()
	var limit := -0.04
	for bone in legs:
		var point := chest * rig.get_bone_global_pose(bone).origin
		var down := 12.43 - point.y
		if down > -0.5 and point.z < -1.0:
			limit = maxf(limit, atan2(-point.z + 0.52, maxf(down, 0.5)) + 0.015)
	clearance = maxf(clearance, minf(limit, 1.24))
	var chest_rest := rig.get_bone_global_rest(spine).basis.orthonormalized()
	var parent := chest_rest
	for k in joints.size():
		var row := k % SEGMENTS
		if row == 0:
			parent = chest_rest
		var side := floorf(float(k) / SEGMENTS) - 1.0
		var t := row / 4.0
		var angle := maxf(pitch[k], clearance - 0.18 * t * t)
		var across := side * spread + t * (sway + 0.018 * sin(phase - row))
		var frame := Basis(Vector3.RIGHT, angle) * Basis(Vector3.BACK, across) * rests[k]
		rig.set_bone_pose_rotation(joints[k], (parent.inverse() * frame).get_rotation_quaternion())
		parent = frame
