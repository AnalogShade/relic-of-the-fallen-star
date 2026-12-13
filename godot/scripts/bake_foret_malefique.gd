extends Node3D
## Re-bakes all 18 Evil Forest (Forêt Maléfique) Diablo IV PBR prefabs
## and generates scenes/world/foret_malefique.tscn with:
## - Unified organic boundary (zero dead trees on bright green grass)
## - Wide, completely clear trail corridor from entrance to exit
## - Spacious cross-category obstacle spacing & open spider brood clearings
## - Subtle warm ember glow lights on incandescent volcanic rocks & charred split trees

const ASSETS := "res://assets/environment/vegetation_corrompue/"
const PREFABS := "res://scenes/vegetation_corrompue/"
const OUTPUT := "res://scenes/world/foret_malefique.tscn"

const ZONE = preload("res://scripts/corrupted_forest_zone.gd")
const TRAILS = preload("res://scripts/forest_trails.gd")
const CARAVAN = preload("res://scripts/caravane_route_clearance.gd")

const BROOD_CENTERS: Array[Vector2] = [
	Vector2(-230.0, -150.0),
	Vector2(-234.0, -226.0),
	Vector2(-182.0, -162.0),
]

var rng := RandomNumberGenerator.new()
var world: Node3D
var space_state: PhysicsDirectSpaceState3D
# Each entry is Vector3(x, z, footprint_radius) for strict navigable spacing
var solid_obstacles: Array[Vector3] = []
var tree_points: Array[Vector2] = []
var monolith_points: Array[Vector2] = []

