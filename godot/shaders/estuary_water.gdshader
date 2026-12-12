shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "res://shaders/water_ripples.gdshaderinc"

uniform sampler2D banks : filter_linear, repeat_disable;
uniform sampler2D terrain_heightmap : filter_linear, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec2 z_limits = vec2(88.0, 160.0);
uniform vec4 heightmap_rect = vec4(-34.0, 88.0, 70.0, 96.0);
uniform float current_speed : hint_range(0.0, 2.0) = 0.65;
uniform float ripple_strength : hint_range(0.0, 0.4) = 0.13;
uniform vec3 shallow_color : source_color = vec3(0.24, 0.43, 0.37);
uniform vec3 deep_color : source_color = vec3(0.035, 0.19, 0.18);

varying vec3 world_pos;
varying mat3 world_to_view;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	for (int i = 0; i < 3; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(13.7, 7.3);
		a *= 0.48;
	}
	return v;
}

float shore_sample(float x) {
	return 151.0 + 6.0 * sin(x * 0.035) + 3.0 * sin(x * 0.079 + 0.8);
}

float shore(float x) {
	// Identical to ocean.gdshader so coastline & offshore wave phase match exactly.
	float a = floor(x);
	float b = a + 1.0;
	return mix(shore_sample(a), shore_sample(b), clamp(x - a, 0.0, 1.0));
}

float river_center_at(float z) {
	float t = clamp((z - z_limits.x) / (z_limits.y - z_limits.x), 0.0, 1.0);
	return texture(banks, vec2(t, 0.5)).r;
}

float river_width_at(float z) {
	float t = clamp((z - z_limits.x) / (z_limits.y - z_limits.x), 0.0, 1.0);
	return texture(banks, vec2(t, 0.5)).g;
}

vec2 flow_coords(vec2 p) {
	float center = river_center_at(p.y);
	return vec2(p.x - center, p.y);
}

// Identical to stream_water.gdshader so z = 88.0 is pixel-continuous.
float river_waves(vec2 p) {
	vec2 q = flow_coords(p);
	q.y -= TIME * current_speed;
	float broad = noise(q * vec2(2.0, 1.6));
	float fine = noise(q * vec2(5.5, 3.8) + vec2(8.3, -TIME * 0.19));
	return broad * 0.65 + fine * 0.35;
}

// Soft organic swirling eddy: gentle differential twist + broken spiral foam curls (no harsh rings).
void eval_vortex(
	vec2 p,
	vec2 center,
	float radius,
	float twist,
	float spin_dir,
	float phase_offset,
	inout vec2 warped,
	inout float spiral_foam,
	inout float vortex_energy
) {
	vec2 d = p - center;
	float dist = length(d);
	float rn = dist / radius;
	float falloff = exp(-rn * rn * 1.55);
	if (falloff < 0.008) {
		return;
	}

	// Smooth, natural swirl distortion (avoids tight concentric aliasing).
	float angle = spin_dir * (twist * falloff + TIME * 0.42 * falloff);
	float ca = cos(angle);
	float sa = sin(angle);
	vec2 rel = warped - center;
	warped = center + vec2(ca * rel.x - sa * rel.y, sa * rel.x + ca * rel.y);

	// Organic spiral foam arms broken up with domain-warped fBm so they read as frothy curls.
	vec2 rot_d = vec2(ca * d.x - sa * d.y, sa * d.x + ca * d.y);
	float organic = fbm(rot_d * 0.68 + vec2(phase_offset * 3.1, -TIME * 0.35));
	float fine_lace = fbm(rot_d * 1.85 - vec2(TIME * 0.25 * spin_dir, TIME * 0.4));
	float theta = atan(d.y, d.x);
	// Low radial frequency (2.9) + strong organic phase warp = natural sweeping river eddy!
	float swirl_phase = theta * 2.0 - spin_dir * (rn * 2.9 - TIME * 1.35 + phase_offset) + (organic - 0.5) * 4.2;
	float arm = sin(swirl_phase) * 0.5 + 0.5;
	float env = falloff * smoothstep(0.05, 0.28, rn) * (1.0 - smoothstep(0.78, 1.45, rn));
	float core_froth = exp(-pow((rn - 0.22) / 0.22, 2.0)) * smoothstep(0.38, 0.72, fine_lace);
	float curl = smoothstep(0.42, 0.84, arm * 0.65 + fine_lace * 0.55) * env;
	spiral_foam = max(spiral_foam, clamp(curl * 0.92 + core_froth * 0.48, 0.0, 1.0));
	vortex_energy = max(vortex_energy, falloff);
}

