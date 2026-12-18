extends Node3D
## Local effects only. The main quest owns the state, including the opened bud.
const Plants := preload("res://scripts/earthbeat_plants.gd")
const BARK := preload("res://assets/environment/bark/painted/ancient_albedo.png")
const BARK_NORMAL := preload("res://assets/environment/bark/painted/ancient_normal.png")
const BARK_ROUGHNESS := preload("res://assets/environment/bark/painted/ancient_roughness.png")
const BEAT := preload("res://assets/audio/sfx/environment/earthbeat.wav")
const WIND := preload("res://assets/environment/earthbeats/windfall.glb")
const EDGE := preload("res://assets/environment/earthbeats/edge.glb")
const WATER := Vector3(2.95, 0.04, -46.0)
const FERNS := Vector3(-3.0, 0.34, -1.0)
var sites: Dictionary
var leaves := {}
var voices := {}
var sap := {}
var waves := {}
var unfolding := {}
var actor: Node3D
var body: MeshInstance3D
var marks := ShaderMaterial.new()
var heartbeat: Tween
var gesture: SkeletonModifier3D
var tick := 0.0

func build(nodes: Dictionary) -> void:
	sites = nodes
	actor = get_tree().get_first_node_in_group("player")
	if actor:
		body = actor.get_node("Nael").find_child("char1",true,false) as MeshInstance3D
		if body:
			marks.shader = preload("res://shaders/earthbeat_marks.gdshader")
			marks.set_shader_parameter("skin", body.get_active_material(0).albedo_texture)
	_scenery(sites.split,EDGE,Vector3(1.83,2.50,-0.35),5.6,Vector3(0,-1.15,0))
	_scenery(sites.answer,WIND,Vector3(3.24,0.29,-1.4),5.8,Vector3(0,0,-0.53))
	for id in nodes:
		_patch(id,sites[id])
	_patch("ferns",sites.answer)

func _scenery(site: Node3D, scene: PackedScene, offset: Vector3, size: float, angles: Vector3) -> void:
	var prop := scene.instantiate() as Node3D
	site.add_child(prop)
	prop.position = offset
	prop.rotation = angles
	prop.scale = Vector3.ONE * size
	for part: MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end = 135.0
		part.visibility_range_end_margin = 9.0
		part.create_trimesh_collision()

func _patch(id: String, site: Node3D) -> void:
	var patch := Plants.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/earthbeat.gdshader")
	mat.set_shader_parameter("bark",BARK)
	mat.set_shader_parameter("bark_normal",BARK_NORMAL)
	mat.set_shader_parameter("bark_roughness",BARK_ROUGHNESS)
	sap[id] = mat
	var voice := AudioStreamPlayer3D.new()
	voice.name = "Echo_" + id
	voice.stream = BEAT
	voice.bus = &"SFX"
	voice.max_distance = 16.0
	voice.unit_size = 3.5
	voice.max_db = -8
	site.add_child(voice)
	voices[id] = voice
	match id:
		"split":
			patch.wood(Vector3(-1.55,-0.33,-0.95),Vector3(-0.51,0.57,-0.68),Vector3(0.16,0.15,0.53),Vector3(1.78,-0.12,0.73),0.21,0.09,true)
			patch.wood(Vector3(1.74,-0.05,-0.26),Vector3(1,0.2,-0.72),Vector3(0.4,0.34,0),Vector3(-0.9,-0.18,0.69),0.24,0.05)
			patch.fern(Vector3(-0.54,-0.07,0.4),0.68)
		"shoot","guardian":
			patch.wood(Vector3(-1,-0.21,-0.22),Vector3(-0.6,0.23,-0.16),Vector3(-0.21,0.19,0.35),Vector3(1.27,-0.12,-0.3),0.15,0.066,true)
			_sprig(id,site,patch,mat)
			patch.fern(Vector3(0.52,-0.04,-0.41),0.66)
			patch.fern(Vector3(-0.63,-0.07,0.42),0.45)
		"bank":
			patch.wood(Vector3(-1.12,-0.12,0.48), Vector3(0.2,0.64,0.16),Vector3(1.58,-0.34,-0.4),Vector3(2.6,-2,0.06),0.18,0.062,true)
			patch.wood(Vector3(0.2,0.14,0.05),Vector3(0.73,0.12,0.12),Vector3(0.86,-0.64,0.66),Vector3(1.54,-1.27,0.95),0.1,0.028)
			patch.fern(Vector3(-0.39,0.076,-0.65),0.56)
		"answer":
			patch.wood(Vector3(1.45,0.72,-1.27),Vector3(0.13,0.25,-0.48),Vector3(-0.82,0.06,0.59),Vector3(-1.94,-0.13,-0.32),0.18,0.064,true)
			patch.wood(Vector3(0.38,0.25,-0.51),Vector3(-0.24,0.32,-0.84),Vector3(-1.55,0.34,-0.92),Vector3(-2.48,0.07,-1.1),0.1,0.03,true)
		"ferns":
			voice.position = FERNS
			patch.fern(FERNS,1.28,true)
			patch.fern(Vector3(-2.26,0.17,-0.55),0.79,true)
			patch.fern(Vector3(-3.41,0.43,-1.62),0.87,true)
	patch.install(site,mat,"Sprigs_" + id)

