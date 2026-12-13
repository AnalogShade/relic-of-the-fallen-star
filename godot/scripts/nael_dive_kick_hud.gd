extends CanvasLayer
## Overwatch-inspired cooldown & charge HUD slot for Nael's aerial Dive Kick.
## Placed cleanly beside the bottom-center XP bar in the AstralUI gilded style.

const Art = preload("res://scripts/astral_ui.gd")
const ICON_PATH := "res://assets/ui/astral/dive_kick.png"

const CLOCK_SHADER := """
shader_type canvas_item;

uniform float remaining : hint_range(0.0, 1.0) = 0.0;
uniform float unlock_fraction : hint_range(0.0, 1.0) = 0.333333;
uniform vec4 dark_tint : source_color = vec4(0.04, 0.05, 0.09, 0.78);
uniform vec4 partial_tint : source_color = vec4(0.06, 0.07, 0.12, 0.38);
uniform vec4 hand_color : source_color = vec4(0.95, 0.82, 0.52, 0.92);
uniform vec4 notch_color : source_color = vec4(0.53, 0.96, 0.89, 0.85);
uniform float is_partial : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (remaining <= 0.001) {
		discard;
	}
	vec2 p = UV - vec2(0.5);
	float dist = length(p);
	// Clockwise angle starting from 12 o'clock (0.0 .. 1.0).
	float angle = atan(p.x, -p.y);
	if (angle < 0.0) {
		angle += 6.28318530718;
	}
	float cw_frac = angle / 6.28318530718;
	float elapsed = 1.0 - remaining;

	// Soft feather on the sweeping clock hand edge.
	float edge_w = 0.012;
	float in_wedge = smoothstep(elapsed - edge_w, elapsed + edge_w, cw_frac);

	// Glowing clock hand right along the elapsed sweep angle.
	float hand_dist = abs(cw_frac - elapsed);
	float hand_line = (1.0 - smoothstep(0.0, 0.014, hand_dist)) * step(0.06, dist) * step(dist, 0.52);

	// Subtle marker tick on the outer ring at the 4s unlock point (elapsed = 1 - unlock_fraction).
	float unlock_pos = 1.0 - unlock_fraction;
	float notch_dist = abs(cw_frac - unlock_pos);
	float notch = (1.0 - smoothstep(0.0, 0.014, notch_dist)) * step(0.36, dist) * step(dist, 0.50);

	vec4 base_fill = mix(dark_tint, partial_tint, is_partial);
	vec4 col = vec4(base_fill.rgb, base_fill.a * in_wedge);
	col.rgb = mix(col.rgb, notch_color.rgb, notch * notch_color.a * (1.0 - is_partial));
	col.a = max(col.a, notch * notch_color.a * (1.0 - is_partial));
	col.rgb = mix(col.rgb, hand_color.rgb, hand_line * hand_color.a);
	col.a = max(col.a, hand_line * hand_color.a);
	COLOR = col;
}
"""

var controller: Node
var root_box: Control
var slot_frame: PanelContainer
var icon_rect: TextureRect
var clock_overlay: ColorRect
var clock_mat: ShaderMaterial
var flash_overlay: ColorRect
var timer_label: Label
var charge_badge: Label
var gems_bar: Control
var gem_states: Array[int] = [2, 2] # 0=empty, 1=pulsing, 2=mint(1/2), 3=gold(2/2)
var flash_alpha := 0.0
var flash_color := Color("f6d992")

func setup(dive_kick_node: Node) -> void:
	controller = dive_kick_node
	if controller.has_signal("partial_charge_unlocked"):
		controller.partial_charge_unlocked.connect(_on_partial_unlocked)
	if controller.has_signal("fully_recharged"):
		controller.fully_recharged.connect(_on_fully_recharged)
	_refresh()

