shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D oak : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : filter_linear_mipmap_anisotropic, repeat_enable;
varying float tone;
varying float wear;
varying float end_grain;

void vertex() {
	// CastlePreserved batches the 40 cm decking, beams and railing without UVs.
	// Both wood surfaces contain deck boards. Identify each member at its vertices.
	vec3 p = VERTEX - vec3(-203.79083, 12.19, -8.09216);
	float side = abs(p.z);
	float rail_offset = abs(side - 2.0);
	vec3 grain = vec3(1.0, 0.0, 0.0);
	float seed = sign(p.z) + 5.0 * step(0.75, p.y);
	float value = 0.69;
	wear = 0.0;
	if (side > 1.79 && side < 1.85 && p.y > -0.23 && abs(p.y + 0.21) > 0.004) {
		// Boards sit on a continuous backing. Only their top is worn by traffic.
		grain = vec3(0.0, 0.0, 1.0);
		seed = floor(p.x / 0.4);
		value = 0.94;
		wear = smoothstep(-0.07, 0.0, p.y);
	} else if (side > 1.9 && rail_offset > 0.067) {
		grain = vec3(0.0, 1.0, 0.0);
		seed = floor(p.x / 2.0) + sign(p.z) * 23.0;
	} else if (abs(rail_offset - 0.045) < 0.005) {
		grain = normalize(vec3(2.0, 0.83, 0.0));
		seed = sign(p.z) * 4.0;
	} else if (rail_offset < 0.01 && p.y < -0.3) {
		grain = vec3(0.0, 0.0, 1.0);
		seed = floor((p.x + 0.5) / 2.0);
	}

	// The oak texture runs vertically. Build its tangent frame on each sawn face.
	end_grain = step(0.98, abs(dot(NORMAL, grain)));
	vec3 axis = end_grain > 0.5 ? (abs(grain.y) > 0.8 ? vec3(1,0,0) : vec3(0,1,0)) : grain;
	TANGENT = normalize(cross(axis, NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
	vec2 offset = fract(vec2(0.618034, 0.387) * seed);
	UV = vec2(dot(p, TANGENT) / 1.32, -dot(p, BINORMAL) / 2.65) + offset;
	tone = value * mix(0.78, 1.23, fract(seed * 0.75488 + 0.31));
}

void fragment() {
	vec3 color = texture(oak, UV).rgb;
	float rough = texture(roughness_map, UV).g;
	float worn = wear * smoothstep(0.58, 0.84, rough);
	color = mix(color, vec3(dot(color, vec3(0.3, 0.55, 0.15))), 0.13 + 0.09 * worn);
	ALBEDO = color * tone * (1.0 + 0.11 * worn - 0.22 * end_grain);
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = 1.65;
	ROUGHNESS = clamp(rough - 0.035 * wear, 0.43, 0.91);
	SPECULAR = 0.27;
}
