shader_type spatial;
// Localized ankle-height (~0.35-0.46m / ~1 ft) drifting ground mist for the Evil Forest.
// Properly handles OpenGL Compatibility AND Vulkan Forward+ depth reconstruction so
// Nael's boots & ankles softly sink into rolling ashen fog bands without hard seams.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;
uniform vec4 mist_color : source_color = vec4(0.68, 0.72, 0.76, 0.38);
uniform float thickness : hint_range(0.05, 1.2) = 0.58;
uniform float layer_phase : hint_range(0.0, 40.0) = 0.0;
uniform float layer_height_factor : hint_range(0.0, 1.0) = 1.0;
uniform float soft_fade_dist : hint_range(0.05, 1.2) = 0.24;

varying vec3 world_pos;
varying float view_dist;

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

float fbm(vec2 p) {
	float v = 0.0;
	v += noise2(p) * 0.55;
	v += noise2(p * 2.13 + vec2(4.7, -3.1)) * 0.30;
	v += noise2(p * 4.41 + vec2(-7.2, 6.4)) * 0.15;
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	view_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	// Organic warped radial falloff inside each localized mist pocket
	vec2 uv_centered = UV * 2.0 - 1.0;
	float edge_warp = (noise2(world_pos.xz * 0.20 + vec2(layer_phase * 1.7, -layer_phase)) - 0.5) * 0.40;
	float radial = length(uv_centered) + edge_warp;
	float pocket_mask = 1.0 - smoothstep(0.28, 0.96, radial);

	// Counter-drifting wispy fBM tendrils with clearings inside the mist
	vec2 drift_a = vec2(TIME * 0.18, -TIME * 0.10);
	vec2 drift_b = vec2(-TIME * 0.09, TIME * 0.14);
	float wisp_a = fbm(world_pos.xz * 0.24 + drift_a + vec2(layer_phase * 3.1, layer_phase));
	float wisp_b = fbm(world_pos.xz * 0.52 + drift_b - vec2(layer_phase, layer_phase * 2.3));
	float wisps = smoothstep(0.22, 0.74, wisp_a * 0.62 + wisp_b * 0.38);

	// Renderer-aware soft depth feathering where mist meets ground, rocks, or Nael's boots
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_depth * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
#endif
	vec4 scene_view = INV_PROJECTION_MATRIX * ndc;
	scene_view.xyz /= max(scene_view.w, 0.0001);
	float depth_diff = max(0.0, (-scene_view.z) - (-VERTEX.z));
	float soft_intersect = smoothstep(0.01, soft_fade_dist, depth_diff);

	// Fade cleanly at far distance to keep vistas crisp and performance high
	float dist_fade = 1.0 - smoothstep(55.0, 100.0, view_dist);

	ALBEDO = mist_color.rgb;
	ROUGHNESS = 1.0;
	EMISSION = mist_color.rgb * 0.16;
	ALPHA = clamp(mist_color.a * thickness * layer_height_factor * pocket_mask * wisps * soft_intersect * dist_fade, 0.0, 0.72);
}
