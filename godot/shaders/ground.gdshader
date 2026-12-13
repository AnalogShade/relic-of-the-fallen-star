shader_type spatial;
varying vec3 world_pos;
varying float view_dist;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
#include "res://shaders/ground_relief.gdshaderinc"
#include "res://shaders/stream_stones.gdshaderinc"
#include "res://shaders/hybrid_grass.gdshaderinc"
void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	view_dist=length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz);
}
void fragment(){
	float n=noise(world_pos.xz*1.3)*0.65+noise(world_pos.xz*4.0)*0.25+noise(world_pos.xz*12.0)*0.1;
	ALBEDO=mix(vec3(0.13,0.19,0.055),vec3(0.34,0.40,0.13),n);
	ROUGHNESS=0.92;
	SPECULAR=0.36;
	vec2 river = stream_sample(world_pos);
	float stream_clearance = grass_clearance_from_sample(world_pos, river);
	float ground_ao=1.0;
	vec3 relief_world_grad=vec3(0.0);
	float grass_relief_fade=1.0-smoothstep(32.0,95.0,view_dist);
	if (hybrid_grass_enabled) {
		float grass_mask=stream_clearance;
		ALBEDO*=1.0+(hybrid_grass_modulation(world_pos.xz)-1.0)*hybrid_grass_strength*grass_mask;
		hybrid_grass_surface_relief(world_pos.xz, grass_mask, grass_relief_fade, ALBEDO, ROUGHNESS, ground_ao, relief_world_grad);
	}
	float cobble_height=0.0;
	stream_stones_with_height(world_pos, river, ALBEDO, ROUGHNESS, cobble_height);
	if (cobble_height > 0.0) {
		vec3 dpdx=dFdx(VERTEX);
		vec3 dpdy=dFdy(VERTEX);
		vec3 r1=cross(dpdy,NORMAL);
		vec3 r2=cross(NORMAL,dpdx);
		float determinant=dot(dpdx,r1);
		NORMAL=normalize(NORMAL-sign(determinant)*(dFdx(cobble_height)*r1+dFdy(cobble_height)*r2)/max(abs(determinant),.00001));
	}
	if (dot(relief_world_grad, relief_world_grad) > 1e-8) {
		NORMAL=relief_apply_world_grad(NORMAL, VIEW_MATRIX, relief_world_grad);
	}
	AO=ground_ao;
	AO_LIGHT_AFFECT=0.50;
}