float surface_height(vec2 p, float dist_shore, float mouth_zone, out vec2 warped_p, out float spiral_foam, out float vortex_energy) {
	warped_p = p;
	spiral_foam = 0.0;
	vortex_energy = 0.0;

	if (mouth_zone > 0.002) {
		// Counter-rotating shear & confluence vortices placed at the real river-mouth eddies.
		eval_vortex(p, vec2(-5.5, 148.0), 4.6, 1.35, -1.0, 0.4, warped_p, spiral_foam, vortex_energy);
		eval_vortex(p, vec2(12.4, 152.2), 5.0, 1.40,  1.0, 1.8, warped_p, spiral_foam, vortex_energy);
		eval_vortex(p, vec2( 0.8, 154.5), 5.4, 1.45, -1.0, 3.0, warped_p, spiral_foam, vortex_energy);
		eval_vortex(p, vec2( 7.6, 156.8), 5.2, 1.35,  1.0, 4.3, warped_p, spiral_foam, vortex_energy);
		eval_vortex(p, vec2(10.5, 143.5), 3.8, 1.10,  1.0, 5.4, warped_p, spiral_foam, vortex_energy);
		eval_vortex(p, vec2( 3.2, 163.5), 6.0, 1.15, -1.0, 1.1, warped_p, spiral_foam, vortex_energy);
	}

	float h_river = river_waves(p);
	if (mouth_zone <= 0.002) {
		return h_river;
	}

	// Outward-fanning river ripples colliding with incoming ocean wavelets.
	vec2 mouth_origin = vec2(3.2, 142.0);
	vec2 rel = p - mouth_origin;
	vec2 radial_dir = normalize(rel + vec2(0.001, 0.001));
	vec2 out_flow = warped_p - radial_dir * (TIME * 0.95);
	float chop_out = fbm(out_flow * vec2(1.15, 1.05));

	// Incoming opposing wavelets moving landward (-Z) like the ocean swells.
	float swell_arg = dist_shore * 1.15 + TIME * 1.35 + sin(p.x * 0.40) * 0.7;
	float incoming = sin(swell_arg) * 0.5 + 0.5;
	float chop_in = fbm(warped_p * vec2(1.7, 1.5) + vec2(0.0, TIME * 1.05));

	float boil = chop_out * 0.46 + chop_in * 0.36 + incoming * 0.18;
	return mix(h_river, boil, mouth_zone);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_to_view = mat3(VIEW_MATRIX);

	float dist_shore = world_pos.z - shore(world_pos.x);
	float mouth_x = 1.0 - smoothstep(10.0, 22.0, abs(world_pos.x - 3.2));

	// Exact river ripple height at z = 88 -> exact ocean vertex swell offshore.
	float river_dy = (river_waves(world_pos.xz) - 0.5) * 0.012;
	float offshore = smoothstep(0.0, 22.0, dist_shore);
	float ocean_dy = (
		sin(world_pos.z * 0.18 + world_pos.x * 0.045 - TIME * 0.8) * 0.13 +
		sin(world_pos.x * 0.31 + TIME * 0.6) * 0.045
	) * offshore;

	// Non-negative lively cross-current chop at the mouth bar (never dips below Ocean!).
	float collision_env = exp(-pow((dist_shore - 3.0) / 8.5, 2.0)) * mouth_x;
	float chop_wave = (
		sin(world_pos.z * 1.05 + TIME * 1.55 + sin(world_pos.x * 0.55) * 1.1) * 0.5 + 0.5
	) * 0.6 + (
		sin(world_pos.x * 0.75 - world_pos.z * 0.55 - TIME * 1.8) * 0.5 + 0.5
	) * 0.4;
	float chop_dy = chop_wave * 0.042 * collision_env;

	// Strict positive clearance above the opaque Ocean sheet (dist_shore >= 0) -> zero bleed-through,
	// tapered smoothly to 0 right at shallow beach tips so shoreline contact stays flush with sand.
	vec2 vh_uv = clamp((world_pos.xz - heightmap_rect.xy) / heightmap_rect.zw, vec2(0.002), vec2(0.998));
	float v_true_depth = max(0.0, 0.045 - texture(terrain_heightmap, vh_uv).r);
	float base_dy = mix(river_dy, ocean_dy, smoothstep(-2.0, 0.5, dist_shore));
	float overlap_lift = 0.022 * smoothstep(-0.4, 1.4, dist_shore) * smoothstep(0.04, 0.35, v_true_depth);
	VERTEX.y += base_dy + chop_dy + overlap_lift + sample_water_ripple_vertex(world_pos.xz, 0.08);
}

