// Independent desert sand & arid sandstone textures with derived PBR relief.
// Layers in desert_albedo / desert_relief: 0 = desert_sand_v1, 1 = desert_rock_v1.
uniform bool desert_textures_enabled = false;
uniform bool desert_relief_enabled = false;
uniform float desert_sand_tile_meters : hint_range(1.0, 32.0) = 7.5;
uniform float desert_rock_tile_meters : hint_range(2.0, 48.0) = 18.0;
uniform float desert_sand_normal_strength : hint_range(0.0, 2.5) = 1.05;
uniform float desert_rock_normal_strength : hint_range(0.0, 3.5) = 1.65;
uniform float desert_ao_strength : hint_range(0.0, 1.0) = 0.44;
// 0: beauty, 1: desert mask preview.
uniform int desert_mask_preview : hint_range(0, 1) = 0;
uniform sampler2DArray desert_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray desert_relief : filter_linear_mipmap_anisotropic, repeat_enable;

vec3 desert_random_tile_albedo(vec2 uv, vec2 cell, vec2 dx, vec2 dy) {
	float angle = floor(hash(cell + vec2(17.3, 83.1)) * 4.0) * 1.57079632679;
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec2 offset = vec2(hash(cell + vec2(29.0, 11.0)), hash(cell + vec2(7.0, 61.0)));
	vec2 q = turn * uv + offset;
	vec2 gx = turn * dx;
	vec2 gy = turn * dy;
	return relief_periodic_array_grad(desert_albedo, 1.0, q, gx, gy).rgb;
}

void desert_random_tile_relief(vec2 uv, vec2 cell, vec2 dx, vec2 dy,
		out vec2 neg_grad, out float h, out float ao) {
	float angle = floor(hash(cell + vec2(17.3, 83.1)) * 4.0) * 1.57079632679;
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec2 offset = vec2(hash(cell + vec2(29.0, 11.0)), hash(cell + vec2(7.0, 61.0)));
	vec2 q = turn * uv + offset;
	vec2 gx = turn * dx;
	vec2 gy = turn * dy;
	vec2 g_local;
	relief_periodic_sample_grad(desert_relief, 1.0, q, gx, gy, g_local, h, ao);
	neg_grad = relief_unrotate_grad(turn, g_local);
}

vec3 desert_stochastic_rock_albedo(vec2 uv) {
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
	return desert_random_tile_albedo(uv, cell, dx, dy) * w.x
		+ desert_random_tile_albedo(uv, c1, dx, dy) * w.y
		+ desert_random_tile_albedo(uv, c2, dx, dy) * w.z;
}

void desert_stochastic_rock_relief(vec2 uv, out vec2 neg_grad, out float h, out float ao) {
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
	vec2 g0, g1, g2;
	float h0, h1, h2;
	float a0, a1, a2;
	desert_random_tile_relief(uv, cell, dx, dy, g0, h0, a0);
	desert_random_tile_relief(uv, c1, dx, dy, g1, h1, a1);
	desert_random_tile_relief(uv, c2, dx, dy, g2, h2, a2);
	float inv_rms = inversesqrt(max(dot(w, w), 0.34));
	neg_grad = (g0 * w.x + g1 * w.y + g2 * w.z) * inv_rms;
	h = clamp(0.5 + ((h0 - 0.5) * w.x + (h1 - 0.5) * w.y + (h2 - 0.5) * w.z) * inv_rms, 0.0, 1.0);
	ao = a0 * w.x + a1 * w.y + a2 * w.z;
}

vec3 desert_rock_triplanar_albedo(vec3 p, vec3 weights) {
	vec3 acc = vec3(0.0);
	if (weights.x > 0.005) { acc += desert_stochastic_rock_albedo(p.zy) * weights.x; }
	if (weights.y > 0.005) { acc += desert_stochastic_rock_albedo(p.xz) * weights.y; }
	if (weights.z > 0.005) { acc += desert_stochastic_rock_albedo(p.xy) * weights.z; }
	return acc;
}

void desert_rock_triplanar_relief(vec3 p, vec3 weights,
		out vec3 world_grad, out float h, out float ao) {
	world_grad = vec3(0.0);
	h = 0.0;
	ao = 0.0;
	if (weights.x > 0.005) {
		vec2 g; float hx; float ax;
		desert_stochastic_rock_relief(p.zy, g, hx, ax);
		world_grad += vec3(0.0, g.y, g.x) * weights.x;
		h += hx * weights.x;
		ao += ax * weights.x;
	}
	if (weights.y > 0.005) {
		vec2 g; float hy; float ay;
		desert_stochastic_rock_relief(p.xz, g, hy, ay);
		world_grad += vec3(g.x, 0.0, g.y) * weights.y;
		h += hy * weights.y;
		ao += ay * weights.y;
	}
	if (weights.z > 0.005) {
		vec2 g; float hz; float az;
		desert_stochastic_rock_relief(p.xy, g, hz, az);
		world_grad += vec3(g.x, g.y, 0.0) * weights.z;
		h += hz * weights.z;
		ao += az * weights.z;
	}
}

