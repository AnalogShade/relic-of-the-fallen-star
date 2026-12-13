// Corrupted Evil Forest (Forêt Maléfique) unified organic boundary & PBR ground surface.
// Matches scripts/corrupted_forest_zone.gd identically so ground corruption, dead trees,
// living-tree purge, dark rocks, and low ground mist share the exact same border.
// Layers in corrupted_albedo / corrupted_relief:
//   0 = corrupt_ground_soil (dark damp humus, ash, roots, pebbles)
//   1 = corrupt_leaves_litter (dense fallen dead forest leaves & twigs)

uniform bool corrupted_textures_enabled = false;
uniform bool corrupted_relief_enabled = false;
uniform float corrupted_soil_tile_meters : hint_range(1.0, 24.0) = 4.6;
uniform float corrupted_leaves_tile_meters : hint_range(1.0, 20.0) = 3.2;
uniform float corrupted_normal_strength : hint_range(0.0, 3.5) = 1.45;
uniform float corrupted_ao_strength : hint_range(0.0, 1.0) = 0.52;
uniform sampler2DArray corrupted_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray corrupted_relief : filter_linear_mipmap_anisotropic, repeat_enable;

float corrupted_signed_distance(vec2 p) {
	float warp = (noise(p * 0.032) - 0.5) * 18.0 + (noise(p * 0.085 + vec2(13.7, 7.1)) - 0.5) * 7.5;
	float x_east = -138.0 - 46.0 * smoothstep(-178.0, -242.0, p.y);
	float z_south = -92.0;
	float corner_r = 24.0;
	vec2 q = vec2(p.x - (x_east - corner_r), p.y - (z_south - corner_r));
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner_r;
	return sd + warp;
}

void corrupted_zone_masks(vec2 p, out float corrupt_mask, out float wilt_mask) {
	float d = corrupted_signed_distance(p);
	float edge_fade = smoothstep(-288.0, -284.0, p.x) * smoothstep(-298.0, -290.0, p.y);
	corrupt_mask = (1.0 - smoothstep(-10.0, 12.0, d)) * edge_fade;
	// Organic withered/parched grass transition band immediately outside the dark soil border.
	wilt_mask = (1.0 - smoothstep(2.0, 22.0, d)) * (1.0 - corrupt_mask) * edge_fade;
}

vec3 corrupted_stochastic_albedo(vec2 uv, float layer) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	vec2 c1;
	vec2 c2;
	vec3 w;
	if (f.x + f.y < 1.0) {
		c1 = cell + vec2(1.0, 0.0);
		c2 = cell + vec2(0.0, 1.0);
		w = vec3(1.0 - f.x - f.y, f.x, f.y);
	} else {
		c1 = cell + vec2(0.0, 1.0);
		c2 = cell + vec2(1.0, 0.0);
		cell += vec2(1.0);
		w = vec3(f.x + f.y - 1.0, 1.0 - f.x, 1.0 - f.y);
	}
	w = pow(w, vec3(3.0));
	w /= max(dot(w, vec3(1.0)), 0.00001);

	vec3 acc = vec3(0.0);
	vec2 cells[3] = vec2[3](cell, c1, c2);
	float ws[3] = float[3](w.x, w.y, w.z);
	for (int i = 0; i < 3; i++) {
		float ang = floor(hash(cells[i] + vec2(19.3, 73.1)) * 4.0) * 1.57079632679;
		mat2 turn = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
		vec2 ofs = vec2(hash(cells[i] + vec2(31.0, 17.0)), hash(cells[i] + vec2(11.0, 59.0)));
		acc += relief_periodic_array_grad(corrupted_albedo, layer, turn * uv + ofs, turn * dx, turn * dy).rgb * ws[i];
	}
	return acc;
}

void corrupted_stochastic_relief(vec2 uv, float layer, out vec2 neg_grad, out float h, out float ao) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	vec2 c1;
	vec2 c2;
	vec3 w;
	if (f.x + f.y < 1.0) {
		c1 = cell + vec2(1.0, 0.0);
		c2 = cell + vec2(0.0, 1.0);
		w = vec3(1.0 - f.x - f.y, f.x, f.y);
	} else {
		c1 = cell + vec2(0.0, 1.0);
		c2 = cell + vec2(1.0, 0.0);
		cell += vec2(1.0);
		w = vec3(f.x + f.y - 1.0, 1.0 - f.x, 1.0 - f.y);
	}
	w = pow(w, vec3(3.0));
	w /= max(dot(w, vec3(1.0)), 0.00001);

	vec2 cells[3] = vec2[3](cell, c1, c2);
	float ws[3] = float[3](w.x, w.y, w.z);
	vec2 g_acc = vec2(0.0);
	float h_acc = 0.0;
	float a_acc = 0.0;
	for (int i = 0; i < 3; i++) {
		float ang = floor(hash(cells[i] + vec2(19.3, 73.1)) * 4.0) * 1.57079632679;
		mat2 turn = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
		vec2 ofs = vec2(hash(cells[i] + vec2(31.0, 17.0)), hash(cells[i] + vec2(11.0, 59.0)));
		vec2 gl;
		float hl;
		float al;
		relief_periodic_sample_grad(corrupted_relief, layer, turn * uv + ofs, turn * dx, turn * dy, gl, hl, al);
		g_acc += relief_unrotate_grad(turn, gl) * ws[i];
		h_acc += (hl - 0.5) * ws[i];
		a_acc += al * ws[i];
	}
	float inv_rms = inversesqrt(max(dot(w, w), 0.34));
	neg_grad = g_acc * inv_rms;
	h = clamp(0.5 + h_acc * inv_rms, 0.0, 1.0);
	ao = a_acc;
}