void fragment() {
	float dist_shore = world_pos.z - shore(world_pos.x);
	float river_cx = river_center_at(world_pos.z);
	float river_hw = river_width_at(world_pos.z);

	// Distance-adaptive anti-aliasing (eliminates dark normal sparkles far away).
	float px = length(fwidth(world_pos.xz));
	float detail = 1.0 - smoothstep(0.18, 0.95, px);

	// Organic noise-warped plume & mouth masks.
	float shape_n = (fbm(world_pos.xz * 0.12 + vec2(3.1, -TIME * 0.04)) - 0.5) * 8.5;
	float fan_center = mix(river_cx, 3.0, smoothstep(136.0, 152.0, world_pos.z));
	float fan_half_w = mix(river_hw + 3.0, 18.0 + max(0.0, dist_shore) * 0.45, smoothstep(138.0, 164.0, world_pos.z));
	float lateral_mask = 1.0 - smoothstep(fan_half_w * 0.52, fan_half_w + 5.5, abs(world_pos.x - fan_center) + shape_n * 0.45);

	float mouth_zone = smoothstep(-15.0, -1.5, dist_shore + shape_n * 0.35) * (1.0 - smoothstep(15.0, 27.0, dist_shore + shape_n * 0.7)) * lateral_mask;
	float sea_blend = smoothstep(-5.0, 16.5, dist_shore + shape_n * 0.65);

	// Evaluate wave height + swirling vortices with anti-aliased finite differences.
	vec2 warped_p;
	float spiral_foam;
	float vortex_energy;
	float h = surface_height(world_pos.xz, dist_shore, mouth_zone, warped_p, spiral_foam, vortex_energy);

	vec2 wp_unused;
	float sf_unused;
	float ve_unused;
	float eps = mix(0.035, max(0.075, px * 0.85), smoothstep(115.0, 140.0, world_pos.z));
	float hx = surface_height(world_pos.xz + vec2(eps, 0.0), dist_shore, mouth_zone, wp_unused, sf_unused, ve_unused);
	float hz = surface_height(world_pos.xz + vec2(0.0, eps), dist_shore, mouth_zone, wp_unused, sf_unused, ve_unused);
	float dx = (hx - h) / eps;
	float dz = (hz - h) / eps;

	// Exact 0.13 ripple strength in upper estuary -> lively turbulent chop in mouth -> smooth ocean offshore.
	float mouth_rip = mix(ripple_strength, 0.22 * detail + 0.04, mouth_zone * 0.85 + vortex_energy * 0.25);
	float local_rip_strength = mix(mouth_rip, 0.045 * detail, smoothstep(14.0, 25.0, dist_shore));
	vec4 swim_rip = sample_water_ripple_data(world_pos.xz);
	float swim_foam = compute_water_ripple_foam(world_pos.xz, swim_rip, TIME);
	NORMAL = normalize(world_to_view * vec3(-dx * local_rip_strength - swim_rip.x * 0.56, 1.0, -dz * local_rip_strength - swim_rip.y * 0.56));

	// Depth: exact depth_texture in estuary (identical to stream_water.gdshader at z = 88),
	// smoothly transitioning to baked terrain depth before crossing z = shore(x).
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV, raw_depth) * 2.0 - 1.0;
	vec4 background = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float screen_thickness = max(0.0, -background.z / background.w + VERTEX.z);

	vec2 h_uv = clamp((world_pos.xz - heightmap_rect.xy) / heightmap_rect.zw, vec2(0.002), vec2(0.998));
	float bed_y = texture(terrain_heightmap, h_uv).r;
	float true_depth = max(0.0, 0.045 - bed_y);
	float depth_switch = smoothstep(-7.5, -1.2, dist_shore);
	float thickness = mix(screen_thickness, true_depth * 1.55, depth_switch);
	float absorption = 1.0 - exp(-thickness * 0.75);

	// Base water color: exact stream_water.gdshader -> aerated emerald-teal boil -> coastal ocean.
	vec3 river_albedo = mix(shallow_color, deep_color, absorption) * (0.92 + h * 0.16);
	float ocean_deep = smoothstep(3.0, 100.0, max(0.0, dist_shore));
	vec3 ocean_shallow = vec3(0.035, 0.36, 0.35);
	vec3 ocean_deep_col = vec3(0.018, 0.095, 0.18);
	vec3 ocean_albedo = mix(ocean_shallow, ocean_deep_col, ocean_deep);

	vec3 boil_tint = vec3(0.10, 0.33, 0.32) * (0.92 + h * 0.16);
	vec3 water_col = mix(river_albedo, ocean_albedo, sea_blend);
	water_col = mix(water_col, boil_tint, mouth_zone * 0.42);
	water_col = water_col * (1.0 + max(swim_rip.z, 0.0) * 0.22 - max(-swim_rip.z, 0.0) * 0.14) + vec3(0.05, 0.14, 0.14) * max(swim_rip.z, 0.0);

	// --- LAYERED REALISTIC FOAM (rich whitewater + swirling eddies hiding the junction) ---
	// 1) Exact stream_water.gdshader bank edge foam in upper/mid estuary.
	vec2 q = flow_coords(world_pos.xz);
	float edge = smoothstep(0.78, 1.0, abs(q.x) / max(river_hw, 0.25)) * (1.0 - smoothstep(134.0, 146.0, world_pos.z));
	float river_foam_n = noise(q * vec2(4.0, 2.5) - vec2(0.0, TIME * current_speed));
	float river_bank_foam = edge * smoothstep(0.58, 0.82, river_foam_n) * 0.24;

	// 2) Soft lacy shoreline foam hugging the sealed curved mouth corners & shallow sandbanks.
	//    Uses pixel-exact depth_texture inside the estuary -> smoothly switches to true_depth at shore.
	float corner_zone = smoothstep(126.0, 140.0, world_pos.z) * (1.0 - smoothstep(1.5, 6.0, dist_shore));
	float contact_depth = mix(screen_thickness, true_depth, depth_switch);
	float shallow_contact = (1.0 - smoothstep(0.02, 0.28, contact_depth)) * smoothstep(0.002, 0.035, contact_depth);
	float shore_lace = fbm(world_pos.xz * 1.9 - vec2(0.0, TIME * 0.5));
	float corner_foam = corner_zone * shallow_contact * smoothstep(0.36, 0.74, shore_lace) * 0.68;

	// 3) Abundant frothy whitewater across the mouth collision bar (spans dist_shore = -5..+12).
	vec2 boil_uv = warped_p * 0.62 - vec2(0.0, TIME * 0.55);
	float boil_n1 = fbm(boil_uv * 1.05);
	float boil_n2 = fbm(warped_p * 1.65 + vec2(boil_n1 * 2.4, -TIME * 0.78));
	float lace_web = fbm(warped_p * 3.1 + vec2(boil_n2 * 1.8, -TIME * 0.92));
	float surge_wave = sin(dist_shore * 1.35 + TIME * 1.35 + sin(world_pos.x * 0.42) * 0.85) * 0.5 + 0.5;

	float bar_env = exp(-pow((dist_shore - 2.4) / 8.8, 2.0)) * lateral_mask;
	float boil_density = boil_n1 * 0.40 + boil_n2 * 0.36 + lace_web * 0.24 + surge_wave * 0.22;
	float bar_foam = bar_env * smoothstep(0.42, 0.84, boil_density) * 0.86;

	// 4) Swirling vortex foam ribbons (creamy organic eddies).
	float vortex_foam = spiral_foam * mouth_zone * (0.62 + 0.38 * boil_n2) * 0.88;

	// 5) Outflow foam plumes streaming & breaking into frothy trails out into the ocean waves.
	vec2 jet_uv = vec2((world_pos.x - fan_center) * 0.55, world_pos.z * 0.24 - TIME * 0.48);
	float streak_n = fbm(jet_uv * 1.9 + vec2(boil_n1 * 1.6, 0.0));
	float jet_env = smoothstep(-2.5, 3.5, dist_shore) * (1.0 - smoothstep(10.0, 24.5, dist_shore + shape_n * 0.85)) * lateral_mask;
	float streak_foam = jet_env * smoothstep(0.46, 0.78, streak_n * 0.70 + lace_web * 0.38) * 0.72;

	// Flanking coastal shore wash outside the mouth so corners join beach waves seamlessly.
	float beach_side = smoothstep(10.0, 17.5, abs(world_pos.x - 3.0));
	float beach_wave = sin(dist_shore * 2.4 - TIME * 1.5 + sin(world_pos.x * 0.7) * 0.3) * 0.5 + 0.5;
	float beach_wash = beach_side * (1.0 - smoothstep(0.0, 2.8, max(0.0, dist_shore))) * smoothstep(0.45, 0.8, beach_wave) * smoothstep(-0.8, 0.1, dist_shore) * 0.42;

	float total_foam = clamp(
		max(max(max(river_bank_foam, corner_foam), max(max(bar_foam, vortex_foam), max(streak_foam, beach_wash))), swim_foam * 0.52),
		0.0,
		0.92
	);

	// Creamy natural seafoam tint (rich contrast inside swirling eddies without sun blow-out).
	vec3 foam_base = mix(vec3(0.72, 0.80, 0.73), vec3(0.78, 0.87, 0.85), smoothstep(130.0, 145.0, world_pos.z));
	vec3 foam_crest = vec3(0.88, 0.93, 0.92);
	vec3 foam_col = mix(foam_base, foam_crest, smoothstep(0.50, 0.88, total_foam));

	ALBEDO = mix(water_col, foam_col, total_foam);
	METALLIC = mix(0.0, 0.12 * (1.0 - total_foam), sea_blend);
	SPECULAR = mix(0.65, 0.46, sea_blend * 0.5 + total_foam * 0.5);
	ROUGHNESS = mix(mix(0.16, 0.24, sea_blend), 0.48, total_foam);

	// --- SEAMLESS ALPHA & PLUME FEATHERING ---
	float river_alpha = clamp(0.28 + absorption * 0.62 + river_bank_foam, 0.28, 0.93);
	float mouth_solid = smoothstep(-5.5, -0.3, dist_shore) * (1.0 - smoothstep(6.0, 17.0, dist_shore));
	float base_alpha = clamp(max(river_alpha, mix(river_alpha, 0.96, mouth_solid)) + total_foam * 0.52, 0.28, 0.98);

	float offshore_fade = 1.0 - smoothstep(9.0, 23.5, dist_shore + shape_n * 0.85);
	float side_beach_fade = 1.0 - smoothstep(1.0, 7.5, dist_shore);
	float outer_env = mix(side_beach_fade, offshore_fade, lateral_mask);

	float x_guard = smoothstep(-28.5, -21.0, world_pos.x) * (1.0 - smoothstep(23.0, 30.5, world_pos.x));
	float over_ocean = smoothstep(0.0, 1.2, dist_shore);
	float feather = mix(1.0, outer_env * x_guard, over_ocean);
	float beach_landward_guard = mix(1.0, x_guard, smoothstep(138.0, 145.0, world_pos.z));

	float foam_linger = clamp(total_foam * (1.0 - smoothstep(16.0, 26.0, dist_shore + shape_n * 0.85)) * lateral_mask * x_guard, 0.0, 0.92);
	ALPHA = clamp(max(base_alpha * feather * beach_landward_guard, foam_linger * over_ocean), 0.0, 0.98);
}
