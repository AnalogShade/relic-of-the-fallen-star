shader_type spatial;
render_mode cull_disabled;

uniform sampler2D blade_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float saturation : hint_range(0.0, 1.0) = 0.42;
uniform float brightness : hint_range(0.0, 1.0) = 0.92;

global uniform vec4 nova_wave;
void vertex() {
	if (nova_wave.w > 0.0) {
		vec2 offset = MODEL_MATRIX[3].xz - nova_wave.xy;
		float r = length(offset);
		float push = (1.0-smoothstep(0.0,1.65,abs(r-nova_wave.z+0.6)))*nova_wave.w;
		vec2 bend = offset/max(0.1,r)*push;
		vec3 local = vec3(bend.x,-push*0.32,bend.y)*max(VERTEX.y,0.0);
		VERTEX += local * mat3(MODEL_MATRIX) / max(length(MODEL_MATRIX[0].xyz),0.001);
	}
}
void fragment() {
	vec3 leaf = texture(blade_atlas, UV).rgb;
	float luminance = dot(leaf, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(vec3(luminance), leaf, saturation) * brightness;
	ROUGHNESS = 0.84;
	SPECULAR = 0.2;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
