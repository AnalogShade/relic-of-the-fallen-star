extends CenterContainer
## A single-page inscription or confirmation, using the inventory's shared atlas.
const Art = preload("res://scripts/astral_ui.gd")

var frame := PanelContainer.new()
var caption: Label
var heading := Label.new()
var narration: Label
var message := Label.new()
var primary := Button.new()
var cancel: Button

func _init(warning := false) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Art.frame(frame, 60, 35)
	frame.custom_minimum_size.x = 742 if warning else 670
	add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)
	var crest := Art.picture(Art.sprite(Art.CREST))
	crest.custom_minimum_size.y = 84
	column.add_child(crest)
	if warning:
		caption = Label.new()
		_add_line(column, caption, 15, Art.GOLD)
		caption.add_theme_font_override("font", Art.FONT)
	_add_line(column, heading, 34 if warning else 26, Art.GOLD)
	Art.heading(heading)
	if warning:
		heading.add_theme_font_override("font", Art.DISPLAY)
		heading.add_theme_color_override("font_color", Color("ff9863"))
	_rule(column)
	if warning:
		narration = Label.new()
		_add_line(column, narration, 16, Color("baaf9e"))
	_add_line(column, message, 20, Color("fff0d5"))
	message.add_theme_constant_override("line_spacing", 5)
	_rule(column)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	column.add_child(actions)
	Art.button(primary, 17, 46, 350 if warning else 254)
	actions.add_child(primary)
	if warning:
		primary.focus_mode = Control.FOCUS_NONE
	else:
		cancel = Button.new()
		Art.button(cancel, 17, 46, 254)
		actions.add_child(cancel)
		primary.mouse_entered.connect(primary.grab_focus)
		cancel.mouse_entered.connect(cancel.grab_focus)

func _add_line(parent: Control, line: Label, size_px: int, color: Color) -> void:
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", size_px)
	line.add_theme_color_override("font_color", color)
	parent.add_child(line)

func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = Color("aa854980")
	parent.add_child(line)
