shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 ridge_tint : source_color = vec4(0.86, 0.76, 0.66, 1.0);
uniform vec4 trough_tint : source_color = vec4(0.46, 0.37, 0.29, 1.0);
uniform float uv_scale = 2.4;
uniform float detail_scale = 5.5;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.15;

varying vec3 v_color;
varying vec3 v_world_pos;

void vertex() {
	v_color = COLOR.rgb;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Blend two UV scales to eliminate tiling repetition across the garden plot
	vec2 uv_a = v_world_pos.xz * (uv_scale * 0.35);
	vec2 uv_b = v_world_pos.xz * (detail_scale * 0.25) + vec2(0.37, 0.61);

	vec3 alb_a = texture(albedo_tex, uv_a).rgb;
	vec3 alb_b = texture(albedo_tex, uv_b).rgb;
	vec3 albedo = mix(alb_a, alb_b, 0.35);

	vec3 nm_a = texture(normal_tex, uv_a).rgb;
	vec3 nm_b = texture(normal_tex, uv_b).rgb;
	vec3 nm = normalize(mix(nm_a, nm_b, 0.42));

	float r_a = texture(roughness_tex, uv_a).r;
	float r_b = texture(roughness_tex, uv_b).r;
	float rough = mix(r_a, r_b, 0.35);

	// Vertex color R = ridge height factor (0 = deep moist furrow trough, 1 = sun-kissed ridge crest)
	// Vertex color G = edge AO/grass transition darkening
	float ridge = clamp(v_color.r, 0.0, 1.0);
	float edge_ao = clamp(v_color.g, 0.0, 1.0);

	vec3 soil_tint = mix(trough_tint.rgb, ridge_tint.rgb, ridge);
	albedo *= soil_tint * mix(0.72, 1.0, edge_ao);

	ALBEDO = albedo;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_strength;
	// Moist troughs are slightly glossier than dry powdery ridge crests
	ROUGHNESS = clamp(mix(0.78, 0.95, ridge) * (0.85 + 0.3 * rough), 0.62, 0.98);
	SPECULAR = mix(0.32, 0.16, ridge);
}
