shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "res://shaders/water_ripples.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform float ripple_strength : hint_range(0.0, 0.4) = 0.10;
uniform vec3 shallow_color : source_color = vec3(0.24, 0.43, 0.37);
uniform vec3 deep_color : source_color = vec3(0.035, 0.19, 0.18);
varying vec3 world_pos;
uniform vec4 breach_wave = vec4(0.0); // World XZ, leading radius, strength

uniform vec4 walk_waves[4];
uniform vec4 waist_waves[2];

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}
float waves(vec2 p) {
	// Crossing wind ripples; a lake has no river-shaped directional current.
	float broad = noise(p * vec2(1.6, 1.3) - vec2(TIME * 0.12, TIME * 0.07));
	float fine = noise(p * vec2(4.5, 3.5) + vec2(TIME * 0.09, -TIME * 0.13) + vec2(8.3));
	return broad * 0.65 + fine * 0.35;
}
// Scale the crest width and spacing without moving the impact with the creature.
void add_lake_wave(inout vec4 ripple, vec2 pos, float h, vec4 wave, float size_factor) {
	if (wave.w <= 0.0) { return; }
	vec2 offset = pos - wave.xy;
	float radius = length(offset);
	float behind = (wave.z - radius) / size_factor + (h - 0.5) * 0.55;
	if (behind < -1.6 || behind > 9.0) { return; }
	float envelope = smoothstep(-1.6, -0.25, behind)
		* (1.0 - smoothstep(0.0, 9.0, behind))
		* smoothstep(1.0, 2.8, radius / size_factor) * wave.w;
	float phase = behind * 1.85;
	float crest = cos(phase) * envelope;
	ripple.xy += offset / max(radius, 0.01) * sin(phase) * envelope * 0.88;
	ripple.z += crest * 0.72;
	ripple.w += max(crest, 0.0) * 1.35;
}

global uniform vec4 nova_wave;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (waves(world_pos.xz) - 0.5) * 0.012 + sample_water_ripple_vertex(world_pos.xz, 0.075);
}
void fragment() {
	float h = waves(world_pos.xz);
	float dx = (waves(world_pos.xz + vec2(0.035, 0.0)) - h) / 0.035;
	float dz = (waves(world_pos.xz + vec2(0.0, 0.035)) - h) / 0.035;
	vec4 swim_rip = sample_water_ripple_data(world_pos.xz);
	add_lake_wave(swim_rip, world_pos.xz, h, breach_wave, 1.0);
	add_lake_wave(swim_rip, world_pos.xz, h, nova_wave, 0.53);
	for (int i = 0; i < 2; i++) {
		add_lake_wave(swim_rip, world_pos.xz, h, waist_waves[i], 0.72);
	}
	for (int i = 0; i < 4; i++) {
		add_lake_wave(swim_rip, world_pos.xz, h, walk_waves[i], 0.42);
	}
	float swim_foam = compute_water_ripple_foam(world_pos.xz, swim_rip, TIME);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(-dx * ripple_strength - swim_rip.x * 0.56, 1.0, -dz * ripple_strength - swim_rip.y * 0.56));
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV, raw_depth) * 2.0 - 1.0;
	vec4 background = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float thickness = max(0.0, -background.z / background.w + VERTEX.z);
	float absorption = 1.0 - exp(-thickness * 0.75);
	// A narrow, broken contact band rather than foam over the entire lake.
	float contact = (1.0 - smoothstep(0.04, 0.30, thickness)) * smoothstep(0.005, 0.035, thickness);
	float foam_noise = noise(world_pos.xz * 3.0 - vec2(TIME * 0.12, TIME * 0.07));
	float foam = clamp(max(contact * smoothstep(0.56, 0.82, foam_noise) * 0.18, swim_foam * 0.48), 0.0, 0.82);
	vec3 base_col = mix(shallow_color, deep_color, absorption) * (0.92 + h * 0.16);
	base_col = base_col * (1.0 + max(swim_rip.z, 0.0) * 0.20 - max(-swim_rip.z, 0.0) * 0.14) + vec3(0.04, 0.10, 0.09) * max(swim_rip.z, 0.0);
	ALBEDO = mix(base_col, vec3(0.76, 0.86, 0.82), foam);
	METALLIC = 0.0;
	SPECULAR = 0.72;
	ROUGHNESS = clamp(mix(0.18 - clamp(length(swim_rip.xy) * 0.25, 0.0, 0.08), 0.32, foam), 0.08, 0.40);
	ALPHA = clamp(0.28 + absorption * 0.62 + foam * 0.70, 0.28, 0.94);
}
