shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform sampler2D crest : source_color, filter_linear_mipmap, repeat_disable;
uniform float radius;
uniform float age;
uniform float fade;
uniform float phase;
varying vec2 flow;
varying float weight;

void vertex(){
	float a = UV.x * TAU;
	float h = 1.0 - UV.y;
	float t = age * 4.5;
	float rise = smoothstep(0.0, 2.7, radius);
	float swell = sin(5.0*a + phase - t)*0.21 + sin(9.0*a + t)*0.14 + sin(17.0*a - t)*0.055;
	float lean = h*h*(0.70 + swell*0.36);
	float reach = min(1.0, radius*0.33);
	float front = radius + reach*(swell*0.24 + 0.026*sin(22.0*a+t)
		- 1.38*pow(1.0-h, 2.0) + lean);
	// Lower the far crest in the sightline from the player to the target.
	vec3 radial = vec3(cos(a),0.0,sin(a));
	float forward = dot(radial, -INV_VIEW_MATRIX[2].xyz);
	float sight = smoothstep(0.77,0.98,forward);
	float height = (0.26 + 1.54*rise) * (1.0 + swell) * (0.40+0.60*fade);
	VERTEX = radial*front;
	VERTEX.y = -0.16 + h*height*(0.48+0.52*h)*(1.0-0.54*sight);
	flow = vec2(4.0*UV.x + phase + 0.053*sin(a*3.0+t) - age*0.32 + h*swell*0.18,
		UV.y + h*0.038*sin(13.0*a + t + 4.0*h));
	weight = smoothstep(0.02,0.28,h)*smoothstep(0.0,0.07,UV.y)*fade*(1.0-0.32*sight);
}

void fragment(){
	// Crossfade the mismatched ends of the painted strip, including mip gradients.
	float u = fract(flow.x);
	vec2 du = dFdx(flow);
	vec2 dv = dFdy(flow);
	vec4 paint = textureGrad(crest, vec2(0.08 + 0.81*u, flow.y),du,dv);
	if (u < 0.13) {
		vec4 tail = textureGrad(crest, vec2(0.89 + 0.81*u,flow.y),du,dv);
		paint = mix(tail,paint,smoothstep(0.0,0.13,u));
	}
	float glint = smoothstep(0.25,0.92,paint.g);
	ALBEDO = paint.rgb*vec3(0.85,1.0,1.02);
	EMISSION = paint.rgb*glint*0.32 + vec3(0.0,0.04,0.055)*paint.g;
	ALPHA = paint.a * weight * smoothstep(1.1,3.5,-VERTEX.z) * 0.94;
}
