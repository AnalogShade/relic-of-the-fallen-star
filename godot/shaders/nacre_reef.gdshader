shader_type spatial;

// A single mipmapped tile adds grain across curved surfaces without UV seams.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 pos;
varying vec3 norm;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(0.55));
	}
}

float pores(vec3 p, vec3 w) {
	return dot(w, vec3(texture(grain, p.yz).r, texture(grain, p.xz).r, texture(grain, p.xy).r));
}

void fragment() {
	float fade = 1.0 - smoothstep(7.0, 24.0, length(VERTEX));
	vec3 pigment = COLOR.rgb;
	float stone = 1.0 - smoothstep(0.22, 0.43, max(max(pigment.r,pigment.g),pigment.b));
	ALBEDO = pigment;
	ROUGHNESS = mix(0.55, 0.82, stone);
	SPECULAR = 0.24;
	if (fade > 0.0) {
		vec3 w = norm * norm;
		w *= w;
		w /= max(w.x + w.y + w.z, 0.001);
		float broad = pores(pos * vec3(0.34,0.85,0.34), w) - 0.5;
		float fine = pores(pos * 1.7, w) - 0.5;
		float relief = (broad * 0.62 + fine * 0.38) * (0.48 + stone);
		ALBEDO *= 1.0 + relief * fade;
		// Surface gradients keep the lighting consistent on the lips and inside the cups.
		vec3 a = cross(dFdy(VERTEX), NORMAL);
		vec3 b = cross(NORMAL, dFdx(VERTEX));
		float det = dot(dFdx(VERTEX), a);
		vec3 grad = a*dFdx(relief) + b*dFdy(relief);
		if (abs(det) > 0.0000001) {
			NORMAL = normalize(NORMAL - fade * 0.013 * grad / det);
		}
	}
}
