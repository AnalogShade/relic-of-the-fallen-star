shader_type canvas_item;
render_mode blend_disabled;

// Converts the 16-bit heightfield into a bilinear-filterable RGBA8 wave map:
// R = normal slope X packed in [0, 1]
// G = normal slope Z packed in [0, 1]
// B = wave height packed in [0, 1]
// A = wake agitation / crest foam energy in [0, 1]
uniform sampler2D sim_state : filter_nearest, repeat_disable;
uniform vec2 texel_size = vec2(0.00390625);
uniform float normal_gain = 2.75;

float decode16(vec2 b) {
	float v = (floor(b.x * 255.0 + 0.5) * 256.0 + floor(b.y * 255.0 + 0.5)) / 65535.0;
	return v * 2.0 - 1.0;
}

float h_at(vec2 uv) {
	vec2 clamped = clamp(uv, texel_size * 2.0, vec2(1.0) - texel_size * 2.0);
	return decode16(texture(sim_state, clamped).rg);
}

void fragment() {
	vec2 dx = vec2(texel_size.x, 0.0);
	vec2 dy = vec2(0.0, texel_size.y);

	vec4 center_raw = texture(sim_state, UV);
	float h_c = decode16(center_raw.rg);
	float h_p = decode16(center_raw.ba);

	// 3x3 Sobel gradient over 16-bit heights for silky-smooth, alias-free normals.
	float tl = h_at(UV - dx - dy);
	float tc = h_at(UV - dy);
	float tr = h_at(UV + dx - dy);
	float ml = h_at(UV - dx);
	float mr = h_at(UV + dx);
	float bl = h_at(UV - dx + dy);
	float bc = h_at(UV + dy);
	float br = h_at(UV + dx + dy);

	float gx = ((tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)) * 0.25;
	float gz = ((bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)) * 0.25;

	// Smooth circular fade near the edges of the 22 m window so no box border ever shows.
	float dist_center = length(UV - vec2(0.5));
	float mask = 1.0 - smoothstep(0.37, 0.485, dist_center);

	float nx = clamp(gx * normal_gain * mask, -1.0, 1.0);
	float nz = clamp(gz * normal_gain * mask, -1.0, 1.0);
	float h_smooth = ((h_c * 4.0 + (tc + bc + ml + mr)) * 0.125) * mask;

	// Foam / wake agitation energy: combines wave slope steepness, vertical velocity, and crest height.
	float slope_mag = length(vec2(gx, gz));
	float vel_mag = abs(h_c - h_p);
	float crest = max(h_smooth, 0.0);
	float agitation = (slope_mag * 1.65 + vel_mag * 1.9 + crest * 0.85) * mask;
	float foam = clamp(smoothstep(0.14, 0.78, agitation), 0.0, 1.0);

	COLOR = vec4(
		nx * 0.5 + 0.5,
		nz * 0.5 + 0.5,
		clamp(h_smooth * 0.5 + 0.5, 0.0, 1.0),
		foam
	);
}
