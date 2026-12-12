@tool
extends Node3D
## Harmonizes Maelor's courtyard wood (fences, plank pile, bench) with rich PBR
## textures matching MaisonMaelor, and builds the harvestable backyard vegetable
## garden (tilled soil furrows + potato & tomato plants).

const WOOD_SHADER := preload("res://shaders/courtyard_wood.gdshader")
const SOIL_SHADER := preload("res://shaders/garden_soil.gdshader")
const CROP_HARVEST := preload("res://scripts/garden_crop_harvest.gd")

const POTAGER_CENTER := Vector3(-56.15, 11.54, -4.75)

const POTATO_SLOTS := [
	{"pos": Vector3(-1.32, 0.195, -0.78), "rot": 0.42, "scale": 1.02},
	{"pos": Vector3(-0.04, 0.198, -0.77), "rot": 2.15, "scale": 0.96},
	{"pos": Vector3(1.26, 0.194, -0.79), "rot": 4.05, "scale": 1.06},
	{"pos": Vector3(-1.24, 0.196, -0.26), "rot": 1.38, "scale": 0.98},
	{"pos": Vector3(0.06, 0.195, -0.27), "rot": 3.45, "scale": 1.05},
	{"pos": Vector3(1.32, 0.194, -0.25), "rot": 5.20, "scale": 0.94},
]

const TOMATO_SLOTS := [
	{"pos": Vector3(-1.28, 0.195, 0.26), "rot": 0.65, "scale": 0.98},
	{"pos": Vector3(0.02, 0.198, 0.27), "rot": 2.55, "scale": 1.04},
	{"pos": Vector3(1.30, 0.194, 0.25), "rot": 4.45, "scale": 0.96},
	{"pos": Vector3(-1.34, 0.195, 0.78), "rot": 1.80, "scale": 1.05},
	{"pos": Vector3(-0.02, 0.196, 0.79), "rot": 3.85, "scale": 0.97},
	{"pos": Vector3(1.26, 0.194, 0.77), "rot": 5.50, "scale": 1.02},
]


func _ready() -> void:
	call_deferred("_setup_courtyard")


func _setup_courtyard() -> void:
	_apply_courtyard_wood_materials()
	_build_potager()


