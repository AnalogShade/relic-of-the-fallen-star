extends CanvasLayer
## Astral UI Market Stall Menu for Merrick at the Castle Lower Town.
## Matches the forged-gold & teal-obsidian visual language of InventoryUI and DialogueManager.

const Art = preload("res://scripts/astral_ui.gd")
const BreadSupply = preload("res://scripts/market_bread_supply.gd")

const WARES := {
	"bread": 12,
	"chicken": 10,
	"trout": 7,
	"mushroom": 3,
	"blueberry": 4,
	"raspberry": 4,
	"golden_berry": 5
}
const WARE_ORDER: Array[String] = [
	"bread", "chicken", "trout", "mushroom", "blueberry", "raspberry", "golden_berry"
]

const PARCHMENT := Color("e8e1cc")
const SUB_TEAL := Color("b1cac4")
const AMBER := Color("ffbe76")
const AMBER_SOFT := Color("f5cc98")
const ALERT_CORAL := Color("fa8772")

var merchant: Node
var bag: Node

var panel: PanelContainer
var title_label: Label
var greeting_label: Label
var balance_label: Label
var close_button: Button
var wares_header_label: Label
var supply_badge: Label
var footer_hint_label: Label
var message: Label

# Right-hand Astral Orbit Showcase
var showcase_orbit: Control
var preview_icon: TextureRect
var item_title_label: Label
var stats_heal_label: Label
var stats_sep_label: Label
var stats_owned_label: Label
var details_label: Label
var action_button: Button

var buttons: Array[Button] = []
var ware_cards := {} # id -> Dictionary of child controls
var selected_id := "bread"

