extends Node3D
const M = preload("res://scripts/marsh_shape.gd")
const RESCUE = "marsh_rescue"
const LIGHTS = "marsh_lights"
const LAMPS = ["south", "north", "west"]
const MARK = preload("res://scenes/quest_marker.tscn")
const SOLINE = "res://assets/characters/villagoise/fermiere.glb"
var sites := {}
var model: Node3D
var bindings: MeshInstance3D


class Site:
	extends Node3D
	var reach := 2.35
	var key: String
	var action: String
	var marker: Label3D

	func can_interact():
		return (
			not action.is_empty()
			and global_position.distance_to(get_parent().get_parent().player.global_position) <= reach
		)

	func interaction_text():
		return Localization.t("marsh." + action)

	func interact():
		if can_interact():
			get_parent().use(key)


func _build_sites():
	for i in 4:
		var island = M.ISLANDS[i]
		var site = Site.new()
		site.key = ["soline", "west", "north", "south"][i]
		site.name = site.key
		site.position = Vector3(island.x, M.LEVEL + 0.33, island.z)
		add_child(site)
		site.add_to_group("interactable")
		sites[site.key] = site
		site.marker = MARK.instantiate()
		site.marker.position.y = 2.18
		site.marker.visibility_range_begin = 2.6
		site.marker.visibility_range_end = 32.0
		site.add_child(site.marker)
		if i > 0:
			_lamp(site)
	# Soline's snare is separate from the character mesh.
	var trap = preload("res://scripts/earthbeat_plants.gd").new()
	for i in 5:
		var a = Vector3(cos(i * 1.26), 0, sin(i * 1.26))
		trap.wood(
			-a * 0.75 - Vector3.UP * 0.15,
			-a * 0.22 + Vector3.UP * 0.68,
			a * 0.32 + Vector3.UP * 0.45,
			a * 0.68 - Vector3.UP * 0.15,
			0.078,
			0.035
		)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color("562428")
	bindings = trap.install(sites.soline, mat, "Snare")
	_sync()


func _fitting(parent, at, size, color):
	var part = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = size
	part.mesh = box
	part.position = at
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	part.material_override = mat
	parent.add_child(part)
	return part


func _lamp(site):
	var post = MeshInstance3D.new()
	var pole = CylinderMesh.new()
	pole.top_radius = 0.063
	pole.bottom_radius = 0.094
	pole.height = 1.16
	pole.radial_segments = 8
	post.mesh = pole
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color("533326")
	post.material_override = mat
	post.position.y = 0.54
	site.add_child(post)
	var bronze = Color("472d23")
	var lamp = _fitting(site, Vector3.UP * 1.32, Vector3(0.245, 0.345, 0.245), Color("844419"))
	lamp.name = "Lamp"
	for h in [1.12, 1.52]:
		_fitting(site, Vector3.UP * h, Vector3(0.39, 0.065, 0.39), bronze)
	for x in [-0.139, 0.139]:
		for z in [-0.139, 0.139]:
			_fitting(site, Vector3(x, 1.32, z), Vector3(0.037, 0.35, 0.037), bronze)
	var hood = MeshInstance3D.new()
	var cap = CylinderMesh.new()
	cap.radial_segments = 4
	cap.height = 0.18
	cap.top_radius = 0.045
	cap.bottom_radius = 0.32
	hood.mesh = cap
	hood.rotation.y = PI / 4
	hood.position.y = 1.64
	hood.material_override = mat
	site.add_child(hood)
	var glow = OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color("ffab53")
	glow.position.y = 1.31
	glow.omni_range = 4.6
	glow.light_energy = 2.3
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 23
	site.add_child(glow)
	if site.key == "west":
		var knife = Node3D.new()
		knife.name = "Knife"
		site.add_child(knife)
		knife.position = Vector3(0.33, 0.07, 0.22)
		knife.rotation.z = -0.55
		var steel = Color("c5d6df")
		_fitting(knife, Vector3.ZERO, Vector3(0.045, 0.36, 0.115), steel)
		_fitting(knife, Vector3(0, -0.14, 0.095), Vector3(0.04, 0.08, 0.139), steel).rotation.x = -0.72
		_fitting(knife, Vector3.UP * 0.18, Vector3(0.09, 0.045, 0.19), Color("e9a449"))
		_fitting(knife, Vector3.UP * 0.32, Vector3(0.072, 0.25, 0.075), Color("8d391e"))


func update_distance(dist):
	if dist < 38.0:
		if not model:
			_build_sites()
			model = load(SOLINE).instantiate()
			sites.soline.add_child(model)
			var anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if anim:
				for clip in anim.get_animation_list():
					if "idle" in clip.to_lower():
						anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
						anim.play(clip)
						break
		var dir = get_parent().player.global_position - sites.soline.global_position
		model.rotation.y = atan2(dir.x, dir.z)
	elif dist > 50 and model:
		for site in sites.values():
			site.queue_free()
		sites.clear()
		bindings = null
		model = null


func _sync():
	var found = QuestManager.is_objective_completed(RESCUE, "tool")
	var saved = QuestManager.is_quest_completed(RESCUE)
	bindings.visible = not saved
	sites.soline.action = "thanks" if saved else ("cut" if found else "talk")
	sites.soline.marker.text = "?" if found else "!"
	sites.soline.marker.visible = not saved
	for key in LAMPS:
		var site = sites[key]
		var lit = QuestManager.is_objective_completed(LIGHTS, key)
		var knife = key == "west" and not found
		site.action = "tool" if knife else ("" if lit else "light")
		site.marker.text = "!" if knife else "◇"
		site.marker.visible = not lit
		site.get_node("Glow").visible = lit
		if key == "west":
			site.get_node("Knife").visible = knife
		var mat = site.get_node("Lamp").material_override
		mat.albedo_color = Color("ffbc51") if lit else Color("71451e")
		mat.emission_enabled = lit
		mat.emission = Color("ff962a")
		mat.emission_energy_multiplier = 2.5


func use(key):
	match sites[key].action:
		"talk":
			if not QuestManager.is_quest_active(RESCUE):
				QuestManager.start_quest(RESCUE)
			_say("plea")
		"tool":
			if not QuestManager.is_quest_active(RESCUE):
				QuestManager.start_quest(RESCUE)
			QuestManager.complete_objective(RESCUE, "tool")
		"cut":
			QuestManager.complete_objective(RESCUE, "free")
			QuestManager.complete_quest(RESCUE)
			Progression.add_experience(60)
			_say("safe")
		"thanks":
			_say("safe")
		"light":
			if not QuestManager.is_quest_active(LIGHTS):
				QuestManager.start_quest(LIGHTS)
			QuestManager.complete_objective(LIGHTS, key)
			if LAMPS.all(func(id): return QuestManager.is_objective_completed(LIGHTS, id)):
				QuestManager.complete_quest(LIGHTS)
				Progression.add_experience(40)
	_sync()


func _say(id):
	var pages: Array[String] = [Localization.t("marsh." + id)]
	DialogueManager.show_dialogue("Soline", Localization.t("quest.marsh_rescue.title"), pages)
