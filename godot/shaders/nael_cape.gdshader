shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_texture : filter_linear_mipmap;

void fragment() {
	ALBEDO = texture(albedo_texture, UV).rgb;
	NORMAL_MAP = texture(normal_texture, UV).rgb;

	// Wraith packs roughness in green. The clasp and trim peak near 0.5 in blue.
	vec3 orm = texture(orm_texture, UV).rgb;
	float trim = smoothstep(0.20, 0.48, orm.b);
	float cloth_roughness = clamp(orm.g + 0.37, 0.75, 1.0);
	ROUGHNESS = mix(cloth_roughness, orm.g, trim);
	METALLIC = orm.b * trim;
	SPECULAR = mix(0.16, 0.5, trim);
}
