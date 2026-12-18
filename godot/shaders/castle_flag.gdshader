shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec2 size = vec2(3.65, 1.92);
uniform vec3 field : source_color = vec3(0.59, 0.048, 0.095);
uniform vec3 gold : source_color = vec3(0.91, 0.66, 0.25);
uniform vec3 blue : source_color = vec3(0.045, 0.21, 0.32);

varying float fold_light;

// Integrate the direction of the cloth from the fixed hoist to the fly.
// Each strip has constant arc length even while the gusts change.
vec3 cloth(vec2 uv, float time, out vec3 tangent) {
	float v = uv.y - 0.5;
	float gust = 0.55 + 0.24 * sin(1.72 * time) + 0.17 * sin(2.83 * time + 1.3);
	float phase = 6.3 * time + 0.76 * sin(1.72 * time);
	float yaw = 0.24 * sin(1.45 * time) + 0.09 * cos(2.4 * time);
	float drop = -0.24 + gust * 0.21 + 0.043 * sin(3.1 * time);
	vec3 point = vec3(0.0, -size.y * v, 0.0);
	const int STEPS = 16;
	float step_length = uv.x / float(STEPS);
	for (int i = 0; i < STEPS; ++i) {
		float u = (float(i) + 0.5) * step_length;
		float wave = 10.6 * u - phase + 1.14 * v + 0.33 * sin(4.0 * v + time);
		float flutter = sin(21.0 * u - 1.74 * phase - 1.9 * v);
		float bend = (0.25 + 0.72 * u) * sin(wave) + 0.43 * u * flutter;
		float lift = drop + 0.24 * (u - 0.5) + u * (0.29 * cos(wave) + 0.22 * flutter);
		tangent = normalize(vec3(1.0, lift, yaw + bend * (1.38 - gust * 0.46)));
		point += tangent * (step_length * size.x);
	}
	// Small diagonal creases radiate from the luff and travel into the fly.
	point.z += 0.044 * sin(uv.x * 13.0 - v * 12.0 - phase * 0.78) * sin(uv.x * 3.14);
	point.y += 0.066 * uv.x * sin(uv.x * 20.0 - phase * 1.6 + v * 3.3);
	return point;
}

void vertex() {
	vec3 right, unused;
	VERTEX = cloth(UV, TIME, right);
	vec3 down = cloth(UV + vec2(0.0, 0.005), TIME, unused) - VERTEX;
	NORMAL = normalize(cross(down, right));
	fold_light = 0.94 + 0.22 * right.z - 0.16 * right.z * right.z;
}

float stripe(float d, float width) {
	float pixel = max(fwidth(d), 0.0001);
	return 1.0 - smoothstep(width - pixel, width + pixel, abs(d));
}

void fragment() {
	// Gold four-pointed star and a narrow stitched border, in cloth coordinates.
	vec2 p = (UV - vec2(0.466, 0.5)) * size;
	vec2 q = abs(p);
	float star = max(q.x, q.y) + min(q.x, q.y) * 3.25;
	float emblem = stripe(star, 0.66);
	float edge = min(min(UV.x, 1.0 - UV.x) * size.x, min(UV.y, 1.0 - UV.y) * size.y);
	vec3 base = mix(field, blue, 1.0 - smoothstep(0.078, 0.085, UV.x));
	float border = max(stripe(edge - 0.09, 0.023), stripe(UV.x - 0.082, 0.006));
	base = mix(base, gold, max(border, emblem));
	base *= 1.0 - 0.18 * stripe(edge - 0.03, 0.009);
	// Fine linen weave fades out before the threads become sub-pixel.
	vec2 threads = p * 214.0;
	float visible = 1.0 - smoothstep(1.0, 3.0, length(fwidth(threads)));
	ALBEDO = base * fold_light * (1.0 + visible * 0.063 * sin(threads.x) * cos(threads.y));
	ROUGHNESS = mix(0.87, 0.62, emblem);
	SPECULAR = 0.22;
	BACKLIGHT = ALBEDO * 0.18;
}
