extends SceneTree
## Headless verification of the castle lower-town bread shortage & restocking loop:
## 1. Before Éline's wheat_harvest quest:
##    - The 3D bakery display surface ("Marché • Croûte dorée") is hidden (empty display).
##    - Inspecting the empty display or trying to buy bread in Merrick's shop opens Merrick's
##      flour-shortage clue dialogue (with live FR/EN switching), and bread cannot be bought.
##    - Other wares (e.g. roasted chicken) can still be purchased normally.
## 2. Completing Éline's wheat_harvest quest:
##    - Automatically restores the 3D bread display surface (override cleared).
##    - Disables the empty-display interactable prompt.
##    - Automatically unlocks bread for purchase in Merrick's Astral Shop UI.

func _fail(msg: String) -> void:
	printerr("FAIL: " + msg)
	quit(1)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world_scene := load("res://scenes/world/open_world.tscn") as PackedScene
	if world_scene == null:
		_fail("Could not load open_world.tscn")
		return
	var world := world_scene.instantiate()
	root.add_child(world)
	current_scene = world

	for _i in range(6):
		await physics_frame
		await process_frame

	var inv := root.get_node("/root/Inventory")
	var qm := root.get_node("/root/QuestManager")
	var dm := root.get_node("/root/DialogueManager")
	var loc := root.get_node("/root/Localization")
	var player := get_first_node_in_group("player") as CharacterBody3D
	var merrick := get_first_node_in_group("merchant") as CharacterBody3D
	var supply := get_first_node_in_group("market_bread_supply") as Node3D
	var farm := world.find_child("FermetteChateau", true, false) as Node3D

	if player == null or merrick == null or supply == null or farm == null:
		_fail("Missing core nodes: player=%s merrick=%s supply=%s farm=%s" % [
			player != null, merrick != null, supply != null, farm != null
		])
		return

	var orig_lang: String = loc.get_language()
	loc.set_language("fr")
	await process_frame

	# 1. Verify 3D bread display is bound to the ACTUAL current mesh surface and EMPTY before Éline's quest
	if supply.get_bread_surface_index() < 0 or supply.bread_mesh == null:
		_fail("MarketBreadSupply did not find the 'Marché • Croûte dorée' surface on CastleArchitecture")
		return
	var bound_mat: Material = supply.bread_mesh.mesh.surface_get_material(supply.get_bread_surface_index())
	if bound_mat == null or bound_mat.resource_name != "Marché • Croûte dorée":
		_fail("Bread surface index %d points to wrong material: %s" % [supply.get_bread_surface_index(), bound_mat.resource_name if bound_mat else "NULL"])
		return
	if supply.is_display_stocked():
		_fail("Bread display should be EMPTY before Éline's quest")
		return
	var override_before: Material = supply.bread_mesh.get_surface_override_material(supply.get_bread_surface_index())
	if override_before == null:
		_fail("Expected hidden ShaderMaterial override on bread surface before quest")
		return
	print("OK: 3D bread display surface [%d] ('%s') is hidden (empty stall) before quest" % [supply.get_bread_surface_index(), bound_mat.resource_name])

	# 2. Verify inspecting the empty bread display triggers Merrick's clue
	player.global_position = supply.global_position + Vector3(0.9, -0.7, 0.2)
	await physics_frame
	if not supply.can_interact():
		_fail("Empty bread display should be interactable before quest")
		return
	supply.interact()
	if not dm.is_open:
		_fail("Inspecting empty bread display should open Merrick's shortage dialogue")
		return
	if not ("farine" in dm.rich_text.text):
		_fail("Expected FR flour shortage clue in dialogue, got: %s" % dm.rich_text.text)
		return
	loc.set_language("en")
	await process_frame
	if not ("flour" in dm.rich_text.text):
		_fail("Expected live EN flour shortage clue in dialogue, got: %s" % dm.rich_text.text)
		return
	loc.set_language("fr")
	await process_frame
	dm.next_btn.pressed.emit()
	if dm.is_open:
		_fail("Merrick's single-page shortage dialogue should close on finish")
		return
	print("OK: Empty bread display triggers Merrick's flour-shortage dialogue (FR <-> EN live)")

	# 3. Open Merrick's Astral Shop before quest: bread blocked -> triggers dialogue, chicken purchasable
	inv.add_gold(50)
	player.global_position = merrick.global_position + Vector3(0.0, 0.0, 1.4)
	await physics_frame
	merrick.shop.open_shop()
	await process_frame
	if not merrick.shop.visible:
		_fail("Merrick shop should be visible")
		return
	if not merrick.shop.is_bread_unavailable("bread"):
		_fail("Shop should report bread unavailable before quest")
		return
	if merrick.shop.action_button.disabled:
		_fail("Bread action button ('Demander du pain à Merrick') should be enabled so player can ask Merrick")
		return
	if not ("Demander du pain" in merrick.shop.action_button.text):
		_fail("Unexpected bread shortage action button text: %s" % merrick.shop.action_button.text)
		return
	# Defense in depth: direct _buy("bread") must refuse before quest
	merrick.shop._buy("bread")
	if inv.get_item_count("bread") != 0:
		_fail("Bread must NOT be purchasable before quest")
		return
	# Other wares still work
	merrick.shop._buy("chicken")
	if inv.get_item_count("chicken") != 1 or inv.gold != 40:
		_fail("Other wares should still be purchasable before quest (chicken=%d gold=%d)" % [inv.get_item_count("chicken"), inv.gold])
		return
	# Clicking Bread card in shop opens Merrick's shortage dialogue
	var bread_card: Button = merrick.shop.ware_cards["bread"].button
	bread_card.pressed.emit()
	await process_frame
	if merrick.shop.visible or not dm.is_open:
		_fail("Clicking bread during shortage should close shop and open Merrick's dialogue")
		return
	dm.next_btn.pressed.emit()
	print("OK: Merrick Astral Shop blocks bread (triggers clue) while selling other wares")

	# 4. Complete Éline's wheat_harvest quest -> bread supply automatically restored!
	var farmer := farm.get_node("ElineFermiere") as CharacterBody3D
	var harvest_grp := farm.get_node("HarvestableWheat") as Node3D
	player.global_position = farmer.global_position + Vector3(0.0, 0.0, 1.4)
	await physics_frame
	farmer.interact()
	var guard := 0
	while dm.is_open and guard < 10:
		dm.next_btn.pressed.emit()
		guard += 1
	for i in range(6):
		var sheaf := harvest_grp.get_child(i) as Node3D
		player.global_position = sheaf.global_position + Vector3(0.0, 0.2, 0.8)
		await physics_frame
		sheaf.interact()
	player.global_position = farmer.global_position + Vector3(0.0, 0.0, 1.4)
	await physics_frame
	farmer.interact()
	guard = 0
	while dm.is_open and guard < 10:
		dm.next_btn.pressed.emit()
		guard += 1
	if not qm.is_quest_completed("wheat_harvest"):
		_fail("wheat_harvest should be completed")
		return
	await process_frame

	# 5. Verify 3D bread display AUTOMATICALLY restocked & empty-display interactable disabled
	if not supply.is_display_stocked():
		_fail("3D bread display should automatically restock after wheat_harvest completion")
		return
	var override_after: Material = supply.bread_mesh.get_surface_override_material(supply.get_bread_surface_index())
	if override_after != null:
		_fail("Expected bread surface override cleared (original golden crust restored) after quest")
		return
	player.global_position = supply.global_position + Vector3(0.9, -0.7, 0.2)
	await physics_frame
	if supply.can_interact():
		_fail("Empty bread display interactable should be disabled once bread is restocked")
		return
	print("OK: 3D bread display automatically restocked after completing Éline's quest!")

	# 6. Verify Merrick now sells bread cleanly in the Astral Shop UI
	player.global_position = merrick.global_position + Vector3(0.0, 0.0, 1.4)
	await physics_frame
	merrick.shop.open_shop()
	await process_frame
	if merrick.shop.is_bread_unavailable("bread"):
		_fail("Bread should now be available in Merrick's shop")
		return
	if not ("farine fraîche" in merrick.shop.greeting_label.text):
		_fail("Expected restored-supply greeting after having heard shortage, got: %s" % merrick.shop.greeting_label.text)
		return
	bread_card.pressed.emit()
	await process_frame
	if inv.get_item_count("bread") != 1 or inv.gold != 28:
		_fail("Expected 1 bread bought for 12 gold (bread=%d gold=%d)" % [inv.get_item_count("bread"), inv.gold])
		return
	merrick.shop.close_shop()
	loc.set_language(orig_lang)
	print("OK: Merrick sells bread normally after Éline's quest! (bread=1, gold=28)")
	print("ALL MARKET BREAD SUPPLY TESTS PASSED!")
	quit(0)
