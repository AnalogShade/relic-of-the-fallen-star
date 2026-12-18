@tool
extends Node3D
## Assembly-only settings; the original forest scene and GLB remain reusable.
const WATER = preload("res://shaders/water.gdshader")
const FLOWING_WATER = preload("res://scripts/stream_water.gd")
const OUTDOOR_MESH_LOD_THRESHOLD := 2.0

signal configuration_finished
var configuring := false
var _last_draw := 0

var _outdoor_viewport: Viewport
var _previous_msaa: Viewport.MSAA
var _previous_mesh_lod_threshold: float

func _enter_tree() -> void:
	if not Engine.is_editor_hint():
		_outdoor_viewport = get_viewport()
		_previous_msaa = _outdoor_viewport.msaa_3d
		_previous_mesh_lod_threshold = _outdoor_viewport.mesh_lod_threshold
		if _previous_msaa > Viewport.MSAA_4X:
			_outdoor_viewport.msaa_3d = Viewport.MSAA_4X
		_outdoor_viewport.mesh_lod_threshold = maxf(_previous_mesh_lod_threshold, OUTDOOR_MESH_LOD_THRESHOLD)
		for path in ["Original/Sun", "Original/Moon"]:
			var light := get_node_or_null(path) as DirectionalLight3D
			if light:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS

	# Opt in this outdoor world before its existing cycle enters _ready().
	var cycle := get_node_or_null("Original/DayNightCycle")
	if cycle != null:
		cycle.use_outdoor_sky = true

func _exit_tree() -> void:
	# The forest shares this viewport with independent interior scenes.
	if _outdoor_viewport != null:
		_outdoor_viewport.msaa_3d = _previous_msaa
		_outdoor_viewport.mesh_lod_threshold = _previous_mesh_lod_threshold
		_outdoor_viewport = null

func _ready() -> void:
	var screen := get_node_or_null("/root/LoadingScreen")
	configuring = not Engine.is_editor_hint() and screen != null and screen.visible
	call_deferred("_assemble")

func _assemble() -> void:
	if not configuring:
		_configure_world()
		_prepare_fire()
		return
	# Keep gameplay and 3D rendering suspended while assembling the terrain.
	var tree := get_tree()
	var viewport := get_viewport()
	var was_paused := tree.paused
	var was_disabled := viewport.disable_3d
	tree.paused = true
	viewport.disable_3d = true
	await _configure_world()
	viewport.disable_3d = was_disabled
	tree.paused = was_paused
	_prepare_fire()
	configuring = false
	configuration_finished.emit()

func _prepare_fire() -> void:
	# GLES3 compiles on the first draw. Keep this sample smaller than a
	# pixel while preparing the charge, before the first desert encounter.
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var sample := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/emberclaw_fire.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.00001
	quad.material = material
	sample.mesh = quad
	sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sample.position.z = -1.0
	camera.add_child(sample)
	RenderingServer.frame_post_draw.connect(sample.queue_free, CONNECT_ONE_SHOT)

func _loading_frame() -> void:
	if configuring and Time.get_ticks_msec() - _last_draw >= 32:
		await get_tree().process_frame
		_last_draw = Time.get_ticks_msec()

