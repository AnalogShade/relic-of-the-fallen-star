shader_type spatial;
// Diablo IV dark volcanic basalt & localized smoldering ember-fissured rock shader.
// World-space triplanar mapping blends ~70% charred dark basalt with localized
// incandescent orange-red braise fissures + warm radiant glow halo around cracks.

uniform bool ember_enabled = false;
uniform float tile_meters : hint_range(0.8, 8.0) = 2.8;
uniform float normal_strength : hint_range(0.0, 2.5) = 1.40;
uniform float ember_strength : hint_range(0.0, 8.0) = 2.25;
uniform float pulse_speed : hint_range(0.0, 4.0) = 1.05;
uniform vec3 ember_core_color : source_color = vec3(1.0, 0.28, 0.04);
uniform vec3 ember_halo_color : source_color = vec3(0.88, 0.16, 0.02);
uniform float albedo_darken : hint_range(0.2, 1.5) = 0.80;

uniform sampler2D dark_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D emission_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 w_pos;
varying vec3 w_norm;

vec4 triplanar_sample(sampler2D tex, vec3 p, vec3 w) {
	vec4 x = texture(tex, p.zy);
	vec4 y = texture(tex, p.xz);
	vec4 z = texture(tex, p.xy);
	return x * w.x + y * w.y + z * w.z;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 wn = normalize(w_norm);
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.0001);
	vec3 p = w_pos / tile_meters;

	vec3 dark_alb = triplanar_sample(dark_albedo_tex, p, w).rgb * albedo_darken;
	float rgh = triplanar_sample(roughness_tex, p, w).r;

	// Organic soot/ash variation across boulders
	float macro = noise2(w_pos.xz * 0.28 + vec2(w_pos.y * 0.35, 3.1));
	dark_alb *= mix(0.76, 1.12, macro);

	// Triplanar OpenGL normal blend in world space
	vec3 nx = texture(normal_tex, p.zy).rgb * 2.0 - 1.0;
	vec3 ny = texture(normal_tex, p.xz).rgb * 2.0 - 1.0;
	vec3 nz = texture(normal_tex, p.xy).rgb * 2.0 - 1.0;
	vec3 wx_n = vec3(0.0, nx.y, nx.x) * normal_strength;
	vec3 wy_n = vec3(ny.x, 0.0, ny.y) * normal_strength;
	vec3 wz_n = vec3(nz.x, nz.y, 0.0) * normal_strength;
	vec3 world_pert = wx_n * w.x + wy_n * w.y + wz_n * w.z;
	vec3 view_pert = mat3(VIEW_MATRIX) * world_pert;
	view_pert -= NORMAL * dot(NORMAL, view_pert);
	NORMAL = normalize(NORMAL + view_pert);

	ALBEDO = dark_alb;
	ROUGHNESS = clamp(rgh, 0.30, 0.98);
	SPECULAR = 0.36;

	if (ember_enabled) {
		// Organic localized ember veins: ~65-75% of each rock remains moody dark volcanic basalt,
		// while fractured pockets glow like deep smoldering orange-red braise (no uniform yellow stripes).
		float n_macro = noise2(w_pos.xz * 0.42 + vec2(w_pos.y * 0.32, 7.4)) * 0.65
			+ noise2(w_pos.xz * 0.95 + vec2(-3.1, w_pos.y * 0.65)) * 0.35;
		// Vary overall heat per rock region so some boulders smolder softly and others burn hotter
		float rock_heat = mix(0.35, 1.15, noise2(w_pos.xz * 0.14 + vec2(19.2, -11.5)));
		float vein_zone = smoothstep(0.43, 0.72, n_macro) * rock_heat;

		vec3 raw_em = triplanar_sample(emission_tex, p, w).rgb;
		float crack_core = clamp(raw_em.r * 0.75 + raw_em.g * 0.45, 0.0, 1.0);
		float hot_pinpoint = smoothstep(0.55, 0.96, raw_em.g);

		// Deep smoldering ember palette: fiery crimson-orange halo -> incandescent orange-red core
		vec3 ember_alb = triplanar_sample(albedo_tex, p, w).rgb * (albedo_darken * 0.86);
		ALBEDO = mix(dark_alb, ember_alb, clamp(vein_zone * 0.85, 0.0, 1.0));
		// Scorch rock plates slightly darker right beside active ember veins
		float scorch = smoothstep(0.06, 0.38, crack_core) * vein_zone;
		ALBEDO *= mix(1.0, 0.72, scorch);

		float pulse = 0.85 + 0.15 * sin(TIME * pulse_speed + w_pos.x * 0.55 + w_pos.z * 0.43);
		vec3 braise_col = mix(ember_halo_color, ember_core_color, smoothstep(0.18, 0.78, crack_core));
		braise_col = mix(braise_col, vec3(1.0, 0.62, 0.16), hot_pinpoint * 0.55);

		// Soft warm radiant glow halo spilling onto immediate dark stone rims
		float fresnel = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 2.2);
		float halo_mask = smoothstep(0.02, 0.42, crack_core) * vein_zone;
		vec3 glow_halo = ember_halo_color * halo_mask * (0.26 + 0.34 * fresnel);

		EMISSION = (braise_col * pow(crack_core, 1.25) * vein_zone * ember_strength + glow_halo) * pulse;
	}
}
