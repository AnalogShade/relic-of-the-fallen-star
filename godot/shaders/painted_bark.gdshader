shader_type spatial;

// UV follows the wood. The second oak painting is selected by an integer
// offset outside the first tile set. UV2 is local to an axe wound or branch end.
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ridges : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D old_pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D old_ridges : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D old_wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mean_color;

vec3 linearize(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

void fragment() {
	bool old = UV.x > 4.0;
	vec3 paint = old ? texture(old_pigment, UV).rgb : texture(pigment, UV).rgb;
	vec3 relief = old ? texture(old_ridges, UV).rgb : texture(ridges, UV).rgb;
	float rough = old ? texture(old_wear, UV).r : texture(wear, UV).r;
	vec3 average = old ? vec3(0.551, 0.397, 0.307) : mean_color;
	vec3 tone = paint / linearize(average);
	float value = dot(tone, vec3(0.34, 0.53, 0.13));
	vec3 color = linearize(COLOR.rgb) * mix(vec3(value), tone, 0.56);
	// Retain the cooler original greens on the north trees. The moss builds
	// up on damp shoulders of the roots and breaks along painted ridges.
	float damp = smoothstep(0.25, 0.89, COLOR.a + (value-1.0)*0.58);
	color = mix(color, linearize(vec3(0.30, 0.36, 0.16))*value, damp*0.73);

	if (abs(UV2.x) < 1.45 && abs(UV2.y) < 2.0) {
		float x = UV2.x;
		float y = UV2.y + 0.047*sin(x*8.0) + 0.027*sin(x*21.0);
		float splinters = 0.07*sin(x*36.0) + 0.055*sin(x*57.0) + 0.04*sin(x*115.0);
		float edge = max(y*(1.1+0.33*x), -y*1.86) + abs(x+0.18*y)*0.82 + splinters;
		float cut = 1.0 - smoothstep(0.93, 1.0, edge);
		float chip = 1.0 - smoothstep(0.075, 0.12, abs(y+0.88-0.33*x)+0.19*abs(x+0.4));
		vec3 heart = mix(vec3(0.46,0.25,0.15), vec3(0.94,0.68,0.38), smoothstep(0.01,0.11,y));
		heart *= 0.83+0.14*value+0.09*sin(x*55.0+y*8.0);
		heart *= 0.43+0.57*smoothstep(0.0,0.17,abs(y));
		heart *= 1.0-0.46*smoothstep(0.71,0.95,edge);
		color = mix(color, linearize(heart), max(cut, chip*0.78));
		relief.xy = mix(relief.xy, vec2(0.50-0.09*x,0.50+0.22*sign(y)), cut);
		rough = mix(rough,0.77,cut);
	} else if (UV2.x > 18.0) {
		vec2 local = UV2 - vec2(20.0,0.0);
		float radius = length(local);
		float grain = length(local+vec2(0.072,-0.043)) + 0.014*sin(local.y*18.0);
		float line = smoothstep(0.51,0.96,sin(grain*35.0));
		vec3 cut = mix(vec3(0.47,0.28,0.17),vec3(0.80,0.56,0.33),smoothstep(0.04,0.7,grain));
		cut *= (0.92 + 0.08*value - 0.135*line) * (1.0-0.38*smoothstep(0.59,0.75,radius));
		color = mix(linearize(cut),color,smoothstep(0.73,0.82,radius));
	}
	ALBEDO = color;
	NORMAL_MAP = relief;
	NORMAL_MAP_DEPTH = 0.77 * (1.0-smoothstep(24.0,80.0,length(VERTEX)));
	ROUGHNESS = rough;
	SPECULAR = 0.26;
}
