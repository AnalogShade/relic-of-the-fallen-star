extends Node3D
const M = preload("res://scripts/marsh_shape.gd")
const ART = "res://assets/environment/marsh/"
var player: CharacterBody3D
var material: ShaderMaterial
var detail: Node3D
var timer := 0.0
var hunters: Array[Node3D] = []
var active_hunter: Node3D
var rest := 1.0


func _ready():
	player = get_parent().get_node("Original/Player")
	player.water_surface.has_marsh = true
	material = ShaderMaterial.new()
	material.shader = preload("res://shaders/marsh_water.gdshader")
	material.set_shader_parameter(
		"ripples", preload("res://assets/environment/cave_depths/cave_depths_cave_water_normal.png")
	)
	_mesh(self, "surface", material, 96)
	var soil = StandardMaterial3D.new()
	soil.albedo_texture = preload(
		"res://assets/environment/vegetation_corrompue/textures/corrupt_ground_soil_albedo.png"
	)
	soil.albedo_color = Color("b3906a")
	soil.roughness = 0.85
	var bank = _mesh(self, "bank", soil, 105)
	var body = StaticBody3D.new()
	body.collision_mask = 0
	var collision = CollisionShape3D.new()
	collision.shape = bank.mesh.create_trimesh_shape()
	body.add_child(collision)
	bank.add_child(body)
	# Move the former burrow out of the water before the encounter roll.
	var spider = get_parent().get_node_or_null("Sectors/AraigneesForestieres/Araignee_Forestiere_09")
	if spider:
		spider.global_position = Vector3(-250, 9.91, -127)
		spider.home_position = spider.global_position
		spider.patrol_radius = 2.5
	var quests = preload("res://scripts/marsh_rescue.gd").new()
	quests.name = "Crossing"
	add_child(quests)
	for i in 3:
		var hunter = preload("res://scripts/marsh_lurker.gd").new()
		hunter.name = "Lurker" + str(i)
		hunter.home = [Vector2(-243, -150), Vector2(-254, -145), Vector2(-254, -157)][i]
		add_child(hunter)
		hunters.append(hunter)


func _mesh(parent, key, mat, distance):
	var mi = MeshInstance3D.new()
	mi.name = key
	mi.mesh = load(ART + key + ".res")
	mi.material_override = mat
	mi.visibility_range_end = distance
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _details():
	detail = Node3D.new()
	add_child(detail)
	var wood = StandardMaterial3D.new()
	wood.albedo_texture = load(
		"res://assets/environment/vegetation_corrompue/arbre_chene_torture_corrupt_bark_dark_albedo.png"
	)
	wood.albedo_color = Color("99736a")
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(detail, "wood", wood, 58).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var reeds = StandardMaterial3D.new()
	reeds.cull_mode = BaseMaterial3D.CULL_DISABLED
	reeds.vertex_color_use_as_albedo = true
	reeds.vertex_color_is_srgb = true
	reeds.albedo_color = Color("a8986d")
	_mesh(detail, "rushes", reeds, 52)


func _physics_process(delta):
	var p = Vector2(player.global_position.x, player.global_position.z)
	timer -= delta
	if timer <= 0:
		timer = 0.22
		var dist = M.CENTER.distance_to(p)
		if dist < 66 and not detail:
			_details()
		elif dist > 78 and detail:
			detail.queue_free()
			detail = null
			for hunter in hunters:
				if hunter != active_hunter and hunter.model:
					hunter.model.queue_free()
					hunter.model = null
		$Crossing.update_distance(dist)
	if DialogueManager.is_open or Inventory.is_open or QuestManager.is_journal_open:
		return
	if active_hunter:
		if active_hunter.tick(delta, player, material):
			active_hunter = null
			rest = 2.8
		return
	rest = maxf(0, rest - delta)
	if rest > 0 or not player.wading_marsh or not player.is_on_floor():
		return
	if M.LEVEL - player.global_position.y < 0.02:
		return
	var best = 8.0
	for hunter in hunters:
		var d = hunter.home.distance_to(p)
		if d < best and hunter.health > 0:
			best = d
			active_hunter = hunter
	if active_hunter:
		var dir = Vector2(player.velocity.x, player.velocity.z).normalized()
		if dir == Vector2.ZERO:
			var forward = player.get_node("Nael").global_basis.z
			dir = Vector2(forward.x, forward.z).normalized()
		var attack = p + dir * 0.55 + Vector2(-dir.y, dir.x) * 0.72
		for island in M.ISLANDS:
			if attack.distance_to(Vector2(island.x, island.z)) < island.y:
				attack = p
		active_hunter.ambush(Vector3(attack.x, M.LEVEL, attack.y))
