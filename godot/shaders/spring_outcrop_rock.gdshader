shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Harmonizes sculpted Blender rock meshes with adjacent mountain/desert terrain
// and flowing water (triplanar rock detail, hillside moss, waterline wetness, cavity AO).

uniform sampler2D uv_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D uv_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D uv_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D detail_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_relief : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 rock_tint : source_color = vec3(0.76, 0.79, 0.81);
uniform float triplanar_blend : hint_range(0.0, 1.0) = 0.58;
uniform float triplanar_scale : hint_range(0.05, 1.0) = 0.24;
uniform float uv_normal_strength : hint_range(0.0, 2.0) = 0.85;
uniform float detail_normal_strength : hint_range(0.0, 2.5) = 0.95;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.45;
uniform float roughness_bias : hint_range(-0.3, 0.3) = 0.06;

// Subtle hillside moss on upward-facing ledges (0.0 for desert sandstone).
uniform float top_moss_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec3 moss_color_dark : source_color = vec3(0.11, 0.17, 0.05);
uniform vec3 moss_color_light : source_color = vec3(0.24, 0.31, 0.09);

// Realistic dampness / wet darkening near the water surface.
uniform float water_level = 0.045;
uniform float wet_band_height : hint_range(0.05, 2.0) = 0.52;
uniform float wet_darken : hint_range(0.2, 1.0) = 0.48;
uniform float wet_roughness : hint_range(0.08, 0.8) = 0.26;

// Soft interior recess darkening at the spring mouth so no sunlit seam shows inside.
uniform vec3 cavity_center = vec3(6.4, 0.35, -109.4);
uniform vec3 cavity_radii = vec3(3.2, 1.5, 2.2);
uniform float cavity_strength : hint_range(0.0, 1.0) = 0.82;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_view_dist;

float rock_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rock_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(rock_hash(i), rock_hash(i + vec2(1.0, 0.0)), f.x),
		mix(rock_hash(i + vec2(0.0, 1.0)), rock_hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

vec2 unpack_relief_grad(vec2 rg) {
	vec2 n_xy = rg * 2.0 - 1.0;
	float nz = sqrt(max(0.0625, 1.0 - dot(n_xy, n_xy)));
	return vec2(n_xy.x, -n_xy.y) / nz;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_view_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.0001);

	vec3 base_uv = texture(uv_albedo, UV).rgb;
	float base_rough = texture(uv_roughness, UV).g;

	// Detect existing green moss painted into the mossy rock UV atlas so we preserve it.
	float uv_moss = clamp((base_uv.g - max(base_uv.r, base_uv.b) * 0.92) * 5.0, 0.0, 1.0);

	// World-space triplanar mountain/desert rock detail (seamless across scaled boulders).
	vec3 p = v_world_pos * triplanar_scale;
	vec3 tri_col = texture(detail_albedo, p.zy).rgb * w.x
		+ texture(detail_albedo, p.xz).rgb * w.y
		+ texture(detail_albedo, p.xy).rgb * w.z;

	vec4 r_x = texture(detail_relief, p.zy);
	vec4 r_y = texture(detail_relief, p.xz);
	vec4 r_z = texture(detail_relief, p.xy);
	float tri_ao = r_x.a * w.x + r_y.a * w.y + r_z.a * w.z;
	vec2 gx = unpack_relief_grad(r_x.rg);
	vec2 gy = unpack_relief_grad(r_y.rg);
	vec2 gz = unpack_relief_grad(r_z.rg);
	vec3 world_grad = vec3(0.0, -gx.y, gx.x) * w.x
		+ vec3(gy.x, 0.0, gy.y) * w.y
		+ vec3(gz.x, -gz.y, 0.0) * w.z;

	// Blend UV rock texture with triplanar mountain granite; protect painted moss patches.
	vec3 stone_uv = base_uv * rock_tint;
	float eff_tri = triplanar_blend * (1.0 - uv_moss * 0.80);
	vec3 col = mix(stone_uv, tri_col * rock_tint * 1.05, eff_tri);

	// Macro tonal variation across the outcrop so adjacent boulders feel naturally weathered.
	float macro_n = rock_noise(v_world_pos.xz * 0.35 + v_world_pos.y * 0.25);
	col *= mix(0.86, 1.08, macro_n);

	// Upward-facing moss / lichen blend for grassy mountain transition.
	if (top_moss_strength > 0.001) {
		float moss_n = rock_noise(v_world_pos.xz * 0.9) * 0.65 + rock_noise(v_world_pos.xz * 3.1) * 0.35;
		float up_mask = smoothstep(0.48, 0.82, wn.y + (moss_n - 0.5) * 0.32);
		float above_water = smoothstep(water_level + 0.15, water_level + 0.85, v_world_pos.y);
		float moss_mask = up_mask * above_water * top_moss_strength * (0.45 + 0.55 * moss_n);
		vec3 moss_col = mix(moss_color_dark, moss_color_light, moss_n);
		col = mix(col, moss_col, moss_mask);
	}

	// Cavity ambient occlusion inside the spring mouth.
	float cavity_mask = 0.0;
	if (cavity_strength > 0.001) {
		vec3 cd = (v_world_pos - cavity_center) / max(cavity_radii, vec3(0.01));
		float cr = length(cd);
		cavity_mask = (1.0 - smoothstep(0.35, 1.15, cr)) * cavity_strength;
		col *= mix(1.0, 0.08, cavity_mask);
	}

	// Ambient occlusion from relief map crevices.
	col *= mix(1.0, clamp(tri_ao, 0.25, 1.0), ao_strength);

	// Wet darkening and glossy dampness near the water surface.
	float wet_n = (rock_noise(v_world_pos.xz * 2.4) - 0.5) * 0.14;
	float wet_mask = 1.0 - smoothstep(water_level - 0.05, water_level + wet_band_height + wet_n, v_world_pos.y);
	col *= mix(1.0, wet_darken, wet_mask);

	float rough = clamp(mix(base_rough, 0.86, eff_tri * 0.6) + roughness_bias, 0.25, 0.98);
	rough = mix(rough, wet_roughness, wet_mask * 0.85);
	rough = mix(rough, 0.96, cavity_mask * 0.5);

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.32, 0.58, wet_mask);
	AO = mix(1.0, clamp(tri_ao, 0.3, 1.0), ao_strength * 0.8);

	// Combine UV tangent-space normal map with triplanar world-space micro-relief.
	NORMAL_MAP = texture(uv_normal, UV).rgb;
	NORMAL_MAP_DEPTH = uv_normal_strength;

	float near_fade = 1.0 - smoothstep(28.0, 85.0, v_view_dist);
	if (near_fade > 0.001 && detail_normal_strength > 0.001) {
		vec3 detail_world = normalize(wn - world_grad * (detail_normal_strength * near_fade * 0.28));
		vec3 detail_view = normalize((VIEW_MATRIX * vec4(detail_world, 0.0)).xyz);
		NORMAL = normalize(mix(NORMAL, detail_view, 0.45 * near_fade));
	}
}
