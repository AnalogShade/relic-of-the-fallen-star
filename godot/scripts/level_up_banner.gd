extends Control
const Art = preload("res://scripts/astral_ui.gd")

var title := Label.new()
var detail := Label.new()
var points := 0
var animation: Tween

func _ready() -> void:
	name = "LevelUpBanner"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	offset_left = -320
	offset_right = 320
	offset_top = 94
	offset_bottom = 238
	pivot_offset = size * 0.5

	var shade := GradientTexture2D.new()
	shade.fill = GradientTexture2D.FILL_RADIAL
	shade.fill_from = Vector2(0.5, 0.54)
	shade.fill_to = Vector2(1.0, 0.54)
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("100d19da"), Color("100d1900")])
	var background := Art.picture(shade)
	background.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var crest := Art.picture(Art.sprite(Art.CREST))
	crest.size = Vector2(158, 47)
	crest.position = Vector2(241, 0)
	add_child(crest)
	_line(title, 42, 36)
	title.add_theme_font_override("font", Art.DISPLAY)
	title.add_theme_color_override("font_color", Color("ffe3a2"))
	_line(detail, 90, 23)
	detail.add_theme_color_override("font_color", Color("fff5db"))
	Localization.language_changed.connect(_refresh)

func _line(label: Label, y: float, font_size: int) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position.y = y
	label.size.x = size.x
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Art.heading(label)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_outline_color", Color("241008da"))
	add_child(label)

func _refresh(_language := "") -> void:
	title.text = Localization.t("prog.banner_title")
	detail.text = Localization.tf("prog.banner_detail", [Progression.level, points])

func announce(levels: int) -> void:
	points += levels * Progression.POINTS_PER_LEVEL
	_refresh()
	if animation: animation.kill()
	else: modulate.a = 0.0
	scale = Vector2.ONE * 0.89
	animation = create_tween()
	animation.tween_property(self, "modulate:a", 1.0, 0.15)
	animation.parallel().tween_property(self, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	animation.tween_interval(2.15)
	animation.tween_property(self, "modulate:a", 0.0, 0.55)
	animation.tween_callback(queue_free)