func _sprig(id: String, site: Node3D, patch: RefCounted, mat: ShaderMaterial) -> void:
	var tip := Vector3(-0.08,0.85,0)
	patch.wood(Vector3(0,0.02,0.09),Vector3(-0.2,0.45,0.15),Vector3(0.16,0.5,-0.15),tip,0.044,0.013,true)
	var tints := ["78a64b","9ebe4d","a3bc59"]
	for i in 3:
		var angle := i*2.24
		var axis := Vector3(cos(angle),0.25+i*0.14,sin(angle))
		patch.leaf(tip+Vector3(0.04,-0.08*i,0),axis*0.42,0.14,Color(tints[i]).srgb_to_linear())
	var bud := Plants.new()
	var length := 0.22 if id == "guardian" else 0.44
	bud.leaf(Vector3.ZERO,Vector3(-0.89,0.58,0.29)*length,0.39*length,Color("e3dd79").srgb_to_linear())
	var leaf := bud.install(site,mat,"Bud")
	leaf.position = tip
	leaves[id] = leaf
	_open(0.0,leaf)

func _open(amount: float, leaf: Node3D) -> void:
	leaf.rotation.z = (amount-1.0)*0.89
	leaf.scale = Vector3(0.44+amount*0.56,0.58+amount*0.42,0.18+amount*0.82)

func unfold(id: String) -> void:
	if leaves[id].scale.z > 0.99 or unfolding.has(id): return
	var lift := create_tween()
	unfolding[id] = lift
	lift.tween_method(_open.bind(leaves[id]),0.0,1.0,1.36).set_trans(Tween.TRANS_SINE)
	lift.tween_callback(func(): unfolding.erase(id))
	_wave(id,0.86)

func sync(free: bool, active: bool, done: bool) -> void:
	sites.guardian.get_node("Sprigs_guardian").visible = free
	leaves.guardian.visible = free
	if active or done: _open(1.0,leaves.guardian)
	if unfolding.has("shoot") and not DialogueManager.is_open and not QuestManager.is_objective_completed("earthbeats","shoot"):
		unfolding.shoot.kill()
		unfolding.erase("shoot")
	if not unfolding.has("shoot"):
		_open(1.0 if done or QuestManager.is_objective_completed("earthbeats","shoot") else 0.0,leaves.shoot)
	set_process(active)