func _ready() -> void:
	layer = 15
	name = "DiveKickHUD"

	root_box = Control.new()
	root_box.name = "DiveKickSlotRoot"
	root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_box)
	# Positioned cleanly beside the left wing of the forged XP plaque.
	root_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	root_box.offset_left = -362
	root_box.offset_right = -290
	root_box.offset_top = -94
	root_box.offset_bottom = -8

	# Ornate gilded AstralUI slot frame (reuses SLOT from forge.png).
	slot_frame = PanelContainer.new()
	slot_frame.name = "AbilityFrame"
	slot_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_frame.position = Vector2(2, 0)
	slot_frame.size = Vector2(68, 68)
	var frame_box := StyleBoxTexture.new()
	frame_box.texture = Art.METAL
	frame_box.region_rect = Art.SLOT
	frame_box.set_texture_margin_all(22)
	frame_box.set_content_margin_all(7)
	slot_frame.add_theme_stylebox_override("panel", frame_box)
	slot_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root_box.add_child(slot_frame)

	var inner := Control.new()
	inner.name = "IconClip"
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.clip_contents = true
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_frame.add_child(inner)

	# Dark slate backing behind the painterly icon for strong silhouette contrast.
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color("0b0f17d8")
	inner.add_child(bg)

	# Ability icon artwork.
	icon_rect = TextureRect.new()
	icon_rect.name = "AbilityIcon"
	icon_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon_rect.offset_left = 2
	icon_rect.offset_top = 2
	icon_rect.offset_right = -2
	icon_rect.offset_bottom = -2
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(ICON_PATH):
		icon_rect.texture = load(ICON_PATH) as Texture2D
	else:
		icon_rect.texture = Art.sprite(Art.COMPASS)
	inner.add_child(icon_rect)

	# Clockwise radial cooldown sweep overlay.
	clock_overlay = ColorRect.new()
	clock_overlay.name = "CooldownClock"
	clock_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clock_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_overlay.color = Color.WHITE
	var shader := Shader.new()
	shader.code = CLOCK_SHADER
	clock_mat = ShaderMaterial.new()
	clock_mat.shader = shader
	clock_overlay.material = clock_mat
	clock_overlay.visible = false
	inner.add_child(clock_overlay)

	# Brief golden/mint flash overlay on charge unlock or full recharge.
	flash_overlay = ColorRect.new()
	flash_overlay.name = "ReadyFlash"
	flash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_overlay.color = Color(1.0, 0.9, 0.6, 0.0)
	inner.add_child(flash_overlay)

	# Centered cooldown countdown digit (6, 5, 4, 3, 2, 1).
	timer_label = Label.new()
	timer_label.name = "CooldownSeconds"
	timer_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timer_label.add_theme_font_override("font", Art.FONT)
	timer_label.add_theme_font_size_override("font_size", 26)
	timer_label.add_theme_color_override("font_color", Color("fff6dc"))
	timer_label.add_theme_constant_override("outline_size", 6)
	timer_label.add_theme_color_override("font_outline_color", Color("060911f0"))
	timer_label.visible = false
	inner.add_child(timer_label)

	# Bottom-right crisp charge counter badge (like Overwatch multi-charge abilities).
	charge_badge = Label.new()
	charge_badge.name = "ChargeCount"
	charge_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	charge_badge.offset_left = -24
	charge_badge.offset_top = -22
	charge_badge.offset_right = -3
	charge_badge.offset_bottom = -1
	charge_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	charge_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	charge_badge.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	charge_badge.add_theme_font_override("font", Art.FONT)
	charge_badge.add_theme_font_size_override("font_size", 16)
	charge_badge.add_theme_color_override("font_color", Color("fff4cf"))
	charge_badge.add_theme_constant_override("outline_size", 5)
	charge_badge.add_theme_color_override("font_outline_color", Color("04060cf8"))
	inner.add_child(charge_badge)

	# Two carved antique-gold diamond jewel sockets below the forge.png slot frame.
	gems_bar = Control.new()
	gems_bar.name = "ChargeGems"
	gems_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gems_bar.position = Vector2(2, 68)
	gems_bar.size = Vector2(68, 18)
	gems_bar.draw.connect(_draw_charge_gems)
	root_box.add_child(gems_bar)

	_refresh()

