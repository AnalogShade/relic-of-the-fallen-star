shader_type spatial;
// The rings wind inwards. Draw only the near wall of each translucent tongue.
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never;

#include "res://shaders/cozy_fire_motion.gdshaderinc"

uniform sampler2D flow : repeat_enable, filter_linear_mipmap;

void fragment() {
	// Sample across the moving mesh so the tips don't pinch at the UV seam.
	float h = UV.y;
	float rise = h * 0.34 - TIME * 0.32;
	vec2 xz = flame_pos.xz + phase;
	float curl = texture(flow, xz * 0.64 + vec2(0.0, rise)).r - 0.5;
	vec2 uv = vec2(xz.x * 1.6 + xz.y * 0.51 + curl * 0.18, rise);
	float body = texture(flow, uv).r;
	float wisps = texture(flow, vec2(xz.y * 2.4 - uv.x + body * 0.14, rise * 1.45 - TIME * 0.06)).r;
	float facing = abs(dot(normalize(radial), VIEW));
	float heat = 0.69 - h * 0.74 + (body - 0.5) * 1.09 + (wisps - 0.5) * 0.58;
	heat += 0.21 * facing - 0.29 * (1.0 - smoothstep(0.0, 0.24, h));

	vec3 fire = mix(vec3(0.92, 0.075, 0.003), vec3(1.0, 0.31, 0.008), smoothstep(0.10, 0.42, heat));
	fire = mix(fire, vec3(1.0, 0.73, 0.08), smoothstep(0.39, 0.72, heat));
	fire = mix(fire, vec3(1.0, 0.98, 0.68), smoothstep(0.68, 1.04, heat));
	ALBEDO = fire;
	EMISSION = fire * (0.16 + 0.3 * smoothstep(0.6, 1.0, heat));
	ALPHA = smoothstep(-0.02, 0.61, heat) * mix(0.36, 1.0, facing);
}
