shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene : hint_screen_texture, filter_linear_mipmap;
uniform float height;
uniform float reveal;
uniform float elapsed;

void fragment() {
	vec2 p = (UV - vec2(0.5, height)) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float radius = length(p);
	float angle = atan(p.y, p.x + 0.00001);
	float rays = pow(0.5 + 0.5 * cos(17.0 * angle + elapsed), 6.0);
	rays += 0.45 * pow(0.5 + 0.5 * sin(31.0 * angle - elapsed * 0.7), 5.0);
	vec3 cave = textureLod(scene, SCREEN_UV, 4.0).rgb;
	vec3 sky = mix(vec3(0.018, 0.029, 0.065), vec3(0.045, 0.19, 0.23), exp(-3.0 * radius));
	sky += cave * 0.28 * (1.0 - smoothstep(0.45, 0.95, UV.y));
	float flare = 1.0 + 1.5 * exp(-abs(elapsed - 0.95) * 6.0);
	sky += vec3(1.0, 0.63, 0.24) * (exp(-13.0 * radius) + rays * exp(-8.5 * radius) * 0.45) * reveal * flare;
	COLOR = vec4(sky, COLOR.a);
}
