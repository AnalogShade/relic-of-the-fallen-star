extends SkeletonModifier3D
## Additive casting gesture. The player can move and interrupt it at any time.
var rig: Skeleton3D
var hands: Array[int] = []
var motes: Array[MeshInstance3D] = []
var streams: Array[ShaderMaterial] = []
var glow := ShaderMaterial.new()
var release := 0.0

func _ready() -> void:
	rig = get_skeleton()
	glow.shader = preload("res://shaders/nova_spray.gdshader")
	glow.set_shader_parameter("palm",true)
	glow.render_priority = 3
	for side in ["Left","Right"]:
		hands.append(rig.find_bone(side+"Hand"))
		var mote := MeshInstance3D.new()
		mote.mesh = QuadMesh.new()
		mote.material_override = glow
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mote)
		motes.append(mote)
		var trail := MeshInstance3D.new()
		var ribbon := PlaneMesh.new()
		ribbon.subdivide_width = 23
		trail.mesh = ribbon
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail.extra_cull_margin = 4.0
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://shaders/nova_stream.gdshader")
		skin.set_shader_parameter("wisps",preload("res://assets/vfx/nova/astral_crest.png"))
		skin.set_shader_parameter("side",signf(rig.get_bone_global_rest(hands.back()).origin.x))
		trail.material_override = skin
		mote.add_child(trail)
		streams.append(skin)
	set_time(0.0)

func set_time(age: float) -> void:
	influence = smoothstep(0.0,0.14,age)*(1.0-smoothstep(0.31,0.60,age))
	release = smoothstep(0.02,0.18,age)
	glow.set_shader_parameter("fade",influence)
	for skin in streams:
		skin.set_shader_parameter("age",age)
		skin.set_shader_parameter("fade",influence*(1.0-smoothstep(0.24,0.45,age)))

func _point(bone: int, child: int, direction: Vector3) -> void:
	var current := rig.get_bone_global_pose(bone)
	var axis := current.origin.direction_to(rig.get_bone_global_pose(child).origin)
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis
	var aligned := Basis(Quaternion(axis,direction.normalized())) * current.basis
	rig.set_bone_pose_rotation(bone,(parent.inverse()*aligned).orthonormalized().get_rotation_quaternion())

func _process_modification() -> void:
	for i in hands.size():
		var hand := hands[i]
		var elbow := rig.get_bone_parent(hand)
		var shoulder := rig.get_bone_parent(elbow)
		var side := signf(rig.get_bone_global_rest(shoulder).origin.x)
		_point(shoulder,elbow,Vector3(side,-0.6+0.47*release,0.42-0.54*release))
		_point(elbow,hand,Vector3(side*release,0.38,1.0-0.83*release))
		motes[i].position = rig.get_bone_global_pose(hand).origin