func _ready() -> void:
	rng.seed = 20261213
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PREFABS))

	print("--- Step 1: Building 18 Diablo IV PBR Prefabs ---")
	var prefabs := create_prefabs()

	print("--- Step 2: Instantiating World for Physics Sampling ---")
	world = load("res://scenes/world/open_world.tscn").instantiate()
	add_child(world)
	var hud := world.get_node_or_null("Original/HUD")
	if hud:
		hud.hide()
	var player := world.get_node_or_null("Original/Player")
	if player:
		player.set_physics_process(false)
	# Hide existing ForetMalefique so raycasts hit clean terrain & existing world rocks
	var old_foret := world.get_node_or_null("ForetMalefique")
	if old_foret:
		old_foret.queue_free()

	for i in range(30):
		await get_tree().physics_frame
	space_state = world.get_world_3d().direct_space_state

	print("--- Step 3: Generating Spacious Corrupted Forest Layout ---")
	var foret := Node3D.new()
	foret.name = "ForetMalefique"
	foret.set_script(preload("res://scripts/corrupted_forest_broods.gd"))
	var spiders := preload("res://scenes/world/forest_spiders.tscn").instantiate()
	foret.add_child(spiders)
	spiders.owner = foret
	var grove := preload("res://scenes/world/guardian_grove.tscn").instantiate()
	foret.add_child(grove)
	grove.owner = foret
	for prop in grove.get_children():
		solid_obstacles.append(Vector3(prop.position.x, prop.position.z, 1.5))

	var grp_arbres := _make_group(foret, "ArbresMacabres")
	var grp_sapins := _make_group(foret, "SapinsCorrompus")
	var grp_arbustes := _make_group(foret, "ArbustesMorts")
	var grp_bois := _make_group(foret, "SouchesEtTroncs")
	var grp_roches := _make_group(foret, "RochesMalefiques")
	var grp_ronces := _make_group(foret, "Ronces")
	var grp_feuilles := _make_group(foret, "FeuillesMortes")

	var x_min := -281.0
	var x_max := -132.0
	var z_min := -278.0
	var z_max := -86.0

	# 0. Intentional atmospheric framing along the trail entrance & key bends (6.2m-8.2m off-axis)
	var landmark_specs := [
		# Entrance gatekeepers right after ground transitions to dark corrupted soil
		{"p": Vector2(-184.5, -104.5), "kind": "arbre_chene_torture", "grp": grp_arbres, "r": 1.6, "sc": 1.08},
		{"p": Vector2(-199.5, -99.0), "kind": "arbre_macabre_grand", "grp": grp_arbres, "r": 1.5, "sc": 1.06},
		{"p": Vector2(-189.0, -116.5), "kind": "roche_malefique_monolithe", "grp": grp_roches, "r": 1.7, "sc": 1.05},
		{"p": Vector2(-203.0, -118.0), "kind": "arbre_calcine_fendu", "grp": grp_arbres, "r": 1.4, "sc": 1.02},
		# Mid-forest trail framing
		{"p": Vector2(-216.0, -134.0), "kind": "roche_malefique_plateau", "grp": grp_roches, "r": 2.1, "sc": 1.0},
		{"p": Vector2(-201.0, -142.0), "kind": "arbre_chene_torture", "grp": grp_arbres, "r": 1.6, "sc": 1.10},
		{"p": Vector2(-226.5, -162.0), "kind": "roche_malefique_monolithe", "grp": grp_roches, "r": 1.7, "sc": 1.12},
		{"p": Vector2(-210.0, -172.0), "kind": "arbre_calcine_fendu", "grp": grp_arbres, "r": 1.4, "sc": 1.05},
		# Northern bend toward desert exit
		{"p": Vector2(-232.0, -190.0), "kind": "arbre_macabre_grand", "grp": grp_arbres, "r": 1.5, "sc": 1.12},
		{"p": Vector2(-218.5, -206.0), "kind": "roche_malefique_monolithe", "grp": grp_roches, "r": 1.7, "sc": 1.02},
		{"p": Vector2(-204.5, -218.0), "kind": "arbre_mort_penche", "grp": grp_arbres, "r": 1.3, "sc": 1.04},
	]
	var landmark_count := 0
	for idx in range(landmark_specs.size()):
		var spec: Dictionary = landmark_specs[idx]
		var p2: Vector2 = spec.p
		if not ZONE.is_in_forest(p2, -1.2):
			continue
		if _trail_dist(p2) < 5.0:
			continue
		var hit := safe_ground(p2, 1.8)
		if hit.is_empty():
			continue
		var kind: String = spec.kind
		var inst: Node3D = prefabs[kind].instantiate()
		inst.name = "Landmark_%s_%02d" % [kind, idx + 1]
		spec.grp.add_child(inst)
		inst.owner = foret
		inst.position = hit.position - Vector3.UP * 0.06
		inst.rotation.y = rng.randf_range(0, TAU)
		inst.scale = Vector3.ONE * float(spec.sc)
		solid_obstacles.append(Vector3(p2.x, p2.y, float(spec.r)))
		if spec.grp == grp_arbres:
			tree_points.append(p2)
		elif kind == "roche_malefique_monolithe":
			monolith_points.append(p2)
		landmark_count += 1

	# 1. Main Dead Deciduous Trees (5 distinct PBR varieties for rich non-repetitive canopy)
	var tree_types := [
		"arbre_macabre_grand",
		"arbre_chene_torture",
		"arbre_macabre_moyen",
		"arbre_mort_penche",
		"arbre_calcine_fendu",
	]
	var count_trees := 0
	for attempt in range(3600):
		if count_trees >= 56:
			break
		var p2 := Vector2(rng.randf_range(x_min, x_max), rng.randf_range(z_min, z_max))
		if not ZONE.is_in_forest(p2, -2.5):
			continue
		if _trail_dist(p2) < 5.4:
			continue
		if _near_brood(p2, 8.0):
			continue
		if not _has_space(p2, 1.5, 4.6):
			continue
		var hit := safe_ground(p2, 2.0)
		if hit.is_empty():
			continue

		var kind: String = tree_types[rng.randi() % tree_types.size()]
		var inst: Node3D = prefabs[kind].instantiate()
		inst.name = "%s_%02d" % [kind, count_trees + 1]
		grp_arbres.add_child(inst)
		inst.owner = foret
		inst.position = hit.position - Vector3.UP * 0.06
		inst.rotation.y = rng.randf_range(0, TAU)
		var sc := rng.randf_range(0.86, 1.18)
		inst.scale = Vector3(sc, sc * rng.randf_range(0.92, 1.08), sc)

		solid_obstacles.append(Vector3(p2.x, p2.y, 1.5))
		tree_points.append(p2)
		count_trees += 1

	# 2. Corrupted & Skeletal Pines
	var pine_types := ["sapin_corrompu_grand", "sapin_squelettique_tordu"]
	var count_pines := 0
	for attempt in range(2600):
		if count_pines >= 34:
			break
		var p2 := Vector2(rng.randf_range(x_min, x_max), rng.randf_range(z_min, z_max))
		if not ZONE.is_in_forest(p2, -2.5):
			continue
		if _trail_dist(p2) < 5.2:
			continue
		if _near_brood(p2, 7.8):
			continue
		if not _has_space(p2, 1.2, 4.2):
			continue
		var hit := safe_ground(p2, 1.6)
		if hit.is_empty():
			continue

		var kind: String = pine_types[rng.randi() % pine_types.size()]
		var inst: Node3D = prefabs[kind].instantiate()
		inst.name = "%s_%02d" % [kind, count_pines + 1]
		grp_sapins.add_child(inst)
		inst.owner = foret
		inst.position = hit.position - Vector3.UP * 0.06
		inst.rotation.y = rng.randf_range(0, TAU)
		var sc := rng.randf_range(0.84, 1.20)
		inst.scale = Vector3(sc, sc * rng.randf_range(0.94, 1.10), sc)

		solid_obstacles.append(Vector3(p2.x, p2.y, 1.2))
		tree_points.append(p2)
		count_pines += 1

	# 3. Sculpted Volcanic Rocks: Ember Monoliths, Ember Plateaus & Pure Dark Basalt Clusters
	var monolith_count := 0
	for attempt in range(1000):
		if monolith_count >= 9:
			break
		var p2 := Vector2(rng.randf_range(x_min + 6, x_max - 6), rng.randf_range(z_min + 6, z_max - 6))
		if not ZONE.is_in_forest(p2, -4.0):
			continue
		if _trail_dist(p2) < 5.6:
			continue
		if _near_brood(p2, 8.5):
			continue
		var too_close_m := false
		for m in monolith_points:
			if p2.distance_to(m) < 18.0:
				too_close_m = true
				break
		if too_close_m or not _has_space(p2, 1.7, 4.0):
			continue
		var hit := safe_ground(p2, 2.0)
		if hit.is_empty():
			continue

		var inst: Node3D = prefabs["roche_malefique_monolithe"].instantiate()
		inst.name = "RocheMonolithe_%02d" % [monolith_count + 1]
		grp_roches.add_child(inst)
		inst.owner = foret
		inst.position = hit.position - Vector3.UP * 0.12
		inst.rotation.y = rng.randf_range(0, TAU)
		inst.rotation.x = rng.randf_range(-0.06, 0.06)
		inst.rotation.z = rng.randf_range(-0.06, 0.06)
		inst.scale = Vector3.ONE * rng.randf_range(0.92, 1.28)
		solid_obstacles.append(Vector3(p2.x, p2.y, 1.7))
		monolith_points.append(p2)
		monolith_count += 1

	var plateau_count := 0
	for attempt in range(1000):
		if plateau_count >= 13:
			break
		var p2 := Vector2(rng.randf_range(x_min + 5, x_max - 5), rng.randf_range(z_min + 5, z_max - 5))
		if not ZONE.is_in_forest(p2, -3.5):
			continue
		if _trail_dist(p2) < 5.4:
			continue
		if _near_brood(p2, 8.0):
			continue
		if not _has_space(p2, 2.2, 3.8):
			continue
		var hit := safe_ground(p2, 2.2)
		if hit.is_empty():
			continue

		var inst: Node3D = prefabs["roche_malefique_plateau"].instantiate()
		inst.name = "RochePlateau_%02d" % [plateau_count + 1]
		grp_roches.add_child(inst)
		inst.owner = foret
		inst.position = hit.position - Vector3.UP * 0.08
		inst.rotation.y = rng.randf_range(0, TAU)
		inst.scale = Vector3.ONE * rng.randf_range(0.85, 1.20)
		solid_obstacles.append(Vector3(p2.x, p2.y, 2.2))
		plateau_count += 1

	var eclats_count := 0
	for attempt in range(1200):
		if eclats_count >= 18:
			break
		var p2 := Vector2(rng.randf_range(x_min + 4, x_max - 4), rng.randf_range(z_min + 4, z_max - 4))
		if not ZONE.is_in_forest(p2, -2.5):
			continue
		if _trail_dist(p2) < 4.8:
			continue
		if _near_brood(p2, 7.5):
			continue
		if not _has_space(p2, 1.6, 3.6):
			continue
		var hit := safe_ground(p2, 1.6)
		if hit.is_empty():
			continue

		var inst: Node3D = prefabs["roche_eclats_amas"].instantiate()
		inst.name = "RocheEclats_%02d" % [eclats_count + 1]
		grp_roches.add_child(inst)
		inst.owner = foret
		inst.position = hit.position - Vector3.UP * 0.06
		inst.rotation.y = rng.randf_range(0, TAU)
		inst.scale = Vector3.ONE * rng.randf_range(0.82, 1.18)
		solid_obstacles.append(Vector3(p2.x, p2.y, 1.6))
		eclats_count += 1

	# 4. Low Gnarled Dead Shrubs (variety in mid-story without blocking paths)
	var shrub_count := 0
	for attempt in range(1200):
		if shrub_count >= 24:
			break
		var p2: Vector2
		if rng.randf() < 0.65 and tree_points.size() > 0:
			var base_t: Vector2 = tree_points[rng.randi() % tree_points.size()]
			p2 = base_t + Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(3.8, 7.0)
		else:
			p2 = Vector2(rng.randf_range(x_min, x_max), rng.randf_range(z_min, z_max))
		if not ZONE.is_in_forest(p2, -2.0):
			continue
		if _trail_dist(p2) < 4.8:
			continue
		if _near_brood(p2, 7.0):
			continue
		if not _has_space(p2, 0.9, 3.4):
			continue
		var hit := safe_ground(p2, 1.0)
		if hit.is_empty():
			continue
		var inst: Node3D = prefabs["arbuste_mort_tordu"].instantiate()
		inst.name = "ArbusteMort_%02d" % [shrub_count + 1]
		grp_arbustes.add_child(inst)
		inst.owner = foret
		inst.position = hit.position - Vector3.UP * 0.04
		inst.rotation.y = rng.randf_range(0, TAU)
		inst.scale = Vector3.ONE * rng.randf_range(0.82, 1.22)
		solid_obstacles.append(Vector3(p2.x, p2.y, 0.9))
		shrub_count += 1

	# 5. Stumps & Fallen Logs (airy count so the forest stays comfortable to navigate)
	var wood_types := ["souche_evidee_dechiquetee", "souche_basse_noueuse", "tronc_couche_eclate"]
	var wood_count := 0
	for attempt in range(1200):
		if wood_count >= 26:
			break
		var p2: Vector2
		if rng.randf() < 0.6 and tree_points.size() > 0:
			var base_t: Vector2 = tree_points[rng.randi() % tree_points.size()]
			p2 = base_t + Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(4.5, 8.5)
		else:
			p2 = Vector2(rng.randf_range(x_min, x_max), rng.randf_range(z_min, z_max))
		if not ZONE.is_in_forest(p2, -2.5):
			continue
		if _trail_dist(p2) < 5.0:
			continue
		if _near_brood(p2, 7.5):
			continue
		var kind: String = wood_types[rng.randi() % wood_types.size()]
		var fp := 2.4 if kind == "tronc_couche_eclate" else 1.1
		if not _has_space(p2, fp, 3.6):
			continue
		var hit := safe_ground(p2, 1.6)
		if hit.is_empty():
			continue
		var inst: Node3D = prefabs[kind].instantiate()
		inst.name = "%s_%02d" % [kind, wood_count + 1]
		grp_bois.add_child(inst)
		inst.owner = foret
		inst.position = hit.position - Vector3.UP * 0.04
		inst.rotation.y = rng.randf_range(0, TAU)
		inst.scale = Vector3.ONE * rng.randf_range(0.85, 1.15)
		solid_obstacles.append(Vector3(p2.x, p2.y, fp))
		wood_count += 1

	# 6. Thorny Brambles (nestled close to trunks, strictly off paths & open walkways)
	var ronces_count := 0
	for attempt in range(1200):
		if ronces_count >= 34:
			break
		if tree_points.is_empty():
			break
		var base_t: Vector2 = tree_points[rng.randi() % tree_points.size()]
		var p2 := base_t + Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(1.6, 3.0)
		if not ZONE.is_in_forest(p2, -2.0):
			continue
		if _trail_dist(p2) < 4.2:
			continue
		if _near_brood(p2, 6.5):
			continue
		var hit := safe_ground(p2, 0.7)
		if hit.is_empty():
			continue
		var inst: Node3D = prefabs["ronces_epineuses"].instantiate()
		inst.name = "Ronces_%02d" % [ronces_count + 1]
		grp_ronces.add_child(inst)
		inst.owner = foret
		inst.position = hit.position - Vector3.UP * 0.02
		inst.rotation.y = rng.randf_range(0, TAU)
		inst.scale = Vector3.ONE * rng.randf_range(0.78, 1.18)
		ronces_count += 1

	# 7. Realistic Alpha-Cutout Dead Leaf Carpets, Drifts & Twigs
	var leaf_types := ["nappe_feuilles_dispersees", "nappe_feuilles_dispersees", "tas_feuilles_mortes_01", "feuilles_mortes_brindilles"]
	var leaf_count := 0
	for attempt in range(2200):
		if leaf_count >= 95:
			break
		var p2: Vector2
		if rng.randf() < 0.75 and tree_points.size() > 0:
			var base_t: Vector2 = tree_points[rng.randi() % tree_points.size()]
			p2 = base_t + Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(1.4, 5.2)
		else:
			p2 = Vector2(rng.randf_range(x_min, x_max), rng.randf_range(z_min, z_max))
		if not ZONE.is_in_forest(p2, -0.8):
			continue
		var kind: String = leaf_types[rng.randi() % leaf_types.size()]
		# Keep the center of the dirt trail clean; allow flat leaf scatter near trail verges
		var min_t := 2.4 if kind == "nappe_feuilles_dispersees" else 3.8
		if _trail_dist(p2) < min_t:
			continue
		var hit := safe_ground(p2, 0.45)
		if hit.is_empty():
			continue
		var inst: Node3D = prefabs[kind].instantiate()
		inst.name = "%s_%02d" % [kind, leaf_count + 1]
		grp_feuilles.add_child(inst)
		inst.owner = foret
		inst.position = hit.position
		# Align ground-hugging leaf carpets subtly to local terrain normal so edges never float!
		var up: Vector3 = hit.normal.normalized()
		var yaw := rng.randf_range(0, TAU)
		var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
		var right := up.cross(fwd).normalized()
		fwd = right.cross(up).normalized()
		inst.basis = Basis(right, up, fwd)
		inst.scale = Vector3.ONE * rng.randf_range(0.85, 1.32)
		leaf_count += 1

	print("SUMMARY: Placed ", landmark_count, " trail landmarks, ", count_trees, " dead trees, ",
		count_pines, " corrupted pines, ", shrub_count, " dead shrubs, ",
		monolith_count, " ember monoliths, ", plateau_count, " ember plateaus, ",
		eclats_count, " dark basalt clusters, ", wood_count, " stumps/logs, ",
		ronces_count, " brambles, ", leaf_count, " realistic dead-leaf carpets.")

	# Step 4: Pack and Save foret_malefique.tscn
	for i in range(10):
		await get_tree().process_frame
	var packed := PackedScene.new()
	var pack_err := packed.pack(foret)
	print("PACK ERR: ", pack_err)
	var save_err := ResourceSaver.save(packed, OUTPUT)
	print("SAVE SCENE ERR: ", save_err)

	foret.free()
	world.queue_free()
	print("BAKE_FORET_MALEFIQUE_COMPLETE")
	get_tree().quit()

