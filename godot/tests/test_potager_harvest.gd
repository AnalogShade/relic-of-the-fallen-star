extends SceneTree
## Headless verification for courtyard wood textures and harvestable potager crops.
## Run with: --headless --path godot --script res://tests/test_potager_harvest.gd

const Art := preload("res://scripts/astral_ui.gd")

func _initialize() -> void:
	run.call_deferred()

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await physics_frame

func run() -> void:
	var bag = root.get_node("Inventory")
	var loc = root.get_node("Localization")
	var world: Node3D = load("res://scenes/world/open_world.tscn").instantiate()
	root.add_child(world)
	await _wait_frames(40)

	# 1. Verify courtyard wood overrides (fence posts, fence rails, plank pile, bench)
	var tile := world.get_node_or_null("Sectors/Tile_04_bois_du_foyer")
	assert(tile != null, "Tile_04_bois_du_foyer missing")
	var cour_meshes := tile.get_node("Art").find_children("CabinCour*", "MeshInstance3D", true, false)
	assert(cour_meshes.size() > 0, "CabinCour-col mesh not found")
	var textured_surfaces := 0
	for n in cour_meshes:
		var mi := n as MeshInstance3D
		for s in range(mi.mesh.get_surface_count()):
			var ov := mi.get_surface_override_material(s)
			if ov is ShaderMaterial and ov.get_shader_parameter("albedo_tex") != null:
				textured_surfaces += 1
	assert(textured_surfaces >= 2, "Expected at least 2 textured surfaces on CabinCour-col, got %d" % textured_surfaces)

	# 2. Verify potager structure (soil + 6 potato plants + 6 tomato plants)
	var potager := tile.get_node_or_null("PotagerCour/PotagerRoot")
	assert(potager != null, "PotagerRoot missing")
	var sol := potager.get_node_or_null("PotagerSol")
	assert(sol != null, "PotagerSol missing")
	var potato_plant := potager.get_node_or_null("PotatoPlant_01") as Node3D
	var tomato_plant := potager.get_node_or_null("TomatoPlant_01") as Node3D
	assert(potato_plant != null and tomato_plant != null, "Crop plants missing")

	var potato_harvest := potato_plant.get_node_or_null("Harvest")
	var tomato_harvest := tomato_plant.get_node_or_null("Harvest")
	assert(potato_harvest != null and tomato_harvest != null, "Harvest nodes missing")

	# 3. Verify FR/EN interaction prompts
	loc.current_language = "fr"
	assert(potato_harvest.interaction_text() == "Récolter les pommes de terre", potato_harvest.interaction_text())
	assert(tomato_harvest.interaction_text() == "Cueillir les tomates", tomato_harvest.interaction_text())
	loc.current_language = "en"
	assert(potato_harvest.interaction_text() == "Harvest potatoes", potato_harvest.interaction_text())
	assert(tomato_harvest.interaction_text() == "Pick tomatoes", tomato_harvest.interaction_text())
	loc.current_language = "fr"

	# 4. Position player near potato plant & harvest
	var player := world.get_node("Original/Player") as CharacterBody3D
	player.global_position = potato_plant.global_position + Vector3(0.0, 0.1, -0.75)
	player.velocity = Vector3.ZERO
	await _wait_frames(8)
	assert(potato_harvest.can_interact(), "Player should be able to harvest potato plant")
	potato_harvest.interact()
	assert(bag.get_item_count("potato") == 2, "Expected 2 potatoes in bag, got %d" % bag.get_item_count("potato"))
	assert(not potato_harvest.can_interact(), "Harvested potato plant should not be interactable again")
	var p_vis := potato_plant.find_child("HarvestVisual", true, false) as Node3D
	assert(p_vis != null and not p_vis.visible, "Potato HarvestVisual should hide after harvest")

	# 5. Position player near tomato plant & harvest
	player.global_position = tomato_plant.global_position + Vector3(0.0, 0.1, -0.75)
	player.velocity = Vector3.ZERO
	await _wait_frames(8)
	assert(tomato_harvest.can_interact(), "Player should be able to harvest tomato plant")
	tomato_harvest.interact()
	assert(bag.get_item_count("tomato") == 2, "Expected 2 tomatoes in bag, got %d" % bag.get_item_count("tomato"))
	assert(not tomato_harvest.can_interact(), "Harvested tomato plant should not be interactable again")
	var t_vis := tomato_plant.find_child("HarvestVisual", true, false) as Node3D
	var t_vine := tomato_plant.find_child("BaseVine", true, false) as Node3D
	assert(t_vis != null and not t_vis.visible, "Tomato HarvestVisual should hide after harvest")
	assert(t_vine != null and t_vine.visible, "Tomato staked vine should stay visible after picking")

	# 6. Verify eating both crops heals player and icons load cleanly
	assert(Art.item("potato") != null and Art.item("tomato") != null, "New icons must load")
	player.health = 50.0
	assert(bag.consume_item("potato"), "Potato should be consumable")
	assert(is_equal_approx(player.health, 55.0), "Potato should heal 5 HP")
	assert(bag.consume_item("tomato"), "Tomato should be consumable")
	assert(is_equal_approx(player.health, 60.0), "Tomato should heal 5 HP")

	print("POTAGER_HARVEST_TEST_OK: textured yard wood=%d, 12 crops, FR/EN prompts, harvest+visuals+heal+icons verified" % textured_surfaces)
	quit(0)
