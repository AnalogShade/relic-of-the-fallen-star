extends VBoxContainer
signal back_requested

var heading: Label
var hint_label: Label
var back_button: Button
var rows := {}
var buttons := {}

func _ready() -> void:
	var ui = get_node("/root/Inventory").ui
	add_theme_constant_override("separation", 12)
	heading = ui.label("", 22, ui.gold)
	add_child(heading)
	hint_label = ui.label(Localization.t("prog.panel_hint"), 14, Color("8da79c"))
	add_child(hint_label)
	for key in Progression.ATTRIBUTES:
		var row := HBoxContainer.new()
		add_child(row)
		var label: Label = ui.label("", 16, Color("e8e1cc"))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		rows[key] = label
		var button: Button = ui.make_button("+1", 18, 48)
		button.custom_minimum_size.x = 156
		button.accessibility_name = Localization.tf("prog.increase_attr", [Localization.t("prog.attr." + key)])
		button.pressed.connect(func(): Progression.spend_point(key))
		row.add_child(button)
		buttons[key] = button
	back_button = ui.make_button(Localization.t("prog.back_character"))
	back_button.custom_minimum_size.x = 450
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(back_button)
	back_button.pressed.connect(func(): back_requested.emit())
	Progression.changed.connect(refresh)
	Localization.language_changed.connect(_on_language_changed)
	refresh()

func _exit_tree() -> void:
	if is_instance_valid(Localization) and Localization.language_changed.is_connected(_on_language_changed):
		Localization.language_changed.disconnect(_on_language_changed)

func _on_language_changed(_lang: String) -> void:
	hint_label.text = Localization.t("prog.panel_hint")
	back_button.text = Localization.t("prog.back_character")
	for key in Progression.ATTRIBUTES:
		if buttons.has(key):
			buttons[key].accessibility_name = Localization.tf("prog.increase_attr", [Localization.t("prog.attr." + key)])
	refresh()

func refresh() -> void:
	var avail := Localization.t("prog.avail_one") if Progression.points == 1 else Localization.t("prog.avail_many")
	heading.text = Localization.tf("prog.heading", [Progression.level, Progression.points, avail])
	rows.strength.text = Localization.tf("prog.row.strength", [Progression.attributes.strength, Progression.attributes.strength * 5])
	rows.vitality.text = Localization.tf("prog.row.vitality", [Progression.attributes.vitality, int(Progression.maximum_health())])
	rows.speed.text = Localization.tf("prog.row.speed", [Progression.attributes.speed, (Progression.movement_multiplier() - 1.0) * 100.0])
	rows.magic.text = Localization.tf("prog.row.magic", [Progression.attributes.magic, Progression.attributes.magic * 5])
	for button in buttons.values(): button.disabled = Progression.points <= 0
