extends CanvasLayer
const Art = preload("res://scripts/astral_ui.gd")
const WARES := {"bread": 12, "chicken": 10, "trout": 7, "mushroom": 3, "blueberry": 4, "raspberry": 4, "golden_berry": 5}
var bag: Node
var balance: Label
var message: Label
var title_label: Label
var greeting_label: Label
var close_button: Button
var buttons: Array[Button] = []

func _ready() -> void:
	bag = get_node("/root/Inventory")
	layer = 46
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.03, 0.8)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 680
	Art.frame(panel, 44, 32)
	center.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	title_label = bag.ui.label(Localization.t("shop.title"), 25, bag.ui.gold)
	layout.add_child(title_label)
	balance = bag.ui.label("", 21, bag.ui.gold)
	layout.add_child(balance)
	greeting_label = bag.ui.label(Localization.t("shop.greeting"), 17, Color("e8e1cc"))
	layout.add_child(greeting_label)
	for id in WARES:
		var button: Button = bag.ui.make_button("",14,42)
		button.text = Localization.tf("shop.ware_btn", [bag.get_item_name(str(id)), int(bag.ITEMS[id].get("heal", 0)), WARES[id]])
		button.custom_minimum_size.y = 42
		button.pressed.connect(_buy.bind(str(id)))
		layout.add_child(button)
		buttons.append(button)
	message = bag.ui.label("", 16, Color("e8e1cc"))
	layout.add_child(message)
	close_button = bag.ui.make_button("",16,42)
	close_button.text = Localization.t("shop.close")
	close_button.pressed.connect(close_shop)
	layout.add_child(close_button)
	bag.changed.connect(refresh)
	Localization.language_changed.connect(_on_language_changed)
	hide()

func _exit_tree() -> void:
	if is_instance_valid(Localization) and Localization.language_changed.is_connected(_on_language_changed):
		Localization.language_changed.disconnect(_on_language_changed)

func _on_language_changed(_lang: String) -> void:
	title_label.text = Localization.t("shop.title")
	greeting_label.text = Localization.t("shop.greeting")
	close_button.text = Localization.t("shop.close")
	var idx := 0
	for id in WARES:
		buttons[idx].text = Localization.tf("shop.ware_btn", [bag.get_item_name(str(id)), int(bag.ITEMS[id].get("heal", 0)), WARES[id]])
		idx += 1
	if visible:
		message.text = Localization.t("shop.hint")
		refresh()

func open_shop() -> void:
	bag.set_open(true)
	bag.ui.set_open(false)
	message.text = Localization.t("shop.hint")
	show()
	refresh()

func close_shop() -> void:
	hide()
	bag.set_open(false)

func _process(_delta: float) -> void:
	if visible and not bag.is_open: hide()

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("interact") and not event.is_echo():
		close_shop()
		get_viewport().set_input_as_handled()

func refresh() -> void:
	if not visible: return
	balance.text = Localization.tf("shop.purse", [bag.gold])
	var index := 0
	for id in WARES:
		buttons[index].disabled = bag.gold < WARES[id]
		index += 1

func _buy(id: String) -> void:
	if not visible: return
	if bag.buy_item(id, WARES[id]):
		message.text = Localization.tf("shop.bought", [bag.get_item_name(id)])
	else:
		message.text = Localization.t("shop.cannot_buy")
	refresh()
