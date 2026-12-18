shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/cozy_fire_motion.gdshaderinc"

void fragment() {
	vec3 base = mix(vec3(1.0, 0.88, 0.22), vec3(1.0, 0.20, 0.025), smoothstep(0.12, 0.92, UV.y));
	ALBEDO = base;
	EMISSION = base * 1.4;
}
