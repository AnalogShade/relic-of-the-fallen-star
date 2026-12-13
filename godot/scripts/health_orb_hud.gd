extends CanvasLayer
## Always-visible Diablo-inspired bottom-left Health Orb framed directly
## inside the carved gold-filigree & fern medallion of forge.png (Art.COMPASS).

const Art = preload("res://scripts/astral_ui.gd")

# Exact geometric center & inner rim radius measured on forge.png COMPASS (388x394).
const RING_CENTER := Vector2(0.4807, 0.5000)
const ORB_RADIUS := 0.342

const ORB_LIQUID_SHADER := """
shader_type canvas_item;

uniform vec2 center = vec2(0.4807, 0.5000);
uniform float radius = 0.342;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float heal_flash : hint_range(0.0, 1.0) = 0.0;
uniform float hurt_flash : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 d = UV - center;
	float r = length(d);
	float sphere_mask = 1.0 - smoothstep(radius - 0.008, radius + 0.004, r);
	if (sphere_mask <= 0.001) {
		discard;
	}

	// Normalized sphere coords (-1..1), +y upward.
	vec2 p = vec2(d.x, -d.y) / radius;
	float pr = length(p);
	float z = sqrt(max(0.0, 1.0 - pr * pr));

	// Dark smoked-glass interior cavity above the liquid level.
	vec3 glass_bg = mix(vec3(0.05, 0.04, 0.06), vec3(0.11, 0.06, 0.08), z * 0.7);

	// Liquid surface height in [-1..1] with gentle dual-wave sloshing.
	float level = mix(-1.02, 1.02, fill);
	float wave_amp = 0.055 * sin(clamp(fill, 0.0, 1.0) * 3.14159265);
	float wave = sin(p.x * 4.2 + TIME * 2.1) * wave_amp + cos(p.x * 7.5 - TIME * 1.55) * (wave_amp * 0.45);
	float surface_y = level + wave;
	float in_liquid = 1.0 - smoothstep(surface_y - 0.045, surface_y + 0.035, p.y);

	// Animated swirling crimson energy inside the life fluid.
	float n1 = noise(p * 3.1 + vec2(TIME * 0.18, -TIME * 0.42));
	float n2 = noise(p * 6.0 + vec2(-TIME * 0.26, -TIME * 0.65));
	float swirl = n1 * 0.65 + n2 * 0.35;

	vec3 deep_ruby = vec3(0.32, 0.02, 0.04);
	vec3 mid_crimson = vec3(0.76, 0.08, 0.10);
	vec3 bright_core = vec3(1.0, 0.32, 0.20);

	// Subsurface glow strongest near lower-center of the glass sphere.
	float core_glow = clamp(1.0 - length(p - vec2(-0.08, -0.22)) * 0.92, 0.0, 1.0);
	vec3 liquid = mix(deep_ruby, mid_crimson, clamp(z * 0.75 + swirl * 0.42, 0.0, 1.0));
	liquid = mix(liquid, bright_core, pow(core_glow, 1.8) * 0.55 + swirl * 0.16);

	// Glowing meniscus crest along the liquid surface.
	float meniscus = exp(-abs(p.y - surface_y) * 20.0) * step(0.015, fill) * step(fill, 0.985);
	liquid += vec3(1.0, 0.58, 0.42) * meniscus * 0.55;

	// Low-HP heartbeat pulse (< 28% HP).
	float low_hp = 1.0 - smoothstep(0.18, 0.30, fill);
	float pulse = 0.5 + 0.5 * sin(TIME * 6.5);
	liquid += vec3(0.45, 0.04, 0.04) * low_hp * pulse * 0.55;

	// Heal / hurt transient flashes.
	liquid = mix(liquid, vec3(0.55, 1.0, 0.85), heal_flash * 0.45);
	liquid += vec3(0.85, 0.25, 0.18) * hurt_flash * 0.45;

	vec3 col = mix(glass_bg, liquid, in_liquid);

	// Spherical rim darkening inside the bronze bezel for true 3D depth.
	col *= mix(0.42, 1.08, pow(z, 0.48));

	// Upper-left curved glass dome specular highlight + subtle lower-right bounce.
	vec2 spec_p = p - vec2(-0.34, 0.36);
	float spec_main = exp(-dot(spec_p * vec2(1.4, 2.2), spec_p * vec2(1.4, 2.2)) * 5.2);
	float spec_dot = exp(-length(p - vec2(-0.46, 0.46)) * 12.0);
	float rim_bounce = pow(1.0 - z, 3.0) * clamp(dot(normalize(p + vec2(0.0001)), normalize(vec2(0.6, -0.7))), 0.0, 1.0);
	col += vec3(1.0, 0.95, 0.88) * (spec_main * 0.42 + spec_dot * 0.35);
	col += vec3(0.95, 0.48, 0.38) * rim_bounce * 0.38 * in_liquid;

	COLOR = vec4(col, 0.96 * sphere_mask);
}
"""