func _apply_courtyard_wood_materials() -> void:
	var tile := get_parent()
	if tile == null:
		return
	var art := tile.get_node_or_null("Art")
	if art == null:
		return

	var rail_alb := load("res://assets/environment/world/cabin_window_sill_wood_albedo.png") as Texture2D
	var rail_nrm := load("res://assets/environment/world/cabin_window_sill_wood_normal.png") as Texture2D
	var post_alb := load("res://assets/environment/world/cabin_interior_Bois miel - charpente brun très sombre.png") as Texture2D
	var post_nrm := load("res://assets/environment/world/cabin_dark_timber_normal.png") as Texture2D

	var rail_mat := ShaderMaterial.new()
	rail_mat.shader = WOOD_SHADER
	rail_mat.resource_name = "CourtyardWood_RailsPlanks"
	rail_mat.set_shader_parameter("albedo_tex", rail_alb)
	rail_mat.set_shader_parameter("normal_tex", rail_nrm)
	rail_mat.set_shader_parameter("tint_color", Color(0.92, 0.81, 0.68))
	rail_mat.set_shader_parameter("moss_tint", Color(0.22, 0.28, 0.14))
	rail_mat.set_shader_parameter("grain_mode", 0)
	rail_mat.set_shader_parameter("grain_along_scale", 0.48)
	rail_mat.set_shader_parameter("grain_across_scale", 1.55)
	rail_mat.set_shader_parameter("normal_strength", 0.82)
	rail_mat.set_shader_parameter("base_roughness", 0.80)
	rail_mat.set_shader_parameter("ground_y", 11.54)
	rail_mat.set_shader_parameter("ground_weather_height", 0.28)
	rail_mat.set_shader_parameter("variation_strength", 0.11)

	var post_mat := ShaderMaterial.new()
	post_mat.shader = WOOD_SHADER
	post_mat.resource_name = "CourtyardWood_Posts"
	post_mat.set_shader_parameter("albedo_tex", post_alb)
	post_mat.set_shader_parameter("normal_tex", post_nrm)
	post_mat.set_shader_parameter("tint_color", Color(0.96, 0.88, 0.78))
	post_mat.set_shader_parameter("moss_tint", Color(0.20, 0.27, 0.13))
	post_mat.set_shader_parameter("grain_mode", 1)
	post_mat.set_shader_parameter("grain_along_scale", 0.65)
	post_mat.set_shader_parameter("grain_across_scale", 1.75)
	post_mat.set_shader_parameter("normal_strength", 0.88)
	post_mat.set_shader_parameter("base_roughness", 0.82)
	post_mat.set_shader_parameter("ground_y", 11.54)
	post_mat.set_shader_parameter("ground_weather_height", 0.34)
	post_mat.set_shader_parameter("variation_strength", 0.08)

	for node in art.find_children("CabinCour*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.mesh.surface_get_material(s)
			if mat == null:
				continue
			var mname := mat.resource_name
			if "Bois de cœur" in mname or "Bois de coeur" in mname:
				mi.set_surface_override_material(s, rail_mat)
			elif "bois ancien" in mname:
				mi.set_surface_override_material(s, post_mat)


func _build_potager() -> void:
	var existing := get_node_or_null("PotagerRoot")
	if existing != null:
		existing.queue_free()

	var root := Node3D.new()
	root.name = "PotagerRoot"
	root.position = POTAGER_CENTER
	add_child(root)

	# 1. Sculpted tilled soil bed with 4 furrows + rustic timber garden border
	var sol_scene := load("res://assets/environment/maison_maelor/potager/potager_sol.glb") as PackedScene
	if sol_scene != null:
		var sol := sol_scene.instantiate() as Node3D
		sol.name = "PotagerSol"
		root.add_child(sol)
		_apply_potager_bed_materials(sol)

	# 2. Potato plants (2 outer furrows)
	var potato_scene := load("res://assets/environment/maison_maelor/potager/potager_potato_plant.glb") as PackedScene
	if potato_scene != null:
		for i in range(POTATO_SLOTS.size()):
			var slot: Dictionary = POTATO_SLOTS[i]
			var plant := potato_scene.instantiate() as Node3D
			plant.name = "PotatoPlant_%02d" % (i + 1)
			plant.position = slot["pos"]
			plant.rotation.y = float(slot["rot"])
			var sc := float(slot["scale"])
			plant.scale = Vector3(sc, sc, sc)
			root.add_child(plant)
			_configure_plant_meshes(plant)
			if not Engine.is_editor_hint():
				var harvest := CROP_HARVEST.new()
				harvest.name = "Harvest"
				harvest.item_id = "potato"
				harvest.quantity = 2
				harvest.pickup_id = "potager/potato_%02d" % (i + 1)
				harvest.reach = 2.6
				harvest.respawn_time = 180.0
				plant.add_child(harvest)

	# 3. Tomato plants (2 inner furrows near the cabin back wall)
	var tomato_scene := load("res://assets/environment/maison_maelor/potager/potager_tomato_plant.glb") as PackedScene
	if tomato_scene != null:
		for i in range(TOMATO_SLOTS.size()):
			var slot: Dictionary = TOMATO_SLOTS[i]
			var plant := tomato_scene.instantiate() as Node3D
			plant.name = "TomatoPlant_%02d" % (i + 1)
			plant.position = slot["pos"]
			plant.rotation.y = float(slot["rot"])
			var sc := float(slot["scale"])
			plant.scale = Vector3(sc, sc, sc)
			root.add_child(plant)
			_configure_plant_meshes(plant)
			if not Engine.is_editor_hint():
				var harvest := CROP_HARVEST.new()
				harvest.name = "Harvest"
				harvest.item_id = "tomato"
				harvest.quantity = 2
				harvest.pickup_id = "potager/tomato_%02d" % (i + 1)
				harvest.reach = 2.6
				harvest.respawn_time = 180.0
				plant.add_child(harvest)


func _apply_potager_bed_materials(sol: Node3D) -> void:
	var soil_alb := load("res://assets/environment/maison_maelor/potager/soil_tilled_albedo.png") as Texture2D
	var soil_nrm := load("res://assets/environment/maison_maelor/potager/soil_tilled_normal.png") as Texture2D
	var soil_rgh := load("res://assets/environment/maison_maelor/potager/soil_tilled_roughness.png") as Texture2D

	var soil_mat := ShaderMaterial.new()
	soil_mat.shader = SOIL_SHADER
	soil_mat.resource_name = "PotagerTilledSoil"
	soil_mat.set_shader_parameter("albedo_tex", soil_alb)
	soil_mat.set_shader_parameter("normal_tex", soil_nrm)
	soil_mat.set_shader_parameter("roughness_tex", soil_rgh)
	soil_mat.set_shader_parameter("ridge_tint", Color(1.06, 0.96, 0.86))
	soil_mat.set_shader_parameter("trough_tint", Color(0.54, 0.44, 0.35))
	soil_mat.set_shader_parameter("uv_scale", 2.2)
	soil_mat.set_shader_parameter("detail_scale", 5.0)
	soil_mat.set_shader_parameter("normal_strength", 1.25)

	var wood_alb := load("res://assets/environment/world/cabin_window_sill_wood_albedo.png") as Texture2D
	var wood_nrm := load("res://assets/environment/world/cabin_window_sill_wood_normal.png") as Texture2D
	var border_mat := StandardMaterial3D.new()
	border_mat.resource_name = "PotagerBorderOak"
	border_mat.albedo_texture = wood_alb
	border_mat.albedo_color = Color(0.76, 0.65, 0.54)
	border_mat.normal_enabled = true
	border_mat.normal_texture = wood_nrm
	border_mat.normal_scale = 0.85
	border_mat.roughness = 0.84
	border_mat.uv1_scale = Vector3(0.55, 1.4, 1.0)
	border_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	for node in sol.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.mesh.surface_get_material(s)
			var mname := mat.resource_name if mat != null else ""
			if "PotagerSoil" in mname or "Soil" in str(mi.name):
				mi.set_surface_override_material(s, soil_mat)
			elif "PotagerBorderWood" in mname or "Border" in str(mi.name):
				mi.set_surface_override_material(s, border_mat)


func _configure_plant_meshes(plant: Node3D) -> void:
	for node in plant.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for s in range(mi.mesh.get_surface_count()):
			var src := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if src == null:
				continue
			var mname := src.resource_name
			if "Leaf" in mname:
				var m := src.duplicate() as StandardMaterial3D
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.42
				m.backlight_enabled = true
				m.backlight = Color(0.28, 0.42, 0.12)
				mi.set_surface_override_material(s, m)
			elif "TomatoFruit" in mname:
				var m := src.duplicate() as StandardMaterial3D
				m.roughness = 0.22
				m.metallic_specular = 0.62
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				mi.set_surface_override_material(s, m)
			elif "PotatoTuber" in mname or "Stake" in mname:
				var m := src.duplicate() as StandardMaterial3D
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				mi.set_surface_override_material(s, m)