func _ready() -> void:
	bag = get_node("/root/Inventory")
	layer = 46

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.03, 0.72)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	panel = PanelContainer.new()
	panel.name = "MerchantShopPanel"
	Art.frame(panel, 44, 28)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -490
	panel.offset_right = 490
	panel.offset_top = -310
	panel.offset_bottom = 310

	var root_col := _column(panel, 8)

	# --- Header ---
	var header := _row(root_col, 14)
	header.alignment = BoxContainer.ALIGNMENT_CENTER

	var emblem := Art.picture(Art.sprite(Art.COMPASS))
	emblem.custom_minimum_size = Vector2(54, 54)
	header.add_child(emblem)

	var titles := _column(header, 2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label = _heading_label(Localization.t("shop.title"), 25)
	titles.add_child(title_label)
	greeting_label = _body_label(Localization.t("shop.greeting"), 13, SUB_TEAL)
	greeting_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(greeting_label)

	var purse_plate := PanelContainer.new()
	purse_plate.add_theme_stylebox_override("panel", _pill_style(Color("0e151be6"), Color("aa8549b0"), 14, 7))
	purse_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(purse_plate)
	var purse_row := _row(purse_plate, 8)
	purse_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var purse_coins := Art.picture(Art.item("coins"))
	purse_coins.custom_minimum_size = Vector2(28, 24)
	purse_row.add_child(purse_coins)
	balance_label = _heading_label("0", 17)
	purse_row.add_child(balance_label)

	close_button = Button.new()
	close_button.text = Localization.t("shop.close")
	close_button.focus_mode = Control.FOCUS_ALL
	Art.button(close_button, 15, 42, 186)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(close_shop)
	header.add_child(close_button)

	_rule(root_col)

	# --- Two-Column Body ---
	var body := _row(root_col, 22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# Left Column: Wares List
	var left := _column(body, 7)
	left.custom_minimum_size.x = 516
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var wares_hdr := _row(left, 10)
	wares_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	wares_header_label = _heading_label(Localization.t("shop.wares_header"), 16)
	wares_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wares_hdr.add_child(wares_header_label)

	supply_badge = Label.new()
	supply_badge.add_theme_font_override("font", Art.FONT)
	supply_badge.add_theme_font_size_override("font_size", 11)
	supply_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	supply_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wares_hdr.add_child(supply_badge)

	var list_box := _column(left, 6)
	list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for id in WARE_ORDER:
		var card := _build_ware_card(id)
		list_box.add_child(card)
		buttons.append(card)

	_rule(body)

	# Right Column: Astral Item Showcase (mirrors InventoryUI)
	var right := _column(body, 7)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL

	showcase_orbit = Control.new()
	showcase_orbit.custom_minimum_size.y = 144
	showcase_orbit.draw.connect(_draw_orbit)
	right.add_child(showcase_orbit)

	preview_icon = Art.picture(null)
	showcase_orbit.add_child(preview_icon)
	preview_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_icon.offset_top = 18
	preview_icon.offset_bottom = -18

	item_title_label = _heading_label("", 20)
	item_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(item_title_label)

	var stats_row := _row(right, 8)
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_heal_label = _body_label("", 13, Art.MINT)
	stats_heal_label.add_theme_font_override("font", Art.FONT)
	stats_row.add_child(stats_heal_label)
	stats_sep_label = _body_label("·", 13, Color("8a7c5e"))
	stats_row.add_child(stats_sep_label)
	stats_owned_label = _body_label("", 13, SUB_TEAL)
	stats_row.add_child(stats_owned_label)

	_rule(right)

	details_label = _body_label("", 14, PARCHMENT)
	details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	details_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(details_label)

	action_button = Button.new()
	action_button.focus_mode = Control.FOCUS_ALL
	Art.button(action_button, 14, 46, 336)
	action_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	action_button.pressed.connect(_activate_selected)
	right.add_child(action_button)

	_rule(root_col)

	# --- Footer ---
	var footer := _row(root_col, 14)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	message = _body_label("", 14, PARCHMENT)
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(message)

	footer_hint_label = _body_label(Localization.t("shop.footer_controls"), 12, Color("afc4c0"))
	footer_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	footer.add_child(footer_hint_label)

	bag.changed.connect(refresh)
	Localization.language_changed.connect(_on_language_changed)
	Bindings.prompts_changed.connect(_on_language_changed.bind(""))
	var qm := get_node_or_null("/root/QuestManager")
	if qm and not qm.quest_completed.is_connected(_on_quest_completed):
		qm.quest_completed.connect(_on_quest_completed)
	hide()

func _exit_tree() -> void:
	if is_instance_valid(bag) and bag.changed.is_connected(refresh):
		bag.changed.disconnect(refresh)
	if is_instance_valid(Localization) and Localization.language_changed.is_connected(_on_language_changed):
		Localization.language_changed.disconnect(_on_language_changed)
	var qm := get_node_or_null("/root/QuestManager")
	if qm and qm.quest_completed.is_connected(_on_quest_completed):
		qm.quest_completed.disconnect(_on_quest_completed)

func _build_ware_card(id: String) -> Button:
	var btn := Button.new()
	btn.name = "Ware_" + id
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(0, 50)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.set_meta("id", id)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	btn.add_child(margin)

	var row := _row(margin, 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER

	var slot_box := PanelContainer.new()
	slot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_box.custom_minimum_size = Vector2(42, 42)
	slot_box.add_theme_stylebox_override("panel", Art.plate(Art.SLOT))
	row.add_child(slot_box)

	var slot_pad := MarginContainer.new()
	slot_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_pad.add_theme_constant_override("margin_left", 5)
	slot_pad.add_theme_constant_override("margin_right", 5)
	slot_pad.add_theme_constant_override("margin_top", 5)
	slot_pad.add_theme_constant_override("margin_bottom", 5)
	slot_box.add_child(slot_pad)

	var icon := Art.picture(Art.item(id))
	slot_pad.add_child(icon)

	var text_col := _column(row, 1)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var name_lbl := Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_override("font", Art.FONT)
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", Color("ffefd0"))
	text_col.add_child(name_lbl)

	var sub_lbl := _body_label("", 12, Art.MINT)
	text_col.add_child(sub_lbl)

	var price_row := _row(row, 5)
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.alignment = BoxContainer.ALIGNMENT_CENTER

	var coin_icon := Art.picture(Art.item("coins"))
	coin_icon.custom_minimum_size = Vector2(20, 18)
	price_row.add_child(coin_icon)

	var price_lbl := Label.new()
	price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_lbl.add_theme_font_override("font", Art.FONT)
	price_lbl.add_theme_font_size_override("font_size", 15)
	price_lbl.add_theme_color_override("font_color", Art.GOLD)
	price_row.add_child(price_lbl)

	var shortage_tag := Label.new()
	shortage_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shortage_tag.add_theme_font_override("font", Art.FONT)
	shortage_tag.add_theme_font_size_override("font_size", 11)
	shortage_tag.add_theme_color_override("font_color", AMBER)
	shortage_tag.add_theme_stylebox_override("normal", _pill_style(Color("2b190ee6"), Color("cf873fcc"), 10, 4))
	shortage_tag.visible = false
	row.add_child(shortage_tag)

	var marker := ReferenceRect.new()
	marker.editor_only = false
	marker.border_color = Color("ffe1a8")
	marker.border_width = 1.8
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marker.hide()
	btn.add_child(marker)

	ware_cards[id] = {
		"button": btn,
		"slot_box": slot_box,
		"icon": icon,
		"name_lbl": name_lbl,
		"sub_lbl": sub_lbl,
		"price_row": price_row,
		"price_lbl": price_lbl,
		"shortage_tag": shortage_tag,
		"marker": marker,
	}

	btn.mouse_entered.connect(_inspect.bind(id))
	btn.focus_entered.connect(_inspect.bind(id))
	btn.pressed.connect(_on_ware_pressed.bind(id))
	return btn

func _row(parent: Control, gap := 12) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

func _column(parent: Control, gap: int) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", gap)
	parent.add_child(col)
	return col

func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color("aa854980")
	line.custom_minimum_size = Vector2.ONE
	parent.add_child(line)

func _heading_label(text: String, size_px: int) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", size_px)
	Art.heading(lbl)
	return lbl

func _body_label(text: String, size_px: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", color)
	return lbl

func _pill_style(bg: Color, border: Color, pad_x := 10, pad_y := 4) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box

func _card_style(bg: Color, border: Color, border_w := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(5)
	return box

func _draw_orbit() -> void:
	var view := showcase_orbit
	var center := view.size / 2.0
	var unavailable := is_bread_unavailable(selected_id)
	var ring_col := Color("d4884478") if unavailable else Color("bf94596b")
	var dot_col := AMBER if unavailable else Art.GOLD
	var gem_col := AMBER if unavailable else Art.MINT
	for radius in [57.0, 62.0]:
		view.draw_arc(center, radius, 0.0, TAU, 96, ring_col, 1.0, true)
	for i in 12:
		var pos := center + Vector2.from_angle(i * TAU / 12.0) * 62.0
		view.draw_circle(pos, 2.4 if i % 3 == 0 else 1.4, dot_col)
	for side in [-1.0, 1.0]:
		view.draw_line(center + Vector2(68.0 * side, 0.0), center + Vector2(126.0 * side, 0.0), ring_col)
		view.draw_circle(center + Vector2(131.0 * side, 0.0), 2.0, gem_col)

func is_bread_unavailable(id: String) -> bool:
	return id == "bread" and not BreadSupply.is_bread_supplied()

func _on_quest_completed(_quest_id: String) -> void:
	if visible:
		refresh()

func _on_language_changed(_lang: String) -> void:
	title_label.text = Localization.t("shop.title")
	wares_header_label.text = Localization.t("shop.wares_header")
	close_button.text = Localization.t("shop.close")
	footer_hint_label.text = Localization.t("shop.footer_controls")
	if visible:
		_set_default_footer_message()
		refresh()

func _set_default_footer_message() -> void:
	if not BreadSupply.is_bread_supplied():
		message.text = Localization.t("shop.hint_shortage")
		message.add_theme_color_override("font_color", AMBER_SOFT)
	else:
		message.text = Localization.t("shop.hint")
		message.add_theme_color_override("font_color", PARCHMENT)

func open_shop() -> void:
	bag.set_open(true)
	bag.ui.set_open(false)
	selected_id = "bread"
	_set_default_footer_message()
	show()
	refresh()
	ware_cards[selected_id].button.grab_focus()

func close_shop() -> void:
	hide()
	bag.set_open(false)

func _process(_delta: float) -> void:
	if visible and not bag.is_open:
		hide()

func _input(event: InputEvent) -> void:
	if visible and Bindings.pressed(event, "interact") and not Bindings.is_navigation(event):
		close_shop()
		get_viewport().set_input_as_handled()

func _inspect(id: String) -> void:
	if not WARES.has(id):
		return
	selected_id = id
	_refresh_selection_markers()
	_refresh_showcase()

func _refresh_selection_markers() -> void:
	for id in WARE_ORDER:
		var card: Dictionary = ware_cards[id]
		var marker: ReferenceRect = card.marker
		marker.visible = (id == selected_id)
		marker.border_color = AMBER if is_bread_unavailable(id) else Color("ffe1a8")

func _refresh_showcase() -> void:
	if not WARES.has(selected_id):
		return
	var unavailable := is_bread_unavailable(selected_id)
	var price: int = WARES[selected_id]
	var heal := int(bag.ITEMS[selected_id].get("heal", 0))
	var owned: int = bag.get_item_count(selected_id)

	preview_icon.texture = Art.item(selected_id)
	preview_icon.modulate = Color(0.66, 0.58, 0.50, 0.85) if unavailable else Color.WHITE
	showcase_orbit.queue_redraw()

	item_title_label.text = bag.get_item_name(selected_id)
	item_title_label.add_theme_color_override("font_color", AMBER if unavailable else Art.GOLD)

	stats_heal_label.text = Localization.tf("shop.heal_tag", [heal])
	stats_heal_label.add_theme_color_override("font_color", AMBER_SOFT if unavailable else Art.MINT)
	stats_owned_label.text = Localization.tf("shop.in_bag", [owned])

	if unavailable:
		details_label.text = Localization.t("shop.bread_shortage_card_desc")
		details_label.add_theme_color_override("font_color", AMBER_SOFT)
		action_button.text = Localization.t("shop.ask_bread_btn")
		action_button.disabled = false
	else:
		details_label.text = bag.get_item_description(selected_id)
		details_label.add_theme_color_override("font_color", PARCHMENT)
		action_button.text = Localization.tf("shop.buy_btn", [price])
		action_button.disabled = bag.gold < price

func refresh() -> void:
	if not visible:
		return
	var bread_supplied := BreadSupply.is_bread_supplied()
	title_label.text = Localization.t("shop.title")
	wares_header_label.text = Localization.t("shop.wares_header")
	close_button.text = Localization.t("shop.close")
	footer_hint_label.text = Localization.t("shop.footer_controls")
	balance_label.text = Localization.tf("shop.purse_short", [bag.gold])

	if not bread_supplied:
		greeting_label.text = Localization.t("shop.greeting_shortage")
		greeting_label.add_theme_color_override("font_color", AMBER_SOFT)
		supply_badge.text = Localization.t("shop.status_shortage")
		supply_badge.add_theme_color_override("font_color", AMBER)
		supply_badge.add_theme_stylebox_override("normal", _pill_style(Color("28180de6"), Color("cf873fcc"), 10, 4))
	else:
		greeting_label.text = Localization.t("shop.greeting_restored") if BreadSupply.has_heard_shortage() else Localization.t("shop.greeting")
		greeting_label.add_theme_color_override("font_color", Art.MINT if BreadSupply.has_heard_shortage() else SUB_TEAL)
		supply_badge.text = Localization.t("shop.status_stocked")
		supply_badge.add_theme_color_override("font_color", Art.MINT)
		supply_badge.add_theme_stylebox_override("normal", _pill_style(Color("0e2324e6"), Color("5dc6b5b0"), 10, 4))

	for id in WARE_ORDER:
		var card: Dictionary = ware_cards[id]
		var btn: Button = card.button
		var icon: TextureRect = card.icon
		var name_lbl: Label = card.name_lbl
		var sub_lbl: Label = card.sub_lbl
		var price_row: HBoxContainer = card.price_row
		var price_lbl: Label = card.price_lbl
		var shortage_tag: Label = card.shortage_tag

		var price: int = WARES[id]
		var heal := int(bag.ITEMS[id].get("heal", 0))
		var unavailable := is_bread_unavailable(id)
		var affordable: bool = bag.gold >= price

		name_lbl.text = bag.get_item_name(id)
		if unavailable:
			btn.disabled = false
			btn.add_theme_stylebox_override("normal", _card_style(Color("201610e0"), Color("b6783acc")))
			btn.add_theme_stylebox_override("hover", _card_style(Color("2f1e14ec"), Color("f0b467")))
			btn.add_theme_stylebox_override("pressed", _card_style(Color("261810f0"), Color("ffd28a")))
			icon.modulate = Color(0.62, 0.54, 0.46, 0.85)
			name_lbl.add_theme_color_override("font_color", AMBER_SOFT)
			sub_lbl.text = Localization.t("shop.out_of_stock_sub")
			sub_lbl.add_theme_color_override("font_color", AMBER)
			price_row.visible = false
			shortage_tag.text = Localization.t("shop.out_of_stock_tag")
			shortage_tag.visible = true
		else:
			btn.disabled = false
			var normal_bg := Color("10181ed9") if affordable else Color("0d1217b8")
			var normal_border := Color("765f39a8") if affordable else Color("4a453b88")
			btn.add_theme_stylebox_override("normal", _card_style(normal_bg, normal_border))
			btn.add_theme_stylebox_override("hover", _card_style(Color("172b2ee8"), Color("e8c47a")))
			btn.add_theme_stylebox_override("pressed", _card_style(Color("122225f0"), Color("87f5e2")))
			icon.modulate = Color.WHITE if affordable else Color(0.72, 0.72, 0.72, 0.9)
			name_lbl.add_theme_color_override("font_color", Color("ffefd0") if affordable else Color("aba495"))
			sub_lbl.text = Localization.tf("shop.heal_tag", [heal])
			sub_lbl.add_theme_color_override("font_color", Art.MINT if affordable else Color("779992"))
			price_row.visible = true
			price_lbl.text = str(price)
			price_lbl.add_theme_color_override("font_color", Art.GOLD if affordable else ALERT_CORAL)
			shortage_tag.visible = false

	_refresh_selection_markers()
	_refresh_showcase()

func _on_ware_pressed(id: String) -> void:
	if not visible:
		return
	_inspect(id)
	_activate_item(id)

func _activate_selected() -> void:
	if not visible:
		return
	_activate_item(selected_id)

func _activate_item(id: String) -> void:
	if is_bread_unavailable(id):
		if is_instance_valid(merchant) and merchant.has_method("explain_bread_shortage"):
			merchant.explain_bread_shortage()
		return
	_buy(id)

func _buy(id: String) -> void:
	if not visible or is_bread_unavailable(id):
		return
	if bag.buy_item(id, WARES[id]):
		message.text = Localization.tf("shop.bought", [bag.get_item_name(id)])
		message.add_theme_color_override("font_color", Art.MINT)
	else:
		message.text = Localization.t("shop.cannot_buy")
		message.add_theme_color_override("font_color", ALERT_CORAL)
	refresh()
