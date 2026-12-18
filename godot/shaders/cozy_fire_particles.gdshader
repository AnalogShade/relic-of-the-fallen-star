shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
uniform bool smoke = false;

void vertex() {
	// Billboard, keeping the particle scale and using the initial colour as a seed.
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size,
		INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	float age = 1.0 - COLOR.a;
	float seed = COLOR.r * 6.28;
	VERTEX.x += sin(seed + TIME * (smoke ? 1.8 : 5.0)) * age * 0.065;
	if (smoke) {
		VERTEX.xy *= 0.48 + age;
	} else {
		VERTEX.x += VERTEX.y * 0.34 * sin(seed + TIME * 5.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float age = 1.0 - COLOR.a;
	if (smoke) {
		vec2 uv = UV * 0.38 + vec2(COLOR.r, TIME * 0.065);
		float n = texture(flow, uv + 0.12 * texture(flow, uv * 1.7).r).r;
		ALBEDO = mix(vec3(0.73, 0.58, 0.42), vec3(0.47, 0.46, 0.45), smoothstep(0.0, 0.42, age));
		ALPHA = (1.0 - smoothstep(0.0, 1.0, r)) * smoothstep(0.25, 0.76, n)
			* 0.41 * smoothstep(0.0, 0.24, age) * (1.0 - smoothstep(0.32, 1.0, age));
	} else {
		float core = 1.0 - smoothstep(0.04, 0.49, r);
		ALBEDO = mix(vec3(1.0, 0.22, 0.015), vec3(1.0, 0.96, 0.49), core * (1.0 - age));
		EMISSION = ALBEDO * 0.64;
		ALPHA = (core + 0.45 * (1.0 - smoothstep(0.0, 1.0, r)))
			* smoothstep(0.0, 0.09, age) * (1.0 - smoothstep(0.5, 1.0, age));
	}
}
