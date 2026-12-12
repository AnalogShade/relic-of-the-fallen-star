extends SceneTree
## Run with --headless --path godot --script res://tests/test_astral_ui.gd.
## Only this process's in-memory bag and language are changed.
const Art = preload("res://scripts/astral_ui.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var bag = root.get_node("Inventory")
	var loc = root.get_node("Localization")
	var ui = bag.ui
	var journal = root.get_node("QuestManager")
	var first = ui.resources.get_child(0)
	var tool = ui.tools_grid.get_child(0)
	assert(ui.resources.get_child_count() == 24 and ui.tools_grid.get_child_count() == 6)
	bag.set_open(true)
	assert(not ui.action.visible and ui.preview.texture != null)
	bag.set_open(false)
	for id in bag.ITEMS:
		assert(Art.item(id) != null, id)
		assert(bag.add_item(id))
	assert(first.disabled and tool.disabled, "Closed bag should defer slot binding")
	bag.set_open(true)
	assert(not ui.inv_btn.visible and not journal.hud_btn.visible)
	assert(not first.disabled and not tool.disabled)
	for lang in ["fr", "en"]:
		loc.current_language = lang
		loc.language_changed.emit(lang)
		for grid in [ui.resources, ui.tools_grid]:
			for slot in grid.get_children():
				if slot.disabled: continue
				slot.mouse_entered.emit()
				var id: String = slot.get_meta("id")
				assert(ui.item_title.text == bag.get_item_name(id))
				assert(ui.details.text == bag.get_item_description(id))
				assert(ui.preview.texture == Art.item(id))
				await process_frame
				await process_frame
				assert(ui.panel.get_global_rect().end.y <= root.get_visible_rect().end.y)
				assert(ui.action.get_global_rect().end.y < ui.panel.get_global_rect().end.y)
		tool.mouse_entered.emit()
		ui.action.pressed.emit()
		assert(bag.equipped == tool.get_meta("id"))
		assert(ui.action.text == loc.t("inv.stow"))
		ui.action.pressed.emit()
		assert(bag.equipped.is_empty())
		assert(ui.action.text == loc.t("inv.equip"))
	bag.set_open(false)
	assert(ui.inv_btn.visible and journal.hud_btn.visible)
	assert(ui.resources.get_child(0) == first and ui.tools_grid.get_child(0) == tool)
	print("ASTRAL_UI_OK: persistent slots, empty bag, all icons, FR/EN details and equipment")
	quit()
