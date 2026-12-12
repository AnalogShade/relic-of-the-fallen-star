extends CanvasLayer
## Persistent pause overlay shared by the forest and interiors.
var is_open := false
var previous_mouse := Input.MOUSE_MODE_CAPTURED
var continue_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	var inventory_ui = get_node("/root/Inventory").ui
	var gold: Color = inventory_ui.gold
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.03, 0.65)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	panel.add_theme_stylebox_override("panel", inventory_ui.style(inventory_ui.ink, gold, 2))
	center.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	panel.add_child(layout)
	var title: Label = inventory_ui.label("PAUSE", 28, gold)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(title)
	var subtitle: Label = inventory_ui.label("NAËL   /   RELIC OF THE FALLEN STAR", 13, Color("8da79c"))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(subtitle)
	layout.add_child(HSeparator.new())
	continue_button = make_button("Continuer", inventory_ui)
	layout.add_child(continue_button)
	continue_button.pressed.connect(resume)
	var quit_button := make_button("Quitter", inventory_ui)
	layout.add_child(quit_button)
	quit_button.pressed.connect(func(): get_tree().quit())
	var hint: Label = inventory_ui.label("Échap  ·  Reprendre l’aventure", 14, Color("8da79c"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(hint)
	hide()

func make_button(text: String, inventory_ui: CanvasLayer) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 54
	button.add_theme_font_size_override("font_size", 20)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, Color("e8e1cc"))
	button.add_theme_stylebox_override("normal", inventory_ui.style(Color("202a28"), Color("45514a")))
	button.add_theme_stylebox_override("hover", inventory_ui.style(Color("35463d"), inventory_ui.gold))
	button.add_theme_stylebox_override("pressed", inventory_ui.style(Color("40594b"), inventory_ui.gold, 2))
	var focus: StyleBoxFlat = inventory_ui.style(Color.TRANSPARENT, inventory_ui.gold, 2)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	return button

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):
		get_viewport().set_input_as_handled()
		if event.is_echo(): return
		if is_open:
			resume()
		else:
			open()

func open() -> void:
	if is_open or get_tree().paused: return
	var bag := get_node("/root/Inventory")
	bag.set_open(false)
	previous_mouse = Input.mouse_mode
	is_open = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	continue_button.grab_focus()

func resume() -> void:
	if not is_open: return
	is_open = false
	hide()
	continue_button.release_focus()
	Input.mouse_mode = previous_mouse
	get_tree().paused = false
