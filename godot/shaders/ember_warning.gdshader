shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled;
uniform float progress = 0.0;
uniform vec2 aim = vec2(0.,1.);
uniform bool cone = false;
uniform bool impact = false;
varying vec2 ground;
void vertex(){ ground = VERTEX.xz; }
void fragment(){
	vec2 p = ground;
	float r = length(p);
	if (r>1.) discard;
	float facing = dot(p/max(r,.0001),aim);
	if(cone && facing<.40) discard;
	float rim = smoothstep(.947,.966,r);
	if(cone) rim=max(rim,1.-smoothstep(.40,.43,facing));
	float sweep = 1.-smoothstep(.01,.055,abs(r-progress));
	float sparks = pow(max(0.,cos(atan(p.y,p.x)*24.)),10.)*step(.87,r);
	vec3 c = mix(vec3(1.,.095,.008),vec3(1.,.74,.21),max(rim,sweep));
	ALBEDO = c;
	EMISSION = c * 1.25;
	ALPHA = impact ? (sweep+.31)*(1.-progress) : min(.95,.115+.175*progress+.62*rim+.44*sweep+sparks);
}
