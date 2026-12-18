shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform sampler2D wisps : source_color, filter_linear_mipmap, repeat_disable;
uniform float age;
uniform float fade;
uniform float side;
varying vec2 flow;
void vertex(){
	float t = UV.x;
	vec3 hand = MODEL_MATRIX[3].xyz;
	vec3 across = normalize(MODEL_MATRIX[0].xyz) * side;
	float reach = clamp(age*12.5-0.78,0.0,3.6);
	float curve = sin(t*PI);
	vec3 p = hand + across*t*reach;
	p.y += t*(0.23+0.6*sin(3.7*t-age*10.0))+(0.5-UV.y)*(0.12+0.64*t);
	p += normalize(MODEL_MATRIX[2].xyz)*curve*0.47;
	flow = vec2(0.14+0.68*t,UV.y + 0.12*sin(6.0*t-11.0*age));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p,1.0);
}
void fragment(){
	vec4 w = texture(wisps,flow);
	float line = 1.0-smoothstep(0.03,0.46,abs(UV.y-0.5));
	ALBEDO = vec3(0.08,0.82,1.0)+w.rgb*0.32;
	ALPHA = fade*w.a*line*(0.24+0.72*w.g)*(1.0-smoothstep(0.56,1.0,UV.x));
}
