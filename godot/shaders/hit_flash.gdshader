shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

uniform float strength = 0.7;

void fragment() {
	ALBEDO = vec3(1.0, 0.015, 0.025);
	EMISSION = vec3(0.5, 0.0, 0.0);
	ALPHA = strength;
}
