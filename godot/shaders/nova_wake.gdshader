shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform sampler2D foam : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float radius;
uniform float age;
uniform float fade;
uniform vec2 slope = vec2(0.0);
varying vec2 offset;

void vertex() {
	// Keep the pattern in metres as the plane expands.
	offset = VERTEX.xz * radius * 2.24;
	VERTEX.y += dot(slope, offset);
}

void fragment() {
	float r = length(offset);
	vec2 outward = offset / max(r,0.08);
	float fraction = r / radius;
	// Two scales of moving water and successive ripples fed by the caster.
	vec2 fine = texture(ripples,offset*1.86 - outward*age*2.6).rg - vec2(0.498);
	vec2 broad = texture(ripples,offset.yx*0.43 - outward.yx*age*0.96).gr - vec2(0.498);
	vec2 chop = fine*4.8 + broad*6.4;
	float drift = dot(outward,chop);
	float pulse = sin(r*9.4-age*38.0+drift*3.2);
	float swell = sin(r*4.2-age*22.0+drift);
	float slope_light = drift + pulse*0.14 + swell*0.13;
	float reflection = smoothstep(0.08,0.55,slope_light);
	float sparkle = smoothstep(0.33,0.68,slope_light+fine.y*5.0);
	// Dark water under bright reflections gives the sheet depth even in sunlight.
	vec3 water = mix(vec3(0.012,0.17,0.26),vec3(0.025,0.58,0.68),0.48+0.3*swell+0.22*pulse);
	water += reflection*vec3(0.22,0.34,0.38) + sparkle*vec3(0.66,0.79,0.82);
	vec4 froth = texture(foam,offset/(2.52*radius)+0.5+0.025*chop);
	float edge = froth.a*(0.32+froth.g*0.68);
	float source = (1.0-smoothstep(0.04,1.4,r))*(0.32+0.15*pulse);
	vec2 current = offset / (3.1 + age*7.0) + chop*0.022;
	vec4 lace = texture(foam,current.yx+0.5);
	water += lace.a*lace.rgb*0.44;
	water += vec3(0.16,0.65,0.76)*source + edge*froth.rgb;
	float coverage = 1.0-smoothstep(0.89,1.08,fraction+drift*0.065);
	float retreat = smoothstep(0.0,0.48,fade+fraction*0.25);
	ALBEDO = water;
	ALPHA = coverage*retreat*fade*min(0.9,0.52+reflection*0.23+edge*0.4+source*0.4);
}
