shader_type spatial;
render_mode cull_disabled;
uniform sampler2D sprigs : source_color, filter_linear_mipmap_anisotropic;
uniform bool pale;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	float air = sin(TIME*1.1 + p.z*0.87) + 0.46*sin(TIME*2.32+p.x*1.49+p.y);
	VERTEX.xz += vec2(0.004, 0.0018) * air * UV2.x;
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec4 leaf = texture(sprigs,UV);
	vec3 tint = leaf.rgb * COLOR.rgb;
	if (pale) tint = mix(vec3(dot(tint,vec3(0.21,0.72,0.07))),tint,0.64) * 1.85;
	ALBEDO = tint;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.93;
	SPECULAR = 0.22;
	BACKLIGHT = tint * vec3(0.72,0.85,0.48);
}
