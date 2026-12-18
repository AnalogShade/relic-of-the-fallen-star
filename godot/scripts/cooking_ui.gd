extends CanvasLayer
const Art = preload("res://scripts/astral_ui.gd")
var bag: Node
var cauldron: Node3D
var recipes: VBoxContainer
var status: Label
var title_label: Label
var close_btn: Button

func _ready() -> void:
	bag = get_parent()
	layer = 45
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.03, 0.75)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 640
	Art.frame(panel, 44, 32)
	center.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	panel.add_child(layout)
	title_label = bag.ui.label(Localization.t("cook.title"), 28, bag.ui.gold)
	layout.add_child(title_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600, 340)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	recipes = VBoxContainer.new()
	recipes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipes.add_theme_constant_override("separation", 12)
	scroll.add_child(recipes)
	status = bag.ui.label("", 16, Color("e8e1cc"))
	layout.add_child(status)
	close_btn = bag.ui.make_button("",16,42)
	close_btn.text = Localization.t("cook.close")
	close_btn.custom_minimum_size.y = 42
	close_btn.pressed.connect(func(): bag.set_open(false))
	layout.add_child(close_btn)
	bag.changed.connect(refresh)
	Localization.language_changed.connect(_on_language_changed)
	hide()

func _on_language_changed(_lang: String) -> void:
	title_label.text = Localization.t("cook.title")
	close_btn.text = Localization.t("cook.close")
	refresh()

func open_menu(source: Node3D) -> void:
	cauldron = source
	status.text = ""
	show()
	refresh()

func refresh() -> void:
	if not visible: return
	close_btn.text = Localization.t("cook.close")
	close_btn.grab_focus()
	for child in recipes.get_children():
		recipes.remove_child(child)
		child.queue_free()
	for recipe_id in bag.RECIPES:
		if not bag.recipe_discovered(str(recipe_id)): continue
		var recipe: Dictionary = bag.RECIPES[recipe_id]
		recipes.add_child(bag.ui.label(bag.get_recipe_name(str(recipe_id)), 22, bag.ui.gold))
		var description: String = bag.get_recipe_description(str(recipe_id))
		var text: Label = bag.ui.label(description, 16, Color("e8e1cc"))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		recipes.add_child(text)
		for idx in range(recipe.ingredients.size()):
			var ingredient: Dictionary = recipe.ingredients[idx]
			var have: int = bag.get_any_item_count(ingredient.ids) if ingredient.type == "any" else bag.get_item_count(ingredient.id)
			var needed: int = int(ingredient.quantity)
			var color := Color("90c79a") if have >= needed else Color("eea08a")
			var missing_tag := Localization.t("cook.missing_tag") if have < needed else ""
			recipes.add_child(bag.ui.label(Localization.tf("cook.ingredient_line", [bag.get_ingredient_label(str(recipe_id), idx), needed, have, missing_tag]), 17, color))
		var cook: Button = bag.ui.make_button("",16,46)
		cook.text = bag.get_recipe_verb(str(recipe_id)) if bag.can_craft(recipe_id) else Localization.t("cook.missing_btn")
		cook.disabled = not bag.can_craft(recipe_id)
		cook.custom_minimum_size.y = 46
		cook.pressed.connect(_cook.bind(str(recipe_id)))
		recipes.add_child(cook)
		if not cook.disabled and close_btn.has_focus(): cook.grab_focus()

func _cook(recipe_id: String) -> void:
	if not is_instance_valid(cauldron) or not cauldron.can_interact():
		bag.set_open(false)
		return
	if bag.craft_recipe(recipe_id):
		status.text = Localization.tf("cook.added", [bag.get_item_name(bag.RECIPES[recipe_id].result_id)])
	else:
		status.text = Localization.t("cook.failed")
	refresh()
