shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/water_ripples.gdshaderinc"
varying vec3 world_pos;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	VERTEX.y+=sin(world_pos.x*.9+world_pos.z*.45+TIME*.7)*.009+sample_water_ripple_vertex(world_pos.xz, 0.07);
}
void fragment() {
	vec2 p=world_pos.xz;
	float swell=noise(p*.32+vec2(TIME*.025,-TIME*.018));
	float small=noise(p*2.1+vec2(TIME*.06,TIME*.035));
	float ripple=sin(p.x*2.0+p.y*1.1+swell*7.0+TIME*.9);
	vec4 swim_rip = sample_water_ripple_data(world_pos.xz);
	float swim_foam = compute_water_ripple_foam(world_pos.xz, swim_rip, TIME);
	vec3 base_col = mix(vec3(.025,.19,.18),vec3(.045,.28,.24),swell*.8+small*.2);
	base_col += vec3(.045,.065,.045)*pow(max(ripple,0.0),18.0)*.24;
	base_col = base_col * (1.0 + max(swim_rip.z, 0.0) * 0.22 - max(-swim_rip.z, 0.0) * 0.14) + vec3(0.05, 0.14, 0.13) * max(swim_rip.z, 0.0);
	ALBEDO = mix(base_col, vec3(0.76, 0.86, 0.82), swim_foam * 0.48);
	vec3 swim_n_view = mat3(VIEW_MATRIX) * vec3(-swim_rip.x * 0.54, 0.0, -swim_rip.y * 0.54);
	NORMAL=normalize(NORMAL+vec3((small-.5)*.04,0.0,ripple*.023)+swim_n_view);
	ROUGHNESS=clamp(mix(.30, .42, swim_foam), .12, .45);METALLIC=.12;SPECULAR=.45;
	ALPHA=clamp(0.84 + swim_foam * 0.12, 0.84, 0.96);
}
