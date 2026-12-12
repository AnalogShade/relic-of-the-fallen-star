shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wind_speed = 1.45;
uniform float wind_strength = 0.14;
uniform float gust_scale = 0.22;
uniform float saturation : hint_range(0.0, 1.2) = 0.86;
uniform float brightness : hint_range(0.5, 1.3) = 0.96;

varying vec3 v_col;
varying vec3 v_world;

void vertex() {
	v_col = COLOR.rgb;
	vec3 world_base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// Height weight encoded in COLOR.r (0 at soil root, 1 at golden ear tip)
	float w = clamp(COLOR.r, 0.0, 1.0);
	float bend = w * w;
	// Rolling golden wind wave across world XZ
	float phase = world_base.x * gust_scale + world_base.z * (gust_scale * 0.72) + TIME * wind_speed;
	float gust = sin(phase) * 0.65 + sin(phase * 1.9 + world_base.z * 0.41) * 0.35;
	float cross_sway = cos(phase * 0.78 + world_base.x * 0.33) * 0.40;
	VERTEX.x += gust * wind_strength * bend;
	VERTEX.z += cross_sway * (wind_strength * 0.65) * bend;
	VERTEX.y -= abs(gust) * (wind_strength * 0.18) * bend;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	// Natural variation across stalks using COLOR.g and world position
	float patch_var = sin(v_world.x * 0.24) * cos(v_world.z * 0.21) * 0.5 + 0.5;
	vec3 tint = mix(vec3(0.92, 0.86, 0.74), vec3(1.06, 1.00, 0.88), clamp(v_col.g * 0.6 + patch_var * 0.4, 0.0, 1.0));
	vec3 col = tex * tint;
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(lum), col, saturation) * brightness;
	// Subtle darkening near the soil roots for natural grounding AO
	col *= mix(0.68, 1.04, smoothstep(0.0, 0.45, v_col.r));
	ALBEDO = col;
	ROUGHNESS = 0.86;
	SPECULAR = 0.18;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