func _process(delta: float) -> void:
	tick -= delta
	if tick > 0.0 or not is_instance_valid(actor): return
	tick = 0.22
	if DialogueManager.is_open: return
	for id in ["split","shoot","bank","answer"]:
		if sites[id].action != id: continue
		var distance := actor.global_position.distance_to(sites[id].global_position)
		if distance >= 15.0: continue
		var close := 1.0 - smoothstep(1.0,15.0,distance)
		_pulse(id,close)
		tick = lerpf(2.95,1.68,close)
		break

func _wave(id: String, amount: float) -> void:
	if waves.has(id): waves[id].kill()
	var run := create_tween()
	waves[id] = run
	sap[id].set_shader_parameter("strength",amount)
	run.tween_method(func(t: float): sap[id].set_shader_parameter("wave",t),-0.32,1.35,1.28)
	if id == "ferns":
		var echo := OmniLight3D.new()
		echo.position = FERNS + Vector3.UP*0.43
		echo.light_color = Color("acf0bd")
		echo.omni_range = 2.15
		echo.light_energy = 0.0
		sites.answer.add_child(echo)
		var fade := echo.create_tween()
		fade.tween_property(echo,"light_energy",0.65,0.52).set_trans(Tween.TRANS_SINE)
		fade.tween_property(echo,"light_energy",0.0,1.38).set_trans(Tween.TRANS_SINE)
		fade.tween_callback(echo.queue_free)

func _pulse(id: String, amount: float) -> void:
	var voice: AudioStreamPlayer3D = voices[id]
	if not voice.playing:
		voice.volume_db = -18.0 + 7.0*amount
		voice.pitch_scale = 0.88 if id == "ferns" else 1.0
		voice.play()
	_wave(id,amount)

func reach(site: Node3D) -> void:
	if not is_instance_valid(body): return
	var delta := site.global_position - actor.global_position
	var model: Node3D = actor.get_node("Nael")
	if delta.length_squared() > 0.01:
		model.rotation.y = atan2(delta.x,delta.z)
	var held := actor.get_node("HeldEquipment")
	if held.pose_active or (is_instance_valid(held.axe) and held.axe.visible): return
	if is_instance_valid(gesture): gesture.queue_free()
	gesture = preload("res://scripts/earthbeat_gesture.gd").new()
	gesture.target = site.global_position + Vector3.UP * (0.86 if site.name == "shoot" else 0.16)
	gesture.marks = marks
	body.get_parent().add_child(gesture)

func relax() -> void:
	if is_instance_valid(gesture): gesture.release()

func _illuminate(intensity: float) -> void:
	if not is_instance_valid(body): return
	if intensity <= 0.0:
		if body.material_overlay == marks: body.material_overlay = null
		return
	if body.material_overlay != null and body.material_overlay != marks: return
	var rig := body.get_parent() as Skeleton3D
	if not is_instance_valid(gesture) and rig and rig.find_bone("RightHand") >= 0:
		marks.set_shader_parameter("palm",rig.to_global(rig.get_bone_global_pose(rig.find_bone("RightHand")).origin))
	marks.set_shader_parameter("beat",intensity)
	body.material_overlay = marks

func _hand() -> void:
	if heartbeat: heartbeat.kill()
	heartbeat = create_tween()
	heartbeat.tween_method(_illuminate,0.0,1.0,0.28)
	heartbeat.tween_method(_illuminate,1.0,0.0,1.02)

func touch(id: String) -> void:
	tick = 2.0
	_hand()
	if id == "shoot": unfold(id)
	if id == "bank":
		await get_tree().create_timer(0.46,false).timeout
	_pulse(id,1.0)
	if id == "bank":
		await get_tree().create_timer(0.74,false).timeout
		if is_instance_valid(actor) and actor.water_ripple_sim:
			actor.water_ripple_sim.add_impulse(WATER,0.56,-0.33)

func reply() -> void:
	tick = 3.5
	_hand()
	await get_tree().create_timer(0.37,false).timeout
	_pulse("answer",1.0)
	await get_tree().create_timer(1.13,false).timeout
	_pulse("ferns",1.0)

func _exit_tree() -> void:
	_illuminate(0.0)
