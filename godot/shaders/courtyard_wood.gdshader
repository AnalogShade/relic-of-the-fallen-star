shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint_color : source_color = vec4(0.82, 0.72, 0.62, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.24, 0.29, 0.16, 1.0);
uniform int grain_mode = 0; // 0 = horizontal Z-aligned (rails/planks/bench), 1 = vertical Y-aligned (posts/legs)
uniform float grain_along_scale = 0.52;
uniform float grain_across_scale = 1.65;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.75;
uniform float base_roughness : hint_range(0.0, 1.0) = 0.80;
uniform float ground_y = 11.54;
uniform float ground_weather_height = 0.28;
uniform float variation_strength : hint_range(0.0, 0.4) = 0.12;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(normalize(v_world_norm));
	vec3 w = pow(n, vec3(6.0));
	w /= max(w.x + w.y + w.z, 0.0001);

	vec3 p = v_world_pos;
	vec2 seed_cell = (grain_mode == 0)
		? vec2(floor(p.x * 4.55), floor((p.y - ground_y) * 4.9))
		: vec2(floor(p.x * 0.6), floor(p.z * 0.6));
	float board_id = hash21(seed_cell);
	vec2 uv_jitter = vec2(board_id * 1.73, fract(board_id * 3.17) * 0.89);

	vec2 uv_x;
	vec2 uv_y;
	vec2 uv_z;
	float end_grain_mask;

	if (grain_mode == 0) {
		// Horizontal-grain texture (U along grain, V across grain) mapped lengthwise along Z
		uv_x = vec2(p.z * grain_along_scale, p.y * grain_across_scale) + uv_jitter;
		uv_y = vec2(p.z * grain_along_scale, p.x * grain_across_scale) + uv_jitter;
		uv_z = vec2(p.x * grain_across_scale * 1.2, p.y * grain_across_scale * 1.2) + uv_jitter;
		end_grain_mask = w.z;
	} else {
		// Vertical-grain texture (V along grain, U across grain) mapped vertically along Y
		uv_x = vec2(p.z * grain_across_scale, p.y * grain_along_scale) + uv_jitter;
		uv_z = vec2(p.x * grain_across_scale, p.y * grain_along_scale) + uv_jitter;
		uv_y = vec2(p.x * grain_across_scale * 1.25, p.z * grain_across_scale * 1.25) + uv_jitter;
		end_grain_mask = w.y;
	}

	vec3 col_x = texture(albedo_tex, uv_x).rgb;
	vec3 col_y = texture(albedo_tex, uv_y).rgb;
	vec3 col_z = texture(albedo_tex, uv_z).rgb;
	vec3 albedo = col_x * w.x + col_y * w.y + col_z * w.z;

	vec3 nm_x = texture(normal_tex, uv_x).rgb;
	vec3 nm_y = texture(normal_tex, uv_y).rgb;
	vec3 nm_z = texture(normal_tex, uv_z).rgb;
	vec3 nm_blend = nm_x * w.x + nm_y * w.y + nm_z * w.z;

	// Subtle per-plank/per-post natural tonal shift
	float tone = 1.0 + (board_id - 0.5) * 2.0 * variation_strength;
	albedo *= tint_color.rgb * tone;

	// Darker sawn end-grain on cut plank ends / weathered post tops
	albedo *= mix(1.0, 0.76, end_grain_mask);

	// Ground contact darkening + subtle damp moss patina near the grass
	float h = max(0.0, p.y - ground_y);
	float damp = 1.0 - smoothstep(0.0, ground_weather_height, h);
	float ao_ground = mix(1.0, 0.58, damp);
	albedo *= ao_ground;
	albedo = mix(albedo, moss_tint.rgb * (0.65 + 0.5 * albedo.g), damp * 0.28);

	// Subtle top-surface sun warmth / dust highlight
	float upward = clamp(v_world_norm.y, 0.0, 1.0);
	albedo *= mix(1.0, 1.05, upward * (1.0 - damp));

	float lum = dot(albedo, vec3(0.299, 0.587, 0.114));
	ALBEDO = albedo;
	NORMAL_MAP = nm_blend;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = clamp(base_roughness + (0.28 - lum) * 0.35 - damp * 0.08, 0.52, 0.96);
	SPECULAR = 0.26;
}
