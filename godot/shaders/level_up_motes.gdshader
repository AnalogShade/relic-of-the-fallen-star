shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float age;
varying float glow;
varying float shaft;

void vertex() {
	float id = float(INSTANCE_ID);
	float seed = fract(id * 0.754878);
	float k = fract(id * 0.3737);
	shaft = 1.0 - step(18.0, id);
	float birth = seed * mix(0.93, 0.12, shaft);
	float life = mix(0.55 + k * 0.52, 0.64 + k * 0.69, shaft);
	float t = clamp((age - birth) / life, 0.0, 1.0);
	float a = id * 2.39996 + t * 1.45;
	float r = mix(0.35 + k * 0.65 + t * seed, 0.54 + k * 0.31, shaft);
	float h = mix(t * (1.6 + seed * 1.7), 0.9 + k * 0.7 + t, shaft);
	vec3 pos = MODEL_MATRIX[3].xyz + vec3(cos(a) * r, h - 0.28, sin(a) * r);
	float size = 0.09 + 0.17 * fract(id * 0.817);
	vec2 extent = mix(vec2(size, size * 1.35), vec2(0.24 + seed * 0.55, h * 2.0), shaft);
	vec3 view_pos = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(view_pos + vec3(VERTEX.xy * extent, 0.0), 1.0);
	glow = smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.34, 1.0, t));
	glow *= mix(0.78 + 0.22 * sin(age * 25.0 + id), 0.38, shaft);
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float spark = exp(-5.0 * length(p)) + exp(-19.0 * min(p.x,p.y)) * (1.0 - max(p.x,p.y));
	float ray = exp(-5.0 * p.x) * smoothstep(0.0, 0.85, UV.y) * (1.0 - smoothstep(0.88, 1.0, UV.y));
	ALBEDO = mix(vec3(1.0, 0.79, 0.34), vec3(1.0, 0.51, 0.11), shaft);
	ALPHA = glow * mix(spark * 1.8, ray, shaft);
}