float desert_surface_mask(float desert, float protected_mask) {
	return protected_mask > 0.0 ? 0.0 : clamp(desert, 0.0, 1.0);
}

void desert_surface(vec3 p, vec3 normal, vec3 original_desert, float slope, float mask,
		float dist_fade, inout vec3 albedo, inout float roughness, inout float ao_out,
		inout vec3 world_grad) {
	if (!desert_textures_enabled || mask <= 0.001) { return; }

	// Gentle wind drift breaks large-scale tile repetition across open dunes.
	vec2 drift = vec2(noise(p.xz * 0.055) - 0.5, noise(p.zx * 0.055 + 13.7) - 0.5) * 0.18;
	vec2 uv_a = p.xz / desert_sand_tile_meters + drift;
	mat2 rot_b = mat2(vec2(0.92, 0.3919), vec2(-0.3919, 0.92));
	vec2 uv_b = rot_b * (p.xz / (desert_sand_tile_meters * 1.57)) + vec2(0.41, 0.27) + drift * 0.6;
	float dune_var = smoothstep(0.22, 0.78, noise(p.xz * 0.042 + vec2(23.0, 51.0)));

	vec3 sand_a = relief_periodic_array(desert_albedo, 0.0, uv_a).rgb;
	vec3 sand_b = relief_periodic_array(desert_albedo, 0.0, uv_b).rgb;
	vec3 sand_col = mix(sand_a, sand_b, dune_var);
	// Anchor exposure & warmth to match the original golden-ochre desert palette without clipping.
	sand_col = pow(max(sand_col, vec3(0.0)), vec3(1.18)) * vec3(0.80, 0.75, 0.67);
	sand_col *= mix(0.86, 1.04, noise(p.xz * 0.032 + vec2(7.0, 19.0)));

	float rock_ratio = smoothstep(0.15, 0.42, slope);
	float rock_blend = rock_ratio;
	vec3 finish = sand_col;
	float sand_rough = 0.86;
	float rock_rough = 0.92;

	vec3 sand_grad = vec3(0.0);
	float sand_ao = 1.0;
	if (desert_relief_enabled && dist_fade > 0.001) {
		vec2 ga, gb;
		float ha, hb, ao_a, ao_b;
		relief_periodic_sample(desert_relief, 0.0, uv_a, ga, ha, ao_a);
		relief_periodic_sample(desert_relief, 0.0, uv_b, gb, hb, ao_b);
		gb = relief_unrotate_grad(rot_b, gb);
		float inv_var = inversesqrt(max(dune_var * dune_var + (1.0 - dune_var) * (1.0 - dune_var), 0.5));
		vec2 gs = mix(ga, gb, dune_var) * inv_var;
		float hs = clamp(0.5 + (mix(ha, hb, dune_var) - 0.5) * inv_var, 0.0, 1.0);
		sand_ao = mix(ao_a, ao_b, dune_var);
		sand_grad = vec3(gs.x, 0.0, gs.y) * desert_sand_normal_strength;
		sand_rough = clamp(mix(0.92, 0.68, smoothstep(0.25, 0.88, hs)), 0.64, 0.94);
	}

	vec3 surf_grad = sand_grad;
	float surf_ao = sand_ao;

	if (rock_ratio > 0.001) {
		vec3 weights = pow(abs(normal), vec3(4.0));
		weights /= max(dot(weights, vec3(1.0)), 0.0001);
		vec3 pr = p / desert_rock_tile_meters;
		vec3 rock_col = desert_rock_triplanar_albedo(pr, weights);
		rock_col = pow(max(rock_col, vec3(0.0)), vec3(1.15)) * vec3(0.78, 0.74, 0.68);
		rock_col *= mix(0.84, 1.02, noise(p.xz * 0.09 + vec2(31.0, 11.0)));

		if (desert_relief_enabled && dist_fade > 0.001) {
			vec3 gr; float hr; float aor;
			desert_rock_triplanar_relief(pr, weights, gr, hr, aor);
			// Height-blend: windblown sand settles into rock crevices before blanketing ridges.
			if (rock_ratio < 0.999) {
				float ridge_bias = (hr - 0.5) * 0.44 * (1.0 - abs(rock_ratio * 2.0 - 1.0));
				rock_blend = clamp(rock_ratio + ridge_bias, 0.0, 1.0);
			}
			surf_grad = mix(sand_grad, gr * desert_rock_normal_strength, rock_blend);
			surf_ao = mix(sand_ao, aor, rock_blend);
			rock_rough = clamp(mix(0.97, 0.58, smoothstep(0.28, 0.88, hr)), 0.56, 0.98);
		}
		finish = mix(sand_col, rock_col, rock_blend);
	}

	if (desert_relief_enabled && dist_fade > 0.001) {
		float w = mask * dist_fade;
		ao_out = mix(ao_out, mix(1.0, surf_ao, desert_ao_strength * 1.3), w);
		finish *= mix(1.0, surf_ao, desert_ao_strength * 0.45 * dist_fade);
		world_grad += surf_grad * w;
	}

	albedo += (finish - original_desert) * mask;
	roughness = mix(roughness, mix(sand_rough, rock_rough, rock_blend), mask);
}
