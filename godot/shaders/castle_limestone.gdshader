shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Red = roughness, green = seamless weathering noise, blue = cavity occlusion.
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform bool project_stone = false;
uniform float ground_level = 11.95;

varying vec3 position_local;

void vertex() {
	position_local = VERTEX;
	if (project_stone) {
		// The coping, curb and bridge piers were exported without UVs.
		vec3 up = abs(NORMAL.y) > 0.75 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
		TANGENT = normalize(cross(up, NORMAL));
		BINORMAL = cross(NORMAL, TANGENT);
		UV = vec2(dot(VERTEX, TANGENT), -dot(VERTEX, BINORMAL)) / 6.4;
	} else {
		// Keep the original cylindrical unwrap on towers and the wall courses.
		UV *= 0.75;
	}
}

void fragment() {
	vec3 p = position_local;
	vec3 base = texture(stone, UV).rgb * tint;
	vec3 masks = texture(surface, UV).rgb;
	// Larger stains run across blocks, independent of the tower seams.
	vec2 wash_uv = vec2(p.x + 0.73 * p.z, p.y * 0.66) / 17.0;
	float wash = texture(surface, wash_uv).g;
	float patch = wash * 0.65 + masks.g * 0.35;
	float height = max(0.0, p.y - ground_level);
	float damp = 1.0 - smoothstep(0.0, 0.45 + patch * 2.5, height);
	float moss = damp * smoothstep(0.37, 0.73, patch + (1.0 - masks.b) * 0.55);
	base *= mix(0.76, 1.18, wash) * mix(1.0, 0.52, damp);
	base = mix(base, vec3(0.042, 0.063, 0.018) * (0.5 + masks.g), moss * 0.88);
	ALBEDO = base * masks.b;
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = 0.94;
	ROUGHNESS = clamp(masks.r - 0.15 * damp + 0.19 * moss, 0.41, 0.98);
	SPECULAR = 0.31;
}
