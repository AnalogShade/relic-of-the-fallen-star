shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/water_ripples.gdshaderinc"
varying vec3 world_pos;
void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	VERTEX.y+=sin(world_pos.z*3.0+TIME*1.6)*0.012+sin(world_pos.x*6.0-TIME)*0.007+sample_water_ripple_vertex(world_pos.xz, 0.07);
}
void fragment(){
	float rip=sin(world_pos.x*8.0+world_pos.z*3.5+TIME*1.8)*sin(world_pos.z*12.0-TIME*2.0);
	vec4 swim_rip = sample_water_ripple_data(world_pos.xz);
	float swim_foam = compute_water_ripple_foam(world_pos.xz, swim_rip, TIME);
	vec3 base_col = mix(vec3(0.025,0.20,0.20),vec3(0.08,0.38,0.34),rip*0.5+0.5);
	base_col = base_col * (1.0 + max(swim_rip.z, 0.0) * 0.22 - max(-swim_rip.z, 0.0) * 0.14) + vec3(0.05, 0.14, 0.14) * max(swim_rip.z, 0.0);
	ALBEDO=mix(base_col, vec3(0.76, 0.86, 0.82), swim_foam * 0.48);
	vec3 swim_n_view = mat3(VIEW_MATRIX) * vec3(-swim_rip.x * 0.54, 0.0, -swim_rip.y * 0.54);
	NORMAL=normalize(NORMAL+vec3(rip*0.08,0.0,cos(world_pos.z*9.0+TIME)*0.045)+swim_n_view);
	METALLIC=0.35;ROUGHNESS=clamp(mix(0.20, 0.38, swim_foam), 0.10, 0.42);
	ALPHA=clamp(0.84 + swim_foam * 0.12, 0.84, 0.96);
}
