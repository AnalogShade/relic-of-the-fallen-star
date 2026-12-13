shader_type spatial;
// World-space triplanar PBR desert sandstone shader for realistic sculpted desert & oasis boulders.
// Uses the project's existing 1024x1024 desert_rock_v1 albedo & OpenGL normal map.

uniform float tile_meters : hint_range(1.0, 8.0) = 3.0;
uniform float normal_strength : hint_range(0.0, 2.5) = 1.25;
uniform vec3 sand_dust_color : source_color = vec3(0.70, 0.54, 0.34);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 w_pos;
varying vec3 w_norm;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 wn = normalize(w_norm);
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.0001);
	vec3 p = w_pos / tile_meters;

	vec3 alb = texture(albedo_tex, p.zy).rgb * w.x
		+ texture(albedo_tex, p.xz).rgb * w.y
		+ texture(albedo_tex, p.xy).rgb * w.z;

	float macro = noise2(w_pos.xz * 0.24 + vec2(w_pos.y * 0.3, 4.7));
	alb *= mix(0.84, 1.12, macro);

	// Subtle windblown desert sand dusting on upward-facing boulder tops
	float top_dust = smoothstep(0.52, 0.88, wn.y) * mix(0.20, 0.52, noise2(w_pos.xz * 0.65));
	alb = mix(alb, sand_dust_color, top_dust);

	vec3 nx = texture(normal_tex, p.zy).rgb * 2.0 - 1.0;
	vec3 ny = texture(normal_tex, p.xz).rgb * 2.0 - 1.0;
	vec3 nz = texture(normal_tex, p.xy).rgb * 2.0 - 1.0;
	vec3 world_pert = vec3(0.0, nx.y, nx.x) * w.x
		+ vec3(ny.x, 0.0, ny.y) * w.y
		+ vec3(nz.x, nz.y, 0.0) * w.z;
	vec3 view_pert = mat3(VIEW_MATRIX) * (world_pert * normal_strength);
	view_pert -= NORMAL * dot(NORMAL, view_pert);
	NORMAL = normalize(NORMAL + view_pert);

	ALBEDO = alb;
	ROUGHNESS = mix(0.86, 0.96, top_dust * 0.6 + macro * 0.4);
	SPECULAR = 0.28;
}
