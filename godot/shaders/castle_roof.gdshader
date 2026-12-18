shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	// Vertex red stores exposure up the slope. Green varies between towers.
	float exposure = smoothstep(0.0, 0.48, COLOR.r);
	vec3 surface = texture(tiles, UV).rgb;
	ALBEDO = surface * mix(0.76, 1.0, exposure) * (0.92 + COLOR.g * 0.14);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.86;
	ROUGHNESS = clamp(texture(roughness_map, UV).r - 0.06 * (1.0 - exposure), 0.38, 0.97);
	SPECULAR = 0.32;
}