func _draw_charge_gems() -> void:
	if not is_instance_valid(gems_bar):
		return
	var centers := [Vector2(22.0, 9.0), Vector2(46.0, 9.0)]
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.01)
	for i in 2:
		var c: Vector2 = centers[i]
		var st: int = gem_states[i] if i < gem_states.size() else 0
		# Sculpted antique-bronze outer diamond bezel + bevel highlight.
		var outer := PackedVector2Array([
			c + Vector2(0.0, -7.5), c + Vector2(9.5, 0.0),
			c + Vector2(0.0, 7.5), c + Vector2(-9.5, 0.0),
		])
		var rim := PackedVector2Array([
			c + Vector2(0.0, -6.0), c + Vector2(7.6, 0.0),
			c + Vector2(0.0, 6.0), c + Vector2(-7.6, 0.0),
		])
		var gem := PackedVector2Array([
			c + Vector2(0.0, -4.3), c + Vector2(5.6, 0.0),
			c + Vector2(0.0, 4.3), c + Vector2(-5.6, 0.0),
		])
		gems_bar.draw_colored_polygon(outer, Color("20160ce8"))
		gems_bar.draw_colored_polygon(rim, Color("c89d54") if st >= 2 else Color("7c6238"))
		var fill_col := Color("151922")
		if st == 3:
			fill_col = Color("f7cf73")
		elif st == 2:
			fill_col = Art.MINT
		elif st == 1:
			fill_col = Color(0.92, 0.72, 0.36, pulse)
		gems_bar.draw_colored_polygon(gem, fill_col)
		if st >= 2:
			# Crisp upper facet specular glint on lit jewel.
			var glint := PackedVector2Array([
				c + Vector2(0.0, -3.5), c + Vector2(2.6, -0.5),
				c + Vector2(0.0, -0.5), c + Vector2(-2.6, -0.5),
			])
			gems_bar.draw_colored_polygon(glint, Color(1.0, 0.98, 0.92, 0.55))

func _on_partial_unlocked() -> void:
	flash_color = Art.MINT
	flash_alpha = 0.55

func _on_fully_recharged() -> void:
	flash_color = Color("ffe49e")
	flash_alpha = 0.75

func _process(delta: float) -> void:
	if flash_alpha > 0.0:
		flash_alpha = maxf(0.0, flash_alpha - delta * 2.1)
		flash_overlay.color = Color(flash_color.r, flash_color.g, flash_color.b, flash_alpha)
	_refresh()

func _refresh() -> void:
	if controller == null or not is_instance_valid(controller):
		return
	var charges: int = controller.charges
	var max_charges: int = controller.max_charges
	var cd: float = controller.global_cooldown
	var cd_total: float = maxf(0.001, controller.global_cooldown_time)
	var unlock_frac: float = clampf((cd_total - controller.first_charge_delay) / cd_total, 0.0, 1.0)
	var locked := charges <= 0 and cd > 0.0
	var partial_recharging := charges > 0 and cd > 0.0

	if cd > 0.0:
		clock_overlay.visible = true
		clock_mat.set_shader_parameter("remaining", clampf(cd / cd_total, 0.0, 1.0))
		clock_mat.set_shader_parameter("unlock_fraction", unlock_frac)
		clock_mat.set_shader_parameter("is_partial", 1.0 if partial_recharging else 0.0)
		timer_label.visible = true
		timer_label.text = str(ceili(cd))
		if locked:
			timer_label.add_theme_font_size_override("font_size", 27)
			timer_label.add_theme_color_override("font_color", Color("fff6dc"))
			icon_rect.modulate = Color(0.42, 0.44, 0.50, 0.92)
		else:
			# 1 charge unlocked after 4s — icon lights back up while the final 2s tick down.
			timer_label.add_theme_font_size_override("font_size", 24)
			timer_label.add_theme_color_override("font_color", Color("ffefc2"))
			icon_rect.modulate = Color(0.92, 0.92, 0.96, 1.0)
	else:
		clock_overlay.visible = false
		timer_label.visible = false
		icon_rect.modulate = Color.WHITE if charges >= max_charges else Color(0.92, 0.92, 0.96, 1.0)

	charge_badge.text = str(charges)
	charge_badge.visible = not locked
	if charges >= max_charges:
		charge_badge.add_theme_color_override("font_color", Art.GOLD)
	elif charges == 1:
		charge_badge.add_theme_color_override("font_color", Art.MINT)
	else:
		charge_badge.add_theme_color_override("font_color", Color("8a8d96"))

	for i in 2:
		if i < charges:
			gem_states[i] = 3 if charges >= max_charges else 2
		elif partial_recharging and i == 1:
			gem_states[i] = 1
		else:
			gem_states[i] = 0
	if is_instance_valid(gems_bar):
		gems_bar.queue_redraw()
