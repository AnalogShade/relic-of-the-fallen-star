shader_type canvas_item;
render_mode blend_disabled;

// 16-bit fixed-point 2D shallow-water wave simulator (GL Compatibility safe).
// R,G = current wave height [-1, 1] (16-bit)
// B,A = previous wave height [-1, 1] (16-bit)
uniform sampler2D prev_state : filter_nearest, repeat_disable;
uniform vec2 texel_size = vec2(0.00390625);
uniform vec2 uv_shift = vec2(0.0);
uniform float wave_speed = 0.22;
uniform float damping = 0.989;

// Up to 6 simultaneous wave stamps per step: (uv.x, uv.y, radius_uv, amplitude)
uniform vec4 stamp0 = vec4(0.5, 0.5, 0.0, 0.0);
uniform vec4 stamp1 = vec4(0.5, 0.5, 0.0, 0.0);
uniform vec4 stamp2 = vec4(0.5, 0.5, 0.0, 0.0);
uniform vec4 stamp3 = vec4(0.5, 0.5, 0.0, 0.0);
uniform vec4 stamp4 = vec4(0.5, 0.5, 0.0, 0.0);
uniform vec4 stamp5 = vec4(0.5, 0.5, 0.0, 0.0);

float decode16(vec2 b) {
	float v = (floor(b.x * 255.0 + 0.5) * 256.0 + floor(b.y * 255.0 + 0.5)) / 65535.0;
	return v * 2.0 - 1.0;
}

vec2 encode16(float h) {
	float v = clamp(h * 0.5 + 0.5, 0.0, 1.0);
	float q = floor(v * 65535.0 + 0.5);
	float hi = floor(q / 256.0);
	float lo = q - hi * 256.0;
	return vec2(hi, lo) / 255.0;
}

float read_curr(vec2 uv) {
	if (uv.x < 0.006 || uv.x > 0.994 || uv.y < 0.006 || uv.y > 0.994) {
		return 0.0;
	}
	return decode16(texture(prev_state, uv).rg);
}

float read_prev(vec2 uv) {
	if (uv.x < 0.006 || uv.x > 0.994 || uv.y < 0.006 || uv.y > 0.994) {
		return 0.0;
	}
	return decode16(texture(prev_state, uv).ba);
}

float eval_stamp(vec2 uv, vec4 st) {
	if (st.z <= 0.0001 || abs(st.w) <= 0.00001) {
		return 0.0;
	}
	float d = length(uv - st.xy) / st.z;
	if (d >= 1.0) {
		return 0.0;
	}
	float k = cos(d * 1.5707963);
	return st.w * k * k;
}

void fragment() {
	vec2 uv = UV + uv_shift;
	float c = read_curr(uv);
	float p = read_prev(uv);

	// Isotropic 9-point Laplacian for circular wave propagation without grid diamonds.
	vec2 dx = vec2(texel_size.x, 0.0);
	vec2 dy = vec2(0.0, texel_size.y);
	float axial = read_curr(uv - dy) + read_curr(uv + dy) + read_curr(uv + dx) + read_curr(uv - dx);
	float diag = read_curr(uv - dx - dy) + read_curr(uv + dx - dy) + read_curr(uv - dx + dy) + read_curr(uv + dx + dy);
	float lap = axial * 0.20 + diag * 0.05 - c;

	float next_h = (2.0 * c - p) + lap * (wave_speed * 4.0);

	// Soft sponge absorption along the outer rim so waves exit cleanly without reflecting.
	vec2 edge_dist = min(UV, vec2(1.0) - UV);
	float rim = smoothstep(0.015, 0.11, min(edge_dist.x, edge_dist.y));
	float local_damp = mix(0.84, damping, rim);
	next_h *= local_damp;

	// Accumulate swimmer / arm / foot / splash impulses.
	float impulse = 0.0;
	impulse += eval_stamp(UV, stamp0);
	impulse += eval_stamp(UV, stamp1);
	impulse += eval_stamp(UV, stamp2);
	impulse += eval_stamp(UV, stamp3);
	impulse += eval_stamp(UV, stamp4);
	impulse += eval_stamp(UV, stamp5);
	next_h += impulse;

	// Soft saturation prevents numerical blow-up on large plunges while keeping dynamic range.
	next_h = clamp(tanh(next_h * 1.15) / 1.15, -0.96, 0.96);

	COLOR = vec4(encode16(next_h), encode16(c));
}
