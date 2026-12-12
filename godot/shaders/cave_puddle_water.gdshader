shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "res://shaders/water_ripples.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D ripple_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.11, 0.27, 0.31);
uniform vec3 deep_color : source_color = vec3(0.015, 0.065, 0.088);
uniform vec3 specular_tint : source_color = vec3(0.45, 0.82, 0.88);
uniform float ambient_ripple_strength : hint_range(0.0, 0.8) = 0.24;
uniform float dynamic_ripple_strength : hint_range(0.0, 2.5) = 1.65;
uniform float vertex_ripple_amp : hint_range(0.0, 0.12) = 0.048;

varying vec3 world_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

// Procedural subtle cavern ceiling drip rings (2 overlapping staggered drip grids)
vec2 ceiling_drip_slope(vec2 p, float t) {
	vec2 slope = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float scale = (layer == 0) ? 0.55 : 0.82;
		vec2 q = p * scale + vec2(float(layer) * 17.3, float(layer) * -11.9);
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float rnd = hash21(cell + float(layer) * 31.7);
		float period = 3.2 + rnd * 2.6;
		float phase = fract((t + rnd * 19.0) / period);
		vec2 center = vec2(0.22 + 0.56 * hash21(cell + 4.1), 0.22 + 0.56 * hash21(cell + 9.7));
		vec2 diff = f - center;
		float dist = length(diff);
		float radius = phase * 0.44;
		float ring_dist = dist - radius;
		// Crisp decaying twin-crest ripple ring
		float env = exp(-ring_dist * ring_dist * 260.0) * (1.0 - phase) * smoothstep(0.0, 0.06, phase);
		float wave = -sin(ring_dist * 46.0) * env;
		vec2 dir = diff / max(dist, 0.001);
		slope += dir * wave * (layer == 0 ? 0.22 : 0.16);
	}
	return slope;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float micro = (vnoise(world_pos.xz * 2.4 + vec2(TIME * 0.22, -TIME * 0.16)) - 0.5) * 0.004;
	float dyn_y = sample_water_ripple_vertex(world_pos.xz, vertex_ripple_amp);
	VERTEX.y += micro + dyn_y;
}

void fragment() {
	vec2 xz = world_pos.xz;

	// 1. Dual counter-scrolling normal map layers for realistic living cave water micro-texture
	vec2 uv_a = xz * 0.52 + vec2(TIME * 0.022, -TIME * 0.016);
	vec2 uv_b = xz * 0.86 + vec2(-TIME * 0.018, TIME * 0.025) + vec2(0.37, 0.61);
	vec3 n_a = texture(ripple_normal_tex, uv_a).rgb * 2.0 - 1.0;
	vec3 n_b = texture(ripple_normal_tex, uv_b).rgb * 2.0 - 1.0;
	vec2 micro_slope = (n_a.xy * 0.58 + n_b.xy * 0.42) * ambient_ripple_strength;

	// 2. Subtle ambient ceiling-drip rings across every puddle
	vec2 drip_slope = ceiling_drip_slope(xz, TIME);

	// 3. Real-time GPU 2D wave-equation ripples from footsteps, wading & golems!
	vec4 swim_rip = sample_water_ripple_data(xz);
	float swim_foam = compute_water_ripple_foam(xz, swim_rip, TIME);
	vec2 dyn_slope = -swim_rip.xy * dynamic_ripple_strength;

	vec2 total_slope = micro_slope + drip_slope + dyn_slope;
	vec3 world_n = normalize(vec3(total_slope.x, 1.0, total_slope.y));
	NORMAL = normalize(mat3(VIEW_MATRIX) * world_n);

	// 4. Real depth-buffer absorption so submerged cavern stones & pebbles shine through shallow shores!
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV, raw_depth) * 2.0 - 1.0;
	vec4 bg = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float thickness = max(0.0, -bg.z / bg.w + VERTEX.z);

	// Smooth shoreline feathering (zero razor-sharp opaque disk edges!)
	float shore_fade = smoothstep(0.008, 0.095, thickness);
	float absorption = 1.0 - exp(-thickness * 2.8);

	// Subtle broken shore contact shimmer + dynamic footstep ripple crest lace
	float shore_band = (1.0 - smoothstep(0.02, 0.16, thickness)) * smoothstep(0.004, 0.03, thickness);
	float shore_n = vnoise(xz * 5.2 + vec2(TIME * 0.10, -TIME * 0.08));
	float crest_glint = clamp(length(dyn_slope) * 0.42 + max(swim_rip.z, 0.0) * 0.65, 0.0, 0.65);
	float foam = clamp(max(shore_band * smoothstep(0.55, 0.85, shore_n) * 0.16, swim_foam * 0.72), 0.0, 0.78);

	// Fresnel grazing reflection (catches cool cavern cyan & subtle warm/crimson sheen at low angles)
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.2);

	vec3 base_col = mix(shallow_color, deep_color, absorption);
	// Brighten ripple crests slightly & darken troughs so dynamic waves read unmistakably in cave lighting
	float wave_relief = clamp(swim_rip.z * 0.55 + dot(total_slope, vec2(0.52, -0.40)) * 0.42, -0.28, 0.52);
	base_col = base_col * (1.0 + wave_relief) + specular_tint * (fresnel * 0.26 + crest_glint * 0.36);

	ALBEDO = mix(base_col, vec3(0.76, 0.90, 0.92), foam);
	METALLIC = 0.08;
	SPECULAR = 0.92;
	ROUGHNESS = clamp(mix(0.075, 0.30, foam) - clamp(length(dyn_slope) * 0.04, 0.0, 0.03), 0.045, 0.34);
	// Translucent shore -> rich semi-transparent cavern pool -> brighter opaque wave crests
	ALPHA = clamp((0.20 + absorption * 0.64 + fresnel * 0.22 + foam * 0.65) * shore_fade, 0.0, 0.94);
}
