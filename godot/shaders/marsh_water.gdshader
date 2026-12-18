shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
#include "res://shaders/water_ripples.gdshaderinc"
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 warning = vec4(0.0);
varying vec3 pos;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	VERTEX.y+=sample_water_ripple_vertex(pos.xz,0.12);
}
void fragment(){
	vec2 p=pos.xz;
	vec4 wake=sample_water_ripple_data(p);
	vec2 chop=texture(ripples,p*0.23+TIME*vec2(0.007,0.009)).rg
		+texture(ripples,p.yx*0.49+TIME*vec2(0.012,-0.006)).gr-1.0;
	vec2 tilt=chop*0.34+wake.xy*1.65;
	float d=length(p-warning.xy);
	float ring=warning.w*(1.0-smoothstep(0.018,0.083,abs(d-warning.z+chop.x*0.1)));
	vec3 normal=normalize(vec3(tilt.x,1.0,tilt.y));
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.0)).xyz);
	float fres=pow(1.0-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float stain=_wr_noise(p*0.82+chop*0.19)*0.73+_wr_noise(p*5.3+chop*0.32)*0.27;
	float froth=compute_water_ripple_foam(p,wake,TIME);
	vec3 peat=mix(vec3(0.055,0.038,0.024),vec3(0.117,0.079,0.037),stain);
	ALBEDO=peat+vec3(0.74,0.55,0.29)*(froth+abs(wake.z)*0.33);
	ROUGHNESS=0.47+0.11*stain;
	SPECULAR=0.0;
	EMISSION=peat*0.60+vec3(0.029,0.032,0.043)+vec3(0.165,0.175,0.18)*fres+vec3(0.4,0.32,0.19)*(length(wake.xy)+abs(wake.z)*0.38)+vec3(1.0,0.18,0.026)*ring;
}
