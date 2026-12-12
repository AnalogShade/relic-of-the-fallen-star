shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float age;
uniform float front;

float line(float d, float width) {
	return 1.0 - smoothstep(0.0, width, abs(d));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float d = r - front;
	float ripple = sin(a * 17.0 - age * 6.0) * sin(a * 11.0 + age * 5.0);
	float fringe = d + 0.02 * ripple;
	float wave = line(d, 0.018) + 0.46 * line(fringe + 0.06, 0.009);
	wave += 0.66 * exp(-abs(fringe) * 23.0) + 0.22 * line(d + 0.12, 0.19);
	wave *= 1.0 - smoothstep(0.26, 0.67, age);

	// A rotating eight-pointed star and fine radial marks remain at the origin.
	float angle = a + age * 0.58;
	float star = pow(abs(cos(4.0 * angle)), 9.0);
	float seal = line(r - 0.235, 0.009) + 0.6 * line(r - 0.26, 0.005);
	seal += line(r - 0.16 - 0.115 * star, 0.012);
	seal += line(sin(24.0 * angle), 0.22) * line(r - 0.31, 0.043 + 0.065 * star);
	seal *= smoothstep(0.0, 0.13, age) * (1.0 - smoothstep(0.55, 1.55, age));
	float flash = exp(-r * 4.0 - age * 5.0);
	ALBEDO = vec3(1.0, 0.55, 0.12) * (wave + seal * 0.85 + flash);
	ALBEDO += vec3(1.0, 0.95, 0.58) * (line(d, 0.009) * wave + flash * 0.6);
	ALPHA = 1.0;
}
