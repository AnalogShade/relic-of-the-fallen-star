shader_type spatial;
render_mode cull_disabled;

// Vertices store the path length in UV2.x. UV2.y separates bark, leaves and sap.
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bark_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bark_roughness : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wave = -1.0;
uniform float strength = 0.0;
uniform float breeze = 1.0;

void vertex() {
	if (UV2.y > 0.5 && UV2.y < 1.5) {
		vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.xz += vec2(0.012,0.008) * UV.y * UV.y * breeze *
			(sin(p.z * 2.6 + TIME * 1.7) + 0.4 * sin(p.x * 4.0 + TIME * 3.2));
	}
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.87;
	float distance_to_wave = wave - UV2.x;
	float glow = strength * (1.0 - smoothstep(0.0,0.34,abs(distance_to_wave)));
	if (UV2.y < 0.5) {
		ALBEDO *= texture(bark,UV).rgb * vec3(0.88,0.99,1.15);
		ROUGHNESS = texture(bark_roughness,UV).r;
		// These procedural roots have UVs but no tangent array. Derive the
		// local frame here so the adjoining leaf strips stay untouched.
		vec3 a = cross(dFdy(VERTEX), NORMAL);
		vec3 b = cross(NORMAL, dFdx(VERTEX));
		vec3 tangent = a*dFdx(UV.x) + b*dFdy(UV.x);
		vec3 across = a*dFdx(UV.y) + b*dFdy(UV.y);
		float scale = inversesqrt(max(max(dot(tangent,tangent),dot(across,across)),1e-15));
		vec2 grain = texture(bark_normal,UV).rg*2.0-1.0;
		NORMAL = normalize(NORMAL + (tangent*grain.x - across*grain.y)*scale*0.74);
	} else if (UV2.y < 1.5) {
		float thread = 1.0-smoothstep(0.01,0.07,abs(UV.x-0.5));
		float veins = pow(max(0.0,cos(48.0 * (UV.y - 0.34*abs(UV.x-0.5)))),14.0);
		ALBEDO *= 0.76 + 0.38*UV.y + thread*0.36 + 0.13*veins;
		BACKLIGHT = ALBEDO*0.55;
		EMISSION = vec3(0.32,0.58,0.28)*glow*(thread+0.35) + ALBEDO*0.055;
	} else {
		ALBEDO *= 0.54 + 0.32 * texture(bark,UV).r;
		EMISSION = mix(vec3(0.27,0.85,0.64),vec3(1.0,0.73,0.34),UV2.x) * (0.035 + 2.35*glow);
	}
}
