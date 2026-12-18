shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float fade = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float a = atan(p.y, p.x);
	float r = length(p);
	float edge = 0.24 + 0.65 * pow(abs(cos(a * 4.0)), 12.0);
	float mask = 1.0 - smoothstep(edge - 0.06, edge, r);
	ALBEDO = mix(vec3(1.0, 0.55, 0.06), vec3(1.0, 0.97, 0.8), 1.0 - smoothstep(0.0, 0.4, r));
	EMISSION = ALBEDO * 1.8;
	ALPHA = mask * fade;
}