const BEZEL_CUTOUT_SHADER := """
shader_type canvas_item;

uniform vec2 uv_min = vec2(0.0, 0.0);
uniform vec2 uv_size = vec2(1.0, 1.0);
uniform vec2 center = vec2(0.4807, 0.5000);
uniform float inner_radius = 0.326;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 local_uv = (UV - uv_min) / max(uv_size, vec2(0.0001));
	float r = length(local_uv - center);
	// Smoothly punch out the central compass star while keeping 100% of forge.png's
	// carved gold-bronze circular bezel, side ferns, and 4 turquoise cardinal gems.
	float ring_mask = smoothstep(inner_radius - 0.008, inner_radius + 0.006, r);
	// Soft inner bevel shadow hugging the inside edge of the gold rim.
	float inner_shadow = (1.0 - smoothstep(inner_radius - 0.022, inner_radius + 0.002, r))
		* smoothstep(inner_radius - 0.036, inner_radius - 0.012, r) * 0.45;
	vec4 out_col = vec4(tex.rgb, tex.a * ring_mask);
	out_col.rgb = mix(vec3(0.03, 0.02, 0.02), out_col.rgb, out_col.a);
	out_col.a = max(out_col.a, inner_shadow);
	COLOR = out_col;
}
"""

var actor: CharacterBody3D
var orb_root: Control
var liquid_rect: ColorRect
var liquid_mat: ShaderMaterial
var bezel_rect: TextureRect
var value_label: Label
var display_fill := 1.0
var last_health := -1.0
var heal_flash := 0.0
var hurt_flash := 0.0

func setup(player_node: CharacterBody3D) -> void:
	actor = player_node
	if actor:
		last_health = actor.health
		display_fill = clampf(actor.health / maxf(1.0, actor.max_health), 0.0, 1.0)
	_apply_visuals(true)

func _ready() -> void:
	layer = 15
	name = "HealthOrbHUD"

	orb_root = Control.new()
	orb_root.name = "HealthOrbRoot"
	orb_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(orb_root)
	# Compact Diablo-style sphere tucked cleanly in the bottom-left corner.
	orb_root.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	orb_root.offset_left = 18
	orb_root.offset_right = 152
	orb_root.offset_top = -148
	orb_root.offset_bottom = -12

	# 1. Animated crimson glass liquid orb behind the carved gold ring.
	liquid_rect = ColorRect.new()
	liquid_rect.name = "LiquidOrb"
	liquid_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	liquid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	liquid_rect.color = Color.WHITE
	var orb_shader := Shader.new()
	orb_shader.code = ORB_LIQUID_SHADER
	liquid_mat = ShaderMaterial.new()
	liquid_mat.shader = orb_shader
	liquid_mat.set_shader_parameter("center", RING_CENTER)
	liquid_mat.set_shader_parameter("radius", ORB_RADIUS)
	liquid_mat.set_shader_parameter("fill", 1.0)
	liquid_rect.material = liquid_mat
	orb_root.add_child(liquid_rect)

	# 2. Authentic forge.png COMPASS carved gold-bronze ring, ferns & cyan gems.
	bezel_rect = TextureRect.new()
	bezel_rect.name = "ForgeMedallionBezel"
	bezel_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bezel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel_rect.texture = Art.sprite(Art.COMPASS)
	bezel_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bezel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bezel_rect.stretch_mode = TextureRect.STRETCH_SCALE
	var bezel_shader := Shader.new()
	bezel_shader.code = BEZEL_CUTOUT_SHADER
	var bezel_mat := ShaderMaterial.new()
	bezel_mat.shader = bezel_shader
	var sheet_sz := Art.METAL.get_size()
	bezel_mat.set_shader_parameter("uv_min", Art.COMPASS.position / sheet_sz)
	bezel_mat.set_shader_parameter("uv_size", Art.COMPASS.size / sheet_sz)
	bezel_mat.set_shader_parameter("center", RING_CENTER)
	bezel_mat.set_shader_parameter("inner_radius", 0.326)
	bezel_rect.material = bezel_mat
	orb_root.add_child(bezel_rect)

	# 3. Crisp Cinzel HP readout centered inside the sphere.
	value_label = Label.new()
	value_label.name = "OrbHealthText"
	value_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	value_label.offset_left = -3
	value_label.offset_right = -3
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Art.hud_text(value_label, 15, Color("fff4db"), 5)
	orb_root.add_child(value_label)

	_apply_visuals(true)

func _process(delta: float) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	if last_health >= 0.0:
		if actor.health > last_health + 0.5:
			heal_flash = 1.0
		elif actor.health < last_health - 0.5:
			hurt_flash = 1.0
	last_health = actor.health
	heal_flash = maxf(0.0, heal_flash - delta * 2.4)
	hurt_flash = maxf(0.0, hurt_flash - delta * 3.2)

	var target_fill := clampf(actor.health / maxf(1.0, actor.max_health), 0.0, 1.0)
	display_fill = lerpf(display_fill, target_fill, clampf(delta * 8.0, 0.0, 1.0))
	_apply_visuals(false)

func snap() -> void:
	if actor == null or not is_instance_valid(actor):
		return
	last_health = actor.health
	display_fill = clampf(actor.health / maxf(1.0, actor.max_health), 0.0, 1.0)
	_apply_visuals(true)

func _apply_visuals(_instant: bool) -> void:
	if liquid_mat:
		liquid_mat.set_shader_parameter("fill", display_fill)
		liquid_mat.set_shader_parameter("heal_flash", heal_flash)
		liquid_mat.set_shader_parameter("hurt_flash", hurt_flash)
	if value_label and actor != null and is_instance_valid(actor):
		value_label.text = "%d / %d" % [ceili(actor.health), int(actor.max_health)]
