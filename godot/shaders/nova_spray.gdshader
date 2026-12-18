shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float radius;
uniform float age;
uniform float fade;
uniform float phase;
uniform bool palm = false;
varying float star;
varying float intensity;

void vertex(){
	vec3 p = vec3(0.0);
	vec2 size = vec2(0.68);
	star = 1.0;
	intensity = fade;
	if (!palm) {
		float n = float(INSTANCE_ID);
		float seed = fract(n*0.75487766);
		float life = fract(seed + age*1.92);
		float angle = n*2.399963+phase + 0.34*age;
		float span = min(1.0,radius*0.34);
		float dist = radius + span*(0.64 - 2.4*life);
		float lift = fract(0.61803*n+0.35);
		p = vec3(cos(angle)*dist, 0.21 + span*(0.28 + 5.3*lift*life*(1.0-life)),sin(angle)*dist);
		star = step(0.97,seed);
		size = mix(vec2(0.021,0.078)*(0.48+lift), vec2(0.26),star);
		intensity *= span * smoothstep(0.0,0.23,life)*(1.0-smoothstep(0.42,1.0,life));
	}
	vec3 center = (MODELVIEW_MATRIX*vec4(p,1.0)).xyz;
	intensity *= smoothstep(0.8,2.7,-center.z);
	vec2 local = VERTEX.xy*size;
	if (star < 0.5) local.x += local.y*clamp(center.x,-4.0,4.0)*0.26;
	POSITION = PROJECTION_MATRIX*vec4(center+vec3(local,0.0),1.0);
}
void fragment(){
	vec2 p = abs(UV*2.0-1.0);
	float r = length(p);
	float rays = max(0.0,1.0-8.0*p.x*p.y-r);
	float halo = max(0.0,1.0-r);
	ALBEDO = (palm || star < 0.5) ? vec3(0.36,1.0,1.0) : vec3(1.0,0.69,0.27);
	ALPHA = intensity * (halo*halo*(palm ? 1.0 : 0.68)+star*rays*rays*1.8);
}
