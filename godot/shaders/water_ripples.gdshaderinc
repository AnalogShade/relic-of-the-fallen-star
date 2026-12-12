// Shared interactive water ripple & wake helper for all water surfaces
// (ocean, lake, moat, stream, estuary, oasis, generic water).
global uniform sampler2D water_ripple_map : filter_linear, repeat_disable;
global uniform vec4 water_ripple_bounds; // xy = world center (x, z), z = world extent (m), w = active weight

float _wr_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float _wr_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(_wr_hash(i), _wr_hash(i + vec2(1.0, 0.0)), u.x),
		mix(_wr_hash(i + vec2(0.0, 1.0)), _wr_hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

// Returns vertical vertex displacement (meters) for real 3D mini-waves around the swimmer.
float sample_water_ripple_vertex(vec2 world_xz, float amplitude) {
	if (water_ripple_bounds.w <= 0.001 || water_ripple_bounds.z <= 0.001) {
		return 0.0;
	}
	vec2 uv = (world_xz - water_ripple_bounds.xy) / water_ripple_bounds.z + vec2(0.5);
	if (uv.x <= 0.02 || uv.x >= 0.98 || uv.y <= 0.02 || uv.y >= 0.98) {
		return 0.0;
	}
	float h = texture(water_ripple_map, uv).b * 2.0 - 1.0;
	float edge = 1.0 - smoothstep(0.38, 0.48, length(uv - vec2(0.5)));
	return h * amplitude * edge * water_ripple_bounds.w;
}

// Returns vec4(slope_x, slope_z, height, raw_agitation) in world space.
vec4 sample_water_ripple_data(vec2 world_xz) {
	if (water_ripple_bounds.w <= 0.001 || water_ripple_bounds.z <= 0.001) {
		return vec4(0.0);
	}
	vec2 uv = (world_xz - water_ripple_bounds.xy) / water_ripple_bounds.z + vec2(0.5);
	if (uv.x <= 0.015 || uv.x >= 0.985 || uv.y <= 0.015 || uv.y >= 0.985) {
		return vec4(0.0);
	}
	vec4 raw = texture(water_ripple_map, uv);
	float edge = 1.0 - smoothstep(0.38, 0.485, length(uv - vec2(0.5)));
	float w = edge * water_ripple_bounds.w;
	vec2 slope = (raw.rg * 2.0 - 1.0) * w;
	float h = (raw.b * 2.0 - 1.0) * w;
	float agit = raw.a * w;
	return vec4(slope.x, slope.y, h, agit);
}

// Converts raw wave agitation into delicate, broken aerated wake lace & crest shimmer
// (always preserves translucent water underneath; never forms an opaque white blob).
float compute_water_ripple_foam(vec2 world_xz, vec4 ripple_data, float time_sec) {
	float agit = ripple_data.w;
	if (agit <= 0.01) {
		return 0.0;
	}
	float n1 = _wr_noise(world_xz * 4.6 + vec2(time_sec * 0.30, -time_sec * 0.22));
	float n2 = _wr_noise(world_xz * 11.5 - vec2(time_sec * 0.42, time_sec * 0.34) + vec2(n1 * 1.9));
	float n3 = _wr_noise(world_xz * 22.0 + vec2(time_sec * 0.18, time_sec * 0.45));
	float lace = n1 * 0.42 + n2 * 0.38 + n3 * 0.20;
	// High-contrast lacy bubbles & thin crest wisps rather than filled patches.
	float wisps = smoothstep(0.46, 0.82, lace);
	float thin_crest = smoothstep(0.06, 0.32, max(ripple_data.z, 0.0)) * smoothstep(0.38, 0.78, n2);
	float energy = smoothstep(0.12, 0.85, agit);
	return clamp((energy * wisps * 0.52 + thin_crest * energy * 0.35), 0.0, 0.56);
}
