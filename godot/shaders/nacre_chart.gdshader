shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool awake = false;

// The last watch, engraved on a midnight-blue enamel plate.
float mark(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	float t = clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0);
	return 1.0 - smoothstep(0.005, 0.012, length(p - a - d * t));
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0;
	float r = length(p);
	if (r > 1.0) discard;
	float angle = atan(p.y, p.x);
	float rim = abs(fract(angle * 6.0 / PI + 0.5) - 0.5);
	float lat = 1.0 - smoothstep(0.001, 0.007, abs(fract(r * 3.45) - 0.5) / 3.45);
	float lon = 1.0 - smoothstep(0.001, 0.006, rim * r);
	float gold = (1.0 - smoothstep(0.002, 0.011, abs(r - 0.93))) + (1.0 - smoothstep(0.048, 0.06, rim + abs(0.83 - r)));
	vec3 ink = mix(vec3(0.018, 0.082, 0.13), vec3(0.004, 0.01, 0.04), r);
	ink += vec3(0.02, 0.06, 0.09) * max(lat, lon) + vec3(0.83, 0.43, 0.13) * gold;
	vec2 cell = floor(p * 10.0);
	float seed = fract(sin(dot(cell, vec2(37.4, 23.1))) * 1547.43);
	vec2 star = fract(p * 10.0) - (0.22 + 0.54 * vec2(seed, fract(seed * 13.33)));
	float twinkle = 0.69 + 0.3 * sin(TIME * 1.6 + seed * 36.0);
	ink += vec3(0.46, 0.77, 1.2) * twinkle * step(0.67, seed) * (1.0 - smoothstep(0.03, 0.115, length(star)));
	if (awake) {
		vec2 nodes[6] = vec2[6](vec2(-0.73, 0.04), vec2(-0.52, 0.39), vec2(-0.2, 0.21), vec2(0.29, 0.54), vec2(0.55, 0.19), vec2(0.68, 0.26));
		vec2 prev = nodes[0];
		for (int i = 0; i < 6; i++) {
			if (i > 0) ink += vec3(0.28, 0.61, 0.91) * mark(p, prev, nodes[i]);
			prev = nodes[i];
			ink += vec3(1.5, 0.94, 0.44) * (1.0 - smoothstep(0.009, 0.044, length(p - prev)));
		}
		// Two points of light follow the same track.
		float phase = fract(TIME / 7.0);
		for (int i = 0; i < 2; i++) {
			float t = fract(phase - float(i) * 0.17);
			vec2 track = vec2(t * 1.32 - 0.69, -0.52 + (t - 0.5) * (t - 0.5) * 1.1);
			ink += vec3(1.5, 0.76, 0.23) * (1.0 - smoothstep(0.01, 0.075, length(p - track)));
		}
	}
	ALBEDO = ink;
}
