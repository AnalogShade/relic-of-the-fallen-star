shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Both the charge on the stinger and the detached flame particles face the camera.
uniform bool particle = false;
uniform bool smoke = false;
uniform bool spark = false;
varying float seed;

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x), f.y);
}

void vertex() {
	seed = particle ? COLOR.r * 8.0 : 0.0;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s,
		INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float age = particle ? 1.0 - COLOR.a : 0.0;
	float fade = 1.0 - smoothstep(0.74, 1.0, r);
	if (spark) {
		ALBEDO = vec3(1.0,0.37,0.03);
		EMISSION = vec3(1.0,0.68,0.15) * 2.4 * (1.0-r);
		ALPHA = (1.0 - smoothstep(0.05, 0.96, r)) * (1.0-age);
	} else {
		float t = TIME * 2.7;
		vec2 q = p * vec2(2.65,1.9) + vec2(seed, t);
		q += 1.32 * vec2(noise(q + t * 0.25), noise(q.yx - t * 0.21));
		float n = 0.55 * noise(q) + 0.28 * noise(q * 2.2 - t) + 0.17 * noise(q * 4.9 + t);
		float heat = 1.0 - r * 1.35 + (n-0.5) * (particle ? 1.45 : 1.05) - age * 0.76;
		vec3 c = mix(vec3(0.92,0.054,0.003),vec3(1.0,0.18,0.008),smoothstep(0.0,0.25,heat));
		c = mix(c,vec3(1.0,0.65,0.035),smoothstep(0.23,0.57,heat));
		c = mix(c,vec3(1.0,0.98,0.68),smoothstep(0.52,0.88,heat));
		float fire = smoothstep(-0.19,0.25,heat) * (particle ? 0.65 : 1.0);
		ALBEDO = smoke ? vec3(0.19,0.095,0.074) : c;
		EMISSION = smoke ? vec3(0.0) : c * max(0.0,heat) * 0.92;
		ALPHA = fade * (1.0 - age) * (smoke ? n * (1.0-r) * 0.44 :
			max(fire,0.16 * (1.0-r)));
	}
}