func _make_group(root: Node3D, gname: String) -> Node3D:
	var g := Node3D.new()
	g.name = gname
	root.add_child(g)
	g.owner = root
	return g

func _trail_dist(p: Vector2) -> float:
	return minf(TRAILS.distance_to_path(p), CARAVAN.distance_to_loop(p))

func _near_brood(p: Vector2, clear_r: float) -> bool:
	if p.distance_to(Vector2(-260, -260)) < 14.0:
		return true
	for c in BROOD_CENTERS:
		if p.distance_to(c) < clear_r:
			return true
	return false

func _has_space(p: Vector2, my_radius: float, min_gap: float) -> bool:
	for obs in solid_obstacles:
		var d := p.distance_to(Vector2(obs.x, obs.y))
		if d < (my_radius + obs.z + min_gap):
			return false
	return true

func safe_ground(p: Vector2, radius: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 150.0, p.y), Vector3(p.x, -20.0, p.y), 1)
	var hit := space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.76 or hit.position.y < 4.0:
		return {}
	if hit.position.x < -283.0 or hit.position.z < -281.5:
		return {}
	var collider_path := str(hit.collider.get_path())
	if "Castle" in collider_path or "Chateau" in collider_path or not ("Terrain" in collider_path):
		return {}

	var sq := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	sq.shape = sphere
	sq.transform.origin = hit.position + Vector3.UP * (radius + 0.15)
	sq.collision_mask = 1
	var overlaps := space_state.intersect_shape(sq, 4)
	for o in overlaps:
		var collider = o.get("collider")
		if collider != null:
			var path := str(collider.get_path())
			if not ("Terrain" in path):
				return {}
	return hit

