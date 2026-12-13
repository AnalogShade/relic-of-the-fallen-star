extends CanvasLayer

const Art = preload("res://scripts/astral_ui.gd")

var panel: PanelContainer
var summary: Label
var bar: ProgressBar
var ticks: Control
var notice: Label
var notice_time := 0.0
var banner: Control

func _ready() -> void:
	layer = 15

	# Floating XP gain / level-up notice above the interaction prompt area.
	notice = Label.new()
	notice.name = "ExperienceNotice"
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Art.hud_text(notice, 16, Color("ffe7a3"), 4)
	add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	notice.offset_left = -300
	notice.offset_right = 300
	notice.offset_top = -172
	notice.offset_bottom = -144
	notice.visible = false

	# Authentic forge.png sculpted winged dark-slate & antique-gold plaque (Art.REST).
	# Aspect ratio 560x72 (~7.78:1) matches forge.png REST (1218x158 = 7.71:1) with zero stretch!
	panel = PanelContainer.new()
	panel.name = "ProgressionFrame"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Art.hud_banner(panel, 82, 13)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -280
	panel.offset_right = 280
	panel.offset_top = -84
	panel.offset_bottom = -12

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	summary = Label.new()
	summary.name = "ProgressionSummary"
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Art.hud_text(summary, 13, Color("ffedc8"), 4)
	box.add_child(summary)

	var bar_wrap := Control.new()
	bar_wrap.name = "ExperienceBarWrap"
	bar_wrap.custom_minimum_size = Vector2(0, 12)
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar_wrap)

	bar = ProgressBar.new()
	bar.name = "ExperienceBar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var track := StyleBoxFlat.new()
	track.bg_color = Color("070a10e0")
	track.border_color = Color("8c6b36cc")
	track.set_border_width_all(1)
	track.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", track)

	# Warm forged-gold luminous fill nestled cleanly inside forge.png's dark marbled slate well.
	bar.add_theme_stylebox_override("fill", Art.bar_gradient_fill(Color("b07e28"), Color("e8bf66"), Color("fff0bc")))
	bar_wrap.add_child(bar)

	# Carved antique-bronze tick dividers & inner sheen across the XP groove.
	ticks = Control.new()
	ticks.name = "ExperienceTicks"
	ticks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticks.draw.connect(_draw_bar_ornaments)
	bar_wrap.add_child(ticks)

	Progression.changed.connect(refresh)
	Progression.experience_gained.connect(_on_experience)
	Localization.language_changed.connect(_on_language_changed)
	refresh()

func _draw_bar_ornaments() -> void:
	if not is_instance_valid(ticks):
		return
	var sz := ticks.size
	if sz.x <= 4.0 or sz.y <= 2.0:
		return
	ticks.draw_line(Vector2(2.0, 2.0), Vector2(sz.x - 2.0, 2.0), Color(1.0, 0.94, 0.80, 0.20), 1.0)
	for i in range(1, 10):
		var x := sz.x * (float(i) / 10.0)
		var inset := 1.0 if i == 5 else 2.5
		ticks.draw_line(Vector2(x, inset), Vector2(x, sz.y - inset), Color(0.05, 0.04, 0.03, 0.65), 1.0)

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
