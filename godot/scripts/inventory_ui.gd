extends CanvasLayer
const Art = preload("res://scripts/astral_ui.gd")
var balance: Label
var health_bar: ProgressBar
var preview: TextureRect
var item_title: Label
var action: Button
var current_slot: Button
var panel: PanelContainer
var shade: ColorRect
var prompt_holder: CenterContainer
var prompt_plate: PanelContainer
var prompt: Label
var toast: Label
var details: Label
var count: Label
var resources: GridContainer
var tools_grid: GridContainer
var toast_time := 0.0
var gold := Art.GOLD
var ink := Color("171e1d")
var bag: Node
var health_display: Label
var inventory_view: VBoxContainer
var character_view: VBoxContainer
var progression_view: VBoxContainer
var page_layout: VBoxContainer
var page_title: Label
var character_summary: Label
var character_button: Button
var close_button: Button
var sub_title_label: Label
var equip_title_label: Label
var equip_hint_label: Label
var footer_hint_label: Label
var inv_btn: Button
var attributes_button: Button
var back_to_bag_button: Button
var active_page := "inventory"

func style(color: Color, border: Color, width := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(5)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box

func label(text: String, size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size >= 21 or color == gold: Art.heading(result)
	return result

func _ready() -> void:
	bag = get_parent()
	layer = 40
	shade = ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.03, 0.65)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	panel.name = "Panel"
	Art.frame(panel, 46, 28)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -315
	panel.offset_bottom = 315
	page_layout = _column(panel, 8)
	var header := _row(page_layout)
	var badge := Art.picture(Art.item("bag"))
	badge.custom_minimum_size = Vector2(62, 62)
	header.add_child(badge)
	var titles := _column(header, 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_title = label(Localization.t("inv.title"), 28, gold)
	titles.add_child(page_title)
	sub_title_label = label(Localization.t("inv.subtitle"), 12, Color("b1cac4"))
	titles.add_child(sub_title_label)
	character_button = make_button(Localization.t("inv.character_btn"), 16, 42)
	character_button.custom_minimum_size.x = 238
	character_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	character_button.pressed.connect(show_character)
	header.add_child(character_button)
	close_button = make_button(Localization.t("inv.close_btn"), 15, 42)
	close_button.custom_minimum_size.x = 184
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(func(): bag.set_open(false))
	header.add_child(close_button)
	_rule(page_layout)
	inventory_view = _column(page_layout, 9)
	var columns := _row(inventory_view, 24)
	var left := _column(columns, 7)
	var equip_row := _row(left)
	equip_title_label = label(Localization.t("inv.equipment"), 17, gold)
	equip_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equip_row.add_child(equip_title_label)
	equip_hint_label = label(Localization.t("inv.equip_hint"), 13, Color("abc4c3"))
	equip_row.add_child(equip_hint_label)
	tools_grid = _grid(left, 6)
	var resource_row := _row(left)
	count = label("", 17, gold)
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resource_row.add_child(count)
	var coins := Art.picture(Art.item("coins"))
	coins.custom_minimum_size = Vector2(30, 26)
	resource_row.add_child(coins)
	balance = label("", 16, gold)
	resource_row.add_child(balance)
	resources = _grid(left, bag.CAPACITY)
	_rule(columns)
	var right := _column(columns, 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var showcase := Control.new()
	showcase.custom_minimum_size.y = 148
	showcase.draw.connect(_draw_orbit.bind(showcase))
	right.add_child(showcase)
	preview = Art.picture(null)
	showcase.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.offset_top = 14
	preview.offset_bottom = -14
	item_title = label("", 21, gold)
	item_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(item_title)
	_rule(right)
	details = label("", 15, Color("e6e1d3"))
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(details)
	action = make_button("", 16, 46)
	action.custom_minimum_size.x = 340
	action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	action.pressed.connect(func():
		if current_slot: current_slot.pressed.emit())
	right.add_child(action)
	_rule(inventory_view)
	var footer := _row(inventory_view)
	health_display = label("", 14, Art.MINT)
	footer.add_child(health_display)
	health_bar = ProgressBar.new()
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(118, 9)
	health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for part in ["background", "fill"]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = Color("323636") if part == "background" else Color("52c6ae")
		health_bar.add_theme_stylebox_override(part, bar)
	footer.add_child(health_bar)
	footer_hint_label = label(Localization.t("inv.footer_hint"), 12, Color("afc4c0"))
	footer_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	footer.add_child(footer_hint_label)
	prompt_holder = CenterContainer.new()
	prompt_holder.name = "InteractionPromptHolder"
	prompt_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt_holder)
	prompt_holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt_holder.offset_top = -138
	prompt_holder.offset_bottom = -92

	prompt_plate = PanelContainer.new()
	prompt_plate.name = "InteractionPromptPlate"
	prompt_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_plate.custom_minimum_size = Vector2(240, 42)
	Art.hud_banner(prompt_plate, 44, 7)
	prompt_plate.visible = false
	prompt_holder.add_child(prompt_plate)

	prompt = Label.new()
	prompt.name = "InteractionPromptLabel"
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Art.hud_text(prompt, 17, Color("fff1ce"), 4)
	prompt_plate.add_child(prompt)

	toast = label("", 19, gold)
	toast.add_theme_constant_override("outline_size", 4)
	toast.add_theme_color_override("font_outline_color", Color("060911d8"))
	add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.offset_left = -350
	toast.offset_right = 350
	toast.offset_top = 65
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inv_btn = Button.new()
	inv_btn.text = Localization.t("inv.hud_btn")
	inv_btn.focus_mode = Control.FOCUS_NONE
	Art.button(inv_btn, 14, 32, 120)
	add_child(inv_btn)
	inv_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	inv_btn.offset_left = -185
	inv_btn.offset_top = -105
	inv_btn.offset_right = -35
	inv_btn.offset_bottom = -73
	inv_btn.pressed.connect(func():
		if not get_node("/root/CabinTravel").busy:
			bag.set_open(not bag.is_open))
	bag.changed.connect(_bag_changed)
	Localization.language_changed.connect(_on_language_changed)
	Bindings.prompts_changed.connect(_on_language_changed.bind(""))
	set_open(false)

func _row(parent: Control, gap := 12) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	return column

func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color("aa854980")
	line.custom_minimum_size = Vector2.ONE
	parent.add_child(line)

func _draw_orbit(view: Control) -> void:
	var center := view.size / 2
	for radius in [65, 70]:
		view.draw_arc(center, radius, 0, TAU, 96, Color("bf94596b"), 1.0, true)
	for i in 12:
		var pos := center + Vector2.from_angle(i * TAU / 12) * 70
		view.draw_circle(pos, 2.5 if i % 3 == 0 else 1.5, gold)
	for side in [-1, 1]:
		view.draw_line(center + Vector2(75 * side,0), center + Vector2(145 * side,0), Color("be945764"))
		view.draw_circle(center + Vector2(150 * side,0), 2, Art.MINT)

func _grid(parent: Control, cells: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	for i in cells:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(72, 72)
		btn.focus_mode = Control.FOCUS_ALL
		btn.add_theme_stylebox_override("disabled", Art.plate(Art.SLOT, Color("766d62")))
		btn.add_theme_stylebox_override("hover", Art.plate(Art.SLOT, Color(1.6,1.45,1.2)))
		btn.add_theme_stylebox_override("pressed", Art.plate(Art.SLOT))
		grid.add_child(btn)
		# Draw the sheet in a single layer, then all stack counts above it.
		var icon := Art.picture(null)
		icon.z_index = 1
		btn.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 7
		icon.offset_top = 5
		icon.offset_right = -7
		icon.offset_bottom = -8
		var number := label("", 14, Color.WHITE)
		number.z_index = 2
		number.add_theme_color_override("font_outline_color", Color.BLACK)
		number.add_theme_constant_override("outline_size", 5)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		btn.add_child(number)
		number.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		number.offset_left = -65
		number.offset_top = -24
		number.offset_right = -7
		number.offset_bottom = -4
		var marker := ReferenceRect.new()
		marker.z_index = 1
		marker.editor_only = false
		marker.border_color = Color("ffe1a8")
		marker.border_width = 2.0
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(marker)
		marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		marker.hide()
		btn.set_meta("id", "")
		btn.mouse_entered.connect(_inspect.bind(btn))
		btn.focus_entered.connect(_inspect.bind(btn))
		btn.pressed.connect(_activate.bind(btn))
	return grid

func _update_slot(btn: Button, id: String, quantity := 0) -> void:
	var equipped: bool = not id.is_empty() and id == bag.equipped
	var state := [id, quantity, equipped, Localization.get_language()]
	if btn.get_meta("binding", []) == state: return
	btn.set_meta("binding", state)
	btn.set_meta("id", id)
	btn.disabled = id.is_empty()
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if btn.disabled else Control.CURSOR_POINTING_HAND
	btn.get_child(0).texture = null if btn.disabled else Art.item(id)
	var number := btn.get_child(1) as Label
	number.text = (str(quantity) if quantity else "")
	if equipped: number.text = "✓ " + number.text
	number.visible = not number.text.is_empty()
	number.add_theme_color_override("font_color", Art.MINT if equipped else Color.WHITE)
	btn.add_theme_stylebox_override("normal", Art.plate(Art.SLOT, Color(0.6,1.6,2.2) if equipped else Color.WHITE))
	btn.accessibility_name = "" if btn.disabled else bag.get_item_name(id)

func _activate(btn: Button) -> void:
	if btn.disabled: return
	var id: String = btn.get_meta("id")
	_inspect(btn)
	var data: Dictionary = bag.ITEMS[id]
	if data.equipment or data.get("equippable", false):
		bag.toggle_equipment(id)
	elif data.get("usable", false):
		bag.use_item(id)
	elif data.get("consumable", false):
		bag.consume_slot(btn.get_index())

func _inspect(btn: Button) -> void:
	if btn and btn.disabled: return
	if current_slot and current_slot != btn: current_slot.get_child(2).hide()
	current_slot = btn
	if btn: btn.get_child(2).show()
	if not btn:
		preview.texture = Art.sprite(Art.COMPASS)
		item_title.text = Localization.t("inv.title")
		details.text = Localization.t("inv.hover_hint")
		action.hide()
		return
	var id: String = btn.get_meta("id")
	var data: Dictionary = bag.ITEMS[id]
	preview.texture = Art.item(id)
	item_title.text = bag.get_item_name(id)
	details.text = bag.get_item_description(id)
	action.show()
	action.disabled = false
	if data.equipment or data.get("equippable", false):
		action.text = Localization.t("inv.stow" if bag.equipped == id else "inv.equip")
	elif data.get("consumable", false):
		action.text = Localization.tf("inv.eat", [int(data.heal)])
		action.disabled = health_bar.value >= health_bar.max_value
	else:
		action.text = Localization.t("inv.quest_item" if data.get("quest_item", false) else "inv.ingredient")
		action.disabled = true

func _on_language_changed(_lang: String) -> void:
	character_button.text = Localization.t("inv.character_btn")
	close_button.text = Localization.t("inv.close_btn")
	sub_title_label.text = Localization.t("inv.subtitle")
	equip_title_label.text = Localization.t("inv.equipment")
	equip_hint_label.text = Localization.t("inv.equip_hint")
	footer_hint_label.text = Localization.t("inv.footer_hint")
	inv_btn.text = Localization.t("inv.hud_btn")
	if attributes_button:
		attributes_button.text = Localization.t("inv.attributes_btn")
	if back_to_bag_button:
		back_to_bag_button.text = Localization.t("inv.back_to_bag")
	if active_page == "character":
		page_title.text = Localization.t("inv.page_character")
		if character_summary:
			character_summary.text = Localization.tf("inv.character_summary", [Progression.level, Progression.experience, Progression.experience_required(), Progression.points])
	elif active_page == "attributes":
		page_title.text = Localization.t("inv.page_attributes")
	else:
		page_title.text = Localization.t("inv.title")
	refresh()

func _bag_changed() -> void:
	if panel.visible and inventory_view.visible: refresh()

func refresh() -> void:
	# Slots are persistent. Rebind their contents without rebuilding the scene tree.
	for i in bag.CAPACITY:
		if i < bag.stacks.size():
			_update_slot(resources.get_child(i), bag.stacks[i].id, bag.stacks[i].quantity)
		else:
			_update_slot(resources.get_child(i), "")
	for i in 6:
		_update_slot(tools_grid.get_child(i), bag.equipment[i] if i < bag.equipment.size() else "")
	count.text = "%s    %d / %d" % [Localization.t("inv.resources").to_upper(), bag.stacks.size(), bag.CAPACITY]
	balance.text = str(bag.gold)
	var player = get_tree().get_first_node_in_group("player")
	var hp := int(player.health) if player else 100
	var limit := int(player.max_health) if player else 100
	health_bar.max_value = limit
	health_bar.value = hp
	health_display.text = Localization.tf("inv.health", [hp, limit])
	health_display.add_theme_color_override("font_color", Color("fa8772") if hp < limit * 0.3 else Art.MINT)
	if not current_slot or current_slot.disabled:
		if current_slot: current_slot.get_child(2).hide()
		current_slot = null
		if not bag.equipment.is_empty():
			current_slot = tools_grid.get_child(0)
		elif not bag.stacks.is_empty():
			current_slot = resources.get_child(0)
	_inspect(current_slot)

func set_open(value: bool) -> void:
	inv_btn.visible = not value
	panel.visible = value
	shade.visible = value
	show_inventory()
	if value:
		prompt.text = ""
		prompt_plate.visible = false

func set_prompt(text: String) -> void:
	prompt.text = text
	prompt_plate.visible = not text.is_empty() and not bag.is_open

func notify(text: String) -> void:
	toast.text = text
	toast_time = 3.0
	set_process(true)

func _process(delta: float) -> void:
	toast_time = maxf(0.0, toast_time - delta)
	toast.visible = toast_time > 0.0 and not bag.is_open
	if toast_time <= 0.0: set_process(false)

func make_button(text: String, font_size := 19, height := 50) -> Button:
	var button := Button.new()
	button.text = text
	Art.button(button, font_size, height)
	return button

func show_inventory() -> void:
	active_page = "inventory"
	character_button.show()
	if panel.visible: refresh()
	inventory_view.show()
	if character_view: character_view.hide()
	if progression_view: progression_view.hide()
	page_title.text = Localization.t("inv.title")
	if panel.visible:
		(current_slot if current_slot else character_button).grab_focus()

func show_character() -> void:
	if not bag.is_open: return
	active_page = "character"
	character_button.hide()
	if not character_view:
		character_view = VBoxContainer.new()
		character_view.add_theme_constant_override("separation", 18)
		page_layout.add_child(character_view)
		character_summary = label("", 22, gold)
		var crest := Art.picture(Art.sprite(Art.CREST))
		crest.custom_minimum_size.y = 120
		character_view.add_child(crest)
		character_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		character_view.add_child(character_summary)
		attributes_button = make_button(Localization.t("inv.attributes_btn"))
		attributes_button.name = "AttributesButton"
		attributes_button.custom_minimum_size.x = 400
		attributes_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		character_view.add_child(attributes_button)
		attributes_button.pressed.connect(show_attributes)
		back_to_bag_button = make_button(Localization.t("inv.back_to_bag"))
		back_to_bag_button.custom_minimum_size.x = 400
		back_to_bag_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		character_view.add_child(back_to_bag_button)
		back_to_bag_button.pressed.connect(show_inventory)
	inventory_view.hide()
	if progression_view: progression_view.hide()
	page_title.text = Localization.t("inv.page_character")
	character_summary.text = Localization.tf("inv.character_summary", [Progression.level, Progression.experience, Progression.experience_required(), Progression.points])
	character_view.show()
	character_view.get_node("AttributesButton").grab_focus()

func show_attributes() -> void:
	if not bag.is_open: return
	active_page = "attributes"
	character_button.hide()
	if not progression_view:
		progression_view = preload("res://scripts/progression_panel.gd").new()
		page_layout.add_child(progression_view)
		progression_view.back_requested.connect(show_character)
	inventory_view.hide()
	if character_view: character_view.hide()
	page_title.text = Localization.t("inv.page_attributes")
	progression_view.show()
	if Progression.points > 0:
		progression_view.buttons.strength.grab_focus()
	else:
		progression_view.back_button.grab_focus()