void corrupted_ground_surface(
		vec3 wp,
		float slope,
		float corrupt_mask,
		float worn,
		float near_fade,
		float mid_fade,
		inout vec3 albedo,
		inout float roughness,
		inout float ground_ao,
		inout vec3 relief_world_grad) {
	float eff = corrupt_mask * (1.0 - worn * 0.84);
	if (eff <= 0.001) {
		return;
	}
	// Macro variation: dark damp humus soil alternating organically with fallen dead-leaf beds
	float macro_n = noise(wp.xz * 0.065) * 0.65 + noise(wp.xz * 0.21 + vec2(5.2, 11.4)) * 0.35;
	float leaf_bed = smoothstep(0.46, 0.74, macro_n) * (1.0 - smoothstep(0.18, 0.42, slope));
	float ash_dust = smoothstep(0.60, 0.85, noise(wp.xz * 0.11 + vec2(31.7, 17.3)));

	if (corrupted_textures_enabled) {
		vec2 uv_soil = wp.xz / corrupted_soil_tile_meters;
		vec2 uv_leaves = wp.xz / corrupted_leaves_tile_meters;
		vec3 soil_col = corrupted_stochastic_albedo(uv_soil, 0.0);
		vec3 leaf_col = corrupted_stochastic_albedo(uv_leaves, 1.0);
		vec3 surface_col = mix(soil_col, leaf_col, leaf_bed * 0.82);
		// Subtle Diablo IV scorched ash patches & dark slope basalt tint
		surface_col = mix(surface_col, surface_col * vec3(1.12, 1.10, 1.08) + vec3(0.035, 0.032, 0.030), ash_dust * 0.28);
		vec3 dark_slope = vec3(0.065, 0.060, 0.058);
		surface_col = mix(surface_col, dark_slope, smoothstep(0.22, 0.48, slope) * 0.55);
		// Subtle macro brightness modulation to avoid any tiling rhythm at distance
		float macro_mod = 0.84 + 0.30 * noise(wp.xz * 0.045 + vec2(9.1, 3.7));
		surface_col *= macro_mod;
		albedo = mix(albedo, surface_col, eff * 0.96);

		if (corrupted_relief_enabled && mid_fade > 0.001) {
			vec2 g_soil; float h_soil; float ao_soil;
			corrupted_stochastic_relief(uv_soil, 0.0, g_soil, h_soil, ao_soil);
			vec2 g = g_soil;
			float h = h_soil;
			float ao = ao_soil;
			if (leaf_bed > 0.02 && near_fade > 0.001) {
				vec2 g_leaf; float h_leaf; float ao_leaf;
				corrupted_stochastic_relief(uv_leaves, 1.0, g_leaf, h_leaf, ao_leaf);
				float lw = leaf_bed * 0.82 * near_fade;
				g = mix(g_soil, g_leaf, lw);
				h = mix(h_soil, h_leaf, lw);
				ao = mix(ao_soil, ao_leaf, lw);
			}
			float r_weight = eff * mid_fade;
			// Damp humus hollows have slightly lower roughness (0.72), dry ash/leaves rougher (0.94)
			float target_rough = mix(0.76, 0.94, clamp(h * 0.65 + leaf_bed * 0.25 + ash_dust * 0.20, 0.0, 1.0));
			roughness = mix(roughness, target_rough, r_weight);
			float ao_mod = mix(1.0, ao, corrupted_ao_strength * r_weight);
			albedo *= mix(1.0, ao_mod, 0.45);
			ground_ao = min(ground_ao, ao_mod);
			relief_world_grad += vec3(g.x, 0.0, g.y) * (corrupted_normal_strength * r_weight);
		} else {
			roughness = mix(roughness, 0.90, eff);
		}
	} else {
		vec3 fallback_col = mix(vec3(0.075, 0.055, 0.042), vec3(0.145, 0.105, 0.072), macro_n);
		albedo = mix(albedo, fallback_col, eff * 0.95);
		roughness = mix(roughness, 0.93, eff);
	}
}