func _configure_world() -> void:
	await _loading_frame()
	var original := get_node_or_null("Original")
	if original == null:
		return
	preload("res://scripts/world_legacy_cleanup.gd").apply(original)
	preload("res://scripts/castle_moat_cleanup.gd").apply(self)
	for mesh in original.find_children("DistantHills*", "MeshInstance3D", true, false):
		mesh.visible = false
	var player := original.get_node_or_null("Player")
	if player != null:
		player.world_bounds = Rect2(-287.0, -295.0, 510.0, 510.0)
		var camera := player.get_node("CameraPivot/SpringArm3D/Camera3D") as Camera3D
		camera.far = 4000.0
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://shaders/world_ground.gdshader")
	ground.set_shader_parameter("camp_soil", preload("res://assets/props/camp_bandits/terre_battue.png"))
	preload("res://scripts/hybrid_grass_material.gd").configure(ground)
	preload("res://scripts/mountain_ground_material.gd").configure(ground)
	preload("res://scripts/desert_ground_material.gd").configure(ground)
	preload("res://scripts/corrupted_ground_material.gd").configure(ground)
	var water := ShaderMaterial.new()
	water.shader = WATER
	var oasis_water := ShaderMaterial.new()
	oasis_water.shader = preload("res://shaders/oasis_water.gdshader")
	var ocean := ShaderMaterial.new()
	ocean.shader = preload("res://shaders/ocean.gdshader")
	for child in original.find_children("Terrain*", "MeshInstance3D", true, false):
		child.material_override = ground
	await _loading_frame()
	var sectors := get_node_or_null("Sectors")
	if sectors != null:
		for child in sectors.find_children("*", "MeshInstance3D", true, false):
			await _loading_frame()
			if str(child.name) == "Ripples":
				child.visible = false
			elif str(child.name).begins_with("Terrain") or str(child.name).begins_with("CastleGround"):
				child.material_override = ground
			elif str(child.name).begins_with("Ocean"):
				child.material_override = ocean
				await preload("res://scripts/estuary_water.gd").apply(self, child, _loading_frame)
			elif str(child.name).begins_with("Paths"):
				child.visible = false
			elif str(child.name).begins_with("Water_Oasis_Reservoir") or str(child.name).begins_with("Water_Oasis_Exutoire"):
				child.material_override = oasis_water
				if str(child.name).begins_with("Water_Oasis_Reservoir"):
					FLOWING_WATER.apply_lake(child)
				else:
					FLOWING_WATER.apply(child)
			elif str(child.name) == "Water_Estuary":
				continue
			elif str(child.name).begins_with("Water"):
				child.material_override = water
				if str(child.name) == "Water_Moat":
					FLOWING_WATER.apply_lake(child)
				elif str(child.name) == "Water" or str(child.name).begins_with("Water_Oasis_Source"):
					FLOWING_WATER.apply(child)
			elif str(child.name).begins_with("Undergrowth"):
				child.visibility_range_end = 90.0
				child.visibility_range_end_margin = 12.0
		if player != null and player.get("water_surface") != null:
			player.water_surface.call_deferred("rebuild")

	# Ground materials are recreated above, including during editor reloads.
	await _loading_frame()
	preload("res://scripts/stream_stone_ground.gd").apply.call_deferred(self)
	preload("res://scripts/forest_trail_clearance.gd").apply(self)
	preload("res://scripts/natural_surface_materials.gd").apply(self)
	preload("res://scripts/rock_replacements.gd").apply(self)
	preload("res://scripts/scene_grounding_cleanup.gd").apply(self)
	if not Engine.is_editor_hint() and not has_node("StreamBlooms"):
		var blooms := preload("res://scripts/stream_blooms.gd").new()
		blooms.name = "StreamBlooms"
		add_child(blooms)
	if not Engine.is_editor_hint() and not has_node("NacreObservatory"):
		var observatory := preload("res://scripts/nacre_observatory.gd").new()
		observatory.name = "NacreObservatory"
		add_child(observatory)
	await _loading_frame()
	preload("res://scripts/stream_source_rocks.gd").apply(self)
	# Existing grass on the restored cave path is redistributed along its verges.
	var verge_grass := get_node_or_null("Original/EnvironmentArt/OriginalGeometry/Undergrowth") as MeshInstance3D
	if verge_grass != null:
		verge_grass.mesh = preload("res://assets/environment/path_edge_grass/undergrowth.res")
	await _loading_frame()
	preload("res://scripts/broadleaf_foliage.gd").apply(self)
	preload("res://scripts/pine_foliage.gd").apply(self)
	preload("res://scripts/castle_materials.gd").apply(self)
	var bread_supply := get_node_or_null("Sectors/WesternPlains/MarketBreadSupply")
	if bread_supply != null and bread_supply.has_method("sync_display"):
		bread_supply.sync_display()
	var sapins := get_node_or_null("SapinsChateau")
	if sapins != null:
		preload("res://scripts/natural_surface_materials.gd").apply(sapins)
	preload("res://scripts/fern_replacements.gd").apply(self)
	preload("res://scripts/grass_replacements.gd").apply(self)
	preload("res://scripts/farm_clearance.gd").apply(self)
	await preload("res://scripts/caravane_route_clearance.gd").apply(self, _loading_frame)
	await _loading_frame()
	preload("res://scripts/oasis_rocks_replacements.gd").apply(self)
	await preload("res://scripts/corrupted_forest_cleanup.gd").apply(self, _loading_frame)
	if get_node_or_null("CorruptedForestMist") == null:
		var mist := preload("res://scripts/corrupted_forest_mist.gd").new()
		mist.name = "CorruptedForestMist"
		add_child(mist)
	await _loading_frame()
	preload("res://scripts/stream_grass_trial.gd").apply(self)
	if not Engine.is_editor_hint() and not has_node("Earthbeats"):
		var beats := preload("res://scripts/earthbeats.gd").new()
		beats.name = "Earthbeats"
		add_child(beats)
	if get_node_or_null("PontRuisseau") == null:
		var bridge := preload("res://scripts/pont_ruisseau.gd").new()
		bridge.name = "PontRuisseau"
		add_child(bridge)
	if not Engine.is_editor_hint() and not has_meta("baking_thicket") and not has_node("ForetMalefique/Thicket"):
		var thicket := preload("res://scripts/corrupted_thicket.gd").new()
		thicket.name = "Thicket"
		$ForetMalefique.add_child(thicket)
	if not Engine.is_editor_hint() and get_node_or_null("EnemyActivity") == null:
		if not has_meta("baking_thicket") and not has_node("Marsh"):
			var marsh := preload("res://scripts/forest_marsh.gd").new()
			marsh.name = "Marsh"
			add_child(marsh)
		var activity := preload("res://scripts/enemy_activity.gd").new()
		activity.name = "EnemyActivity"
		add_child(activity)
	if not Engine.is_editor_hint() and get_node_or_null("CaveEncounter") == null:
		var encounter := preload("res://scripts/cave_encounter.gd").new()
		encounter.name = "CaveEncounter"
		add_child(encounter)
	# Apply the visual wood after path cuts and the refuge's fir placements.
	if not has_meta("baking_wood"):
		preload("res://scripts/tree_wood.gd").apply(self)
	if not Engine.is_editor_hint() and get_node_or_null("LakeMonster") == null:
		var lake_monster := preload("res://scripts/lake_monster.gd").new()
		lake_monster.name = "LakeMonster"
		lake_monster.stream_model = true
		lake_monster.position = Vector3(7.0, 5.5, -213.0)
		add_child(lake_monster)

	if not Engine.is_editor_hint() and get_node_or_null("StreamTrout") == null:
		var trout := preload("res://scripts/stream_trout_population.gd").new()
		trout.name = "StreamTrout"
		add_child(trout)
	if not Engine.is_editor_hint() and get_node_or_null("CaravaneCircuit") == null:
		var caravan := preload("res://scripts/caravane_circuit.gd").new()
		caravan.name = "CaravaneCircuit"
		add_child(caravan)

	if has_node("CampGround"):
		for patch in $CampGround.get_children():
			patch.material_override = ground
	elif not Engine.is_editor_hint():
		var terrain := get_node_or_null("Sectors/Tile_02_vallee_des_sources/Art/Terrain") as MeshInstance3D
		var fire := get_node_or_null("Sectors/CampBandits/Flammes_Animees/FireLight") as OmniLight3D
		if terrain and fire and terrain.mesh is ArrayMesh and terrain.mesh.get_surface_count() == 1 \
				and terrain.mesh.surface_get_primitive_type(0) == Mesh.PRIMITIVE_TRIANGLES \
				and terrain.mesh.surface_get_array_index_len(0) > 0 \
				and terrain.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_NORMAL:
			var patches := preload("res://scripts/camp_ground.gd").new()
			patches.name = "CampGround"
			add_child(patches)
			patches.setup(terrain, fire)

	await _loading_frame()
	if not Engine.is_editor_hint() and get_node_or_null("ForestMotes") == null:
		var harvest := preload("res://scripts/harvest_world.gd").new()
		harvest.name = "HarvestWorld"
		add_child(harvest)
		var fishing := preload("res://scripts/stream_fishing.gd").new()
		fishing.name = "StreamFishing"
		add_child(fishing)
		var motes := preload("res://scripts/forest_motes.gd").new()
		motes.name = "ForestMotes"
		add_child(motes)
		if get_node_or_null("InsectManager") == null:
			var insects := preload("res://scripts/insect_manager.gd").new()
			insects.name = "InsectManager"
			add_child(insects)
		if get_node_or_null("StreamAudioEmitter") == null:
			var stream_audio := preload("res://scripts/stream_audio_emitter.gd").new()
			stream_audio.name = "StreamAudioEmitter"
			add_child(stream_audio)
		if get_node_or_null("ForestBirdsAmbience") == null:
			var birds_audio := preload("res://scripts/forest_birds_ambience.gd").new()
			birds_audio.name = "ForestBirdsAmbience"
			add_child(birds_audio)
		if get_node_or_null("AltitudeWindBreeze") == null:
			var altitude_breeze := preload("res://scripts/altitude_wind_breeze.gd").new()
			altitude_breeze.name = "AltitudeWindBreeze"
			add_child(altitude_breeze)
