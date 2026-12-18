shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float rupture = 0.0;
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.4);
	float veins = pow(max(0.0, sin(UV.x * 60.0 + sin(UV.y * 34.0 + TIME) * 3.0)), 12.0);
	ALBEDO = vec3(0.5, 0.18, 0.8);
	EMISSION = ALBEDO * 1.6;
	ALPHA = rim * 0.5 + veins * 0.12;
	if (rupture > 0.0) {
		// Stretch the shell into a spray of shrinking violet shards.
		vec2 p = UV * vec2(23.0,11.0);
		p += 0.18 * sin(p.yx*2.8);
		vec2 cell = fract(p);
		float gap = min(min(cell.x,1.0-cell.x),min(cell.y,1.0-cell.y));
		gap = min(gap,abs(cell.x+cell.y-1.0));
		float delay = fract(dot(floor(p),vec2(0.31,0.73)));
		float cut = max(0.0,rupture*0.54-delay*0.21);
		float edge = 1.0-smoothstep(0.0,0.055,abs(gap-cut));
		EMISSION = mix(vec3(0.94,0.25,1.5),vec3(0.5,1.0,1.25),edge);
		ALPHA = (edge*0.58+rim*0.5+0.08)*smoothstep(cut,cut+0.02,gap)*(1.0-rupture);
	}
}
