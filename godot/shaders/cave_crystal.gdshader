shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D emission_tex : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 core_glow_color : source_color = vec3(0.14, 0.78, 0.88);
uniform vec3 rim_refraction_color : source_color = vec3(0.45, 0.94, 1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.15;
uniform float roughness_min : hint_range(0.02, 0.4) = 0.05;
uniform float roughness_max : hint_range(0.2, 0.95) = 0.58;
uniform float emission_strength : hint_range(0.0, 2.0) = 0.48;
uniform float parallax_depth : hint_range(0.0, 0.16) = 0.055;
uniform float fresnel_power : hint_range(1.5, 6.0) = 3.2;
uniform float fresnel_intensity : hint_range(0.0, 1.2) = 0.36;

varying vec3 v_world_pos;
varying vec3 v_view_dir_ts;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Approximate tangent-space view vector for subtle internal crystal parallax refraction
	vec3 view_pos_vs = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 v_vs = normalize(-view_pos_vs);
	vec3 n_vs = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec3 t_vs = normalize(mat3(MODELVIEW_MATRIX) * TANGENT);
	vec3 b_vs = normalize(cross(n_vs, t_vs));
	v_view_dir_ts = vec3(dot(v_vs, t_vs), dot(v_vs, b_vs), max(dot(v_vs, n_vs), 0.15));
}

void fragment() {
	// Outer crystalline surface maps (glTF packs roughness in the Green channel!)
	vec3 surf_albedo = texture(albedo_tex, UV).rgb;
	float rough_sample = texture(roughness_tex, UV).g;
	vec3 surf_emit = texture(emission_tex, UV).rgb;

	// Subtle view-refracted parallax lookup for deep internal crystal fracture veins!
	vec2 parallax_off = (v_view_dir_ts.xy / max(v_view_dir_ts.z, 0.35)) * parallax_depth;
	vec2 inner_uv = vec2(UV.x - parallax_off.x, clamp(UV.y - parallax_off.y * 0.5, 0.02, 0.98));
	vec3 inner_emit = texture(emission_tex, inner_uv).rgb;
	vec3 inner_albedo = texture(albedo_tex, inner_uv).rgb;

	// Vertical mineral grounding factor: UV.y=0 at rocky base -> 1 at glossy tip
	float tip_mask = smoothstep(0.10, 0.42, UV.y);

	// Fresnel grazing reflection & gemstone edge refraction
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, fresnel_power);

	// Blend surface quartz with subtle refracted deep interior
	vec3 base_col = mix(surf_albedo, inner_albedo * 0.85, 0.25 * tip_mask);
	// Add delicate glassy sheen on polished facets at grazing angles
	float polish = 1.0 - rough_sample;
	base_col += rim_refraction_color * (fresnel * 0.16 * polish * tip_mask);

	// Gentle organic pulse in the deep inner crystal veins (never uniform flat neon!)
	float pulse = 0.92 + 0.08 * sin(TIME * 1.35 + v_world_pos.x * 0.7 + v_world_pos.z * 0.5);
	vec3 combined_veins = surf_emit * 0.48 + inner_emit * 0.68;
	vec3 glow = (combined_veins * core_glow_color * emission_strength + rim_refraction_color * (fresnel * fresnel_intensity * polish * tip_mask)) * pulse;

	ALBEDO = base_col;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	METALLIC = mix(0.04, 0.22, polish * tip_mask);
	SPECULAR = 0.95;
	ROUGHNESS = mix(roughness_min, roughness_max, rough_sample);
	CLEARCOAT = 0.65 * polish * tip_mask;
	CLEARCOAT_ROUGHNESS = 0.06;
	EMISSION = glow;
}
