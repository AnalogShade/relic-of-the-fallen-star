extends CanvasLayer

var summary: Label
var bar: ProgressBar
var notice: Label
var notice_time := 0.0
var banner: Control

func _ready() -> void:
	layer = 15
	var box := VBoxContainer.new()
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -250
	box.offset_right = 250
	box.offset_top = -78
	box.offset_bottom = -12
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary = Label.new()
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_color_override("font_color", Color("e8d59b"))
	summary.add_theme_color_override("font_shadow_color", Color.BLACK)
	summary.add_theme_constant_override("shadow_offset_x", 2)
	summary.add_theme_constant_override("shadow_offset_y", 2)
	box.add_child(summary)
	bar = ProgressBar.new()
	bar.custom_minimum_size.y = 10
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("c4a55b")
	bar.add_theme_stylebox_override("fill", fill)
	box.add_child(bar)
	notice = Label.new()
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_color_override("font_color", Color("f3dda1"))
	box.add_child(notice)
	Progression.changed.connect(refresh)
	Progression.experience_gained.connect(_on_experience)
	Localization.language_changed.connect(_on_language_changed)
	refresh()

func _exit_tree() -> void:
	if is_instance_valid(Localization) and Localization.language_changed.is_connected(_on_language_changed):
		Localization.language_changed.disconnect(_on_language_changed)

func _on_language_changed(_lang: String) -> void:
	refresh()

func refresh() -> void:
	bar.max_value = Progression.experience_required()
	bar.value = Progression.experience
	summary.text = Localization.tf("prog.hud_summary", [Progression.level, Progression.experience, Progression.experience_required(), int(100.0 * bar.value / bar.max_value)])
	if Progression.points > 0:
		var pt_word := Localization.t("prog.point_one") if Progression.points == 1 else Localization.t("prog.point_many")
		summary.text += Localization.tf("prog.hud_points", [Progression.points, pt_word])

func _on_experience(amount: int, levels: int) -> void:
	# CabinTravel keeps the outdoor player alive while an interior is active.
	if not is_inside_tree(): return
	notice.text = Localization.tf("prog.xp_gain", [amount])
	if levels > 0:
		notice.text += Localization.tf("prog.level_up", [Progression.level, levels * Progression.POINTS_PER_LEVEL])
		if not is_instance_valid(banner):
			banner = preload("res://scripts/level_up_banner.gd").new()
			add_child(banner)
		banner.announce(levels)
	notice_time = 5.0

func _process(delta: float) -> void:
	notice_time = maxf(0.0, notice_time - delta)
	notice.visible = notice_time > 0.0
