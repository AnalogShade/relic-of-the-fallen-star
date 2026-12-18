shader_type spatial;
render_mode unshaded;

uniform sampler2D flow : repeat_enable, filter_linear_mipmap;
varying vec2 bed_uv;

void vertex() {
	bed_uv = VERTEX.xz * 2.4;
}

void fragment() {
	float grain = texture(flow, bed_uv).r;
	float glow = texture(flow, bed_uv * 0.4 + vec2(TIME * 0.04, 0.0)).r;
	float crack = 1.0 - smoothstep(0.0, 0.13, abs(grain - 0.48));
	vec3 coal = mix(vec3(0.14, 0.036, 0.012), vec3(0.81, 0.09, 0.005), smoothstep(0.21, 0.78, glow));
	ALBEDO = mix(coal, vec3(1.0, 0.48, 0.025), crack * glow);
	EMISSION = ALBEDO * crack;
}
