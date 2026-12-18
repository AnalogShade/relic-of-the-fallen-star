shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Patina on the post caps, banner rods and heraldry.
uniform sampler2D weather : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool fabric = false;
uniform bool gate_trim = false;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
	// Keep the two gate banners, their rods and their stars together, clear
	// of the raised masonry. The other banners share these same surfaces.
	if (gate_trim && VERTEX.x > -201.0) {
		VERTEX += vec3(0.085, 0.0, 0.031);
	}
}

void fragment() {
	vec2 uv = vec2(local_pos.x + local_pos.z, local_pos.y - local_pos.x * 0.48);
	float stain = texture(weather, uv * 0.22).g;
	float grain = texture(weather, uv * 1.87).g;
	if (fabric) {
		float fold = sin((local_pos.z + local_pos.x * 0.42) * 22.0 + stain * 0.9);
		ALBEDO = vec3(0.135, 0.37, 0.47) * (0.81 + 0.34 * grain + 0.105 * fold);
		ROUGHNESS = 0.87;
		SPECULAR = 0.2;
	} else {
		float patina = smoothstep(0.42, 0.87, stain * 0.7 + grain * 0.3);
		ALBEDO = mix(vec3(0.78, 0.62, 0.30), vec3(0.32, 0.21, 0.076), patina);
		ALBEDO *= 0.82 + 0.36 * grain;
		METALLIC = 0.73 - 0.19 * patina;
		ROUGHNESS = 0.31 + 0.24 * patina + 0.15 * grain;
	}
}