func create_prefabs() -> Dictionary:
	var dict := {}

	var configs = {
		"arbre_macabre_grand": {"type": "capsule", "r": 0.56, "h": 5.4, "cy": 2.7},
		"arbre_macabre_moyen": {"type": "capsule", "r": 0.44, "h": 4.2, "cy": 2.1},
		"arbre_mort_penche": {"type": "capsule", "r": 0.45, "h": 4.0, "cy": 2.0},
		"arbre_chene_torture": {"type": "capsule", "r": 0.68, "h": 4.6, "cy": 2.3},
		"arbre_calcine_fendu": {"type": "capsule", "r": 0.54, "h": 5.0, "cy": 2.5, "ember_light": Vector3(0.35, 1.85, 0.0), "ember_energy": 0.85, "ember_range": 4.2},
		"sapin_corrompu_grand": {"type": "capsule", "r": 0.44, "h": 6.0, "cy": 3.0},
		"sapin_squelettique_tordu": {"type": "capsule", "r": 0.38, "h": 4.8, "cy": 2.4},
		"arbuste_mort_tordu": {"type": "cylinder", "r": 0.55, "h": 1.4, "cy": 0.7},
		"souche_evidee_dechiquetee": {"type": "cylinder", "r": 0.85, "h": 1.5, "cy": 0.75},
		"souche_basse_noueuse": {"type": "cylinder", "r": 0.78, "h": 1.0, "cy": 0.5},
		"tronc_couche_eclate": {"type": "box", "size": Vector3(4.6, 0.85, 1.15), "cy": 0.42},
		"roche_malefique_monolithe": {"type": "cylinder", "r": 1.05, "h": 3.8, "cy": 1.9, "ember_light": Vector3(0.0, 1.55, 0.0), "ember_energy": 1.55, "ember_range": 6.2},
		"roche_malefique_plateau": {"type": "cylinder", "r": 1.55, "h": 1.6, "cy": 0.8, "ember_light": Vector3(0.0, 1.15, 0.0), "ember_energy": 1.25, "ember_range": 5.5},
		"roche_eclats_amas": {"type": "cylinder", "r": 1.25, "h": 1.1, "cy": 0.55},
		"ronces_epineuses": {"type": "none"},
		"tas_feuilles_mortes_01": {"type": "none"},
		"nappe_feuilles_dispersees": {"type": "none"},
		"feuilles_mortes_brindilles": {"type": "none"},
	}

	for slug in configs:
		var target_tscn: String = PREFABS + slug + ".tscn"
		var glb_path: String = ASSETS + slug + ".glb"

		var scene := Node3D.new()
		scene.name = slug.to_pascal_case()

		var art: Node3D = load(glb_path).instantiate()
		art.name = "Visual"
		scene.add_child(art)
		art.owner = scene

		var cfg: Dictionary = configs[slug]
		if cfg.type != "none":
			var body := StaticBody3D.new()
			body.name = "CollisionBody"
			body.collision_layer = 1
			body.collision_mask = 0
			scene.add_child(body)
			body.owner = scene

			var col := CollisionShape3D.new()
			col.name = "Shape"
			if cfg.type == "capsule":
				var cap := CapsuleShape3D.new()
				cap.radius = cfg.r
				cap.height = cfg.h
				col.shape = cap
				col.position.y = cfg.cy
			elif cfg.type == "cylinder":
				var cyl := CylinderShape3D.new()
				cyl.radius = cfg.r
				cyl.height = cfg.h
				col.shape = cyl
				col.position.y = cfg.cy
			elif cfg.type == "box":
				var bx := BoxShape3D.new()
				bx.size = cfg.size
				col.shape = bx
				col.position.y = cfg.cy
			body.add_child(col)
			col.owner = scene

		# Subtle warm ember glow light around incandescent rocks & lightning-split trees
		if cfg.has("ember_light"):
			var light := OmniLight3D.new()
			light.name = "EmberGlow"
			light.position = cfg.ember_light
			light.light_color = Color(1.0, 0.35, 0.08, 1.0)
			light.light_energy = float(cfg.ember_energy)
			light.omni_range = float(cfg.ember_range)
			light.omni_attenuation = 1.65
			light.shadow_enabled = false
			light.distance_fade_enabled = true
			light.distance_fade_begin = 30.0
			light.distance_fade_length = 14.0
			scene.add_child(light)
			light.owner = scene

		var packed := PackedScene.new()
		assert(packed.pack(scene) == OK)
		assert(ResourceSaver.save(packed, target_tscn) == OK)
		scene.free()

		dict[slug] = load(target_tscn)
		print("Prefab generated: ", target_tscn)

	return dict
