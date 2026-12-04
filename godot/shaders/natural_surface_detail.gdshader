shader_type spatial;

// Keep the existing palette and faceted mesh; add crisp PBR bark relief on trunks
// and retain procedural surface variations on natural stones & moss.
uniform vec4 base_color : source_color = vec4(0.3, 0.25, 0.15, 1.0);
uniform float base_roughness : hint_range(0.0, 1.0) = 0.9;
uniform float base_specular : hint_range(0.0, 1.0) = 0.2;
uniform int detail_kind = 0; // 0: bark, 1: stone, 2: existing moss.
uniform bool use_vertex_color = false;

// Derived PBR bark relief (used when detail_kind == 0 && bark_textures_enabled).
uniform bool bark_textures_enabled = false;
uniform float bark_tile_width : hint_range(0.3, 6.0) = 1.35;
uniform float bark_tile_height : hint_range(0.5, 8.0) = 2.40;
uniform float bark_albedo_strength : hint_range(0.0, 1.0) = 0.24;
uniform float bark_normal_strength : hint_range(0.0, 3.5) = 0.60;
uniform float bark_ao_strength : hint_range(0.0, 1.0) = 0.19;
uniform float bark_mean_luma = 0.157394;
uniform float bark_mean_luma_srgb = 0.395754;
uniform sampler2D bark_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_relief : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 detail_world_position;
varying vec3 detail_world_normal;
varying vec3 detail_view_position;

float surface_hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float surface_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(surface_hash(cell), surface_hash(cell + vec3(1,0,0)), f.x),
			mix(surface_hash(cell + vec3(0,1,0)), surface_hash(cell + vec3(1,1,0)), f.x), f.y),
		mix(mix(surface_hash(cell + vec3(0,0,1)), surface_hash(cell + vec3(1,0,1)), f.x),
			mix(surface_hash(cell + vec3(0,1,1)), surface_hash(cell + vec3(1,1,1)), f.x), f.y), f.z);
}

vec2 bark_unpack_neg_grad(vec2 rg) {
	vec2 n_xy = rg * 2.0 - 1.0;
	float nz = sqrt(max(0.0625, 1.0 - dot(n_xy, n_xy)));
	return vec2(n_xy.x, -n_xy.y) / nz;
}

vec3 bark_periodic_albedo(vec2 uv) {
	vec2 w = 0.5 - 0.5 * cos(6.28318530718 * uv);
	return texture(bark_albedo, uv).rgb * w.x * w.y
		+ texture(bark_albedo, uv + vec2(0.5, 0.0)).rgb * (1.0 - w.x) * w.y
		+ texture(bark_albedo, uv + vec2(0.0, 0.5)).rgb * w.x * (1.0 - w.y)
		+ texture(bark_albedo, uv + vec2(0.5)).rgb * (1.0 - w.x) * (1.0 - w.y);
}

void bark_periodic_relief(vec2 uv, out vec2 neg_grad, out float h, out float ao) {
	vec2 w = 0.5 - 0.5 * cos(6.28318530718 * uv);
	float w0 = w.x * w.y;
	float w1 = (1.0 - w.x) * w.y;
	float w2 = w.x * (1.0 - w.y);
	float w3 = (1.0 - w.x) * (1.0 - w.y);
	vec4 s0 = texture(bark_relief, uv);
	vec4 s1 = texture(bark_relief, uv + vec2(0.5, 0.0));
	vec4 s2 = texture(bark_relief, uv + vec2(0.0, 0.5));
	vec4 s3 = texture(bark_relief, uv + vec2(0.5));
	float inv_rms = inversesqrt(max(w0 * w0 + w1 * w1 + w2 * w2 + w3 * w3, 0.25));
	neg_grad = (bark_unpack_neg_grad(s0.rg) * w0
		+ bark_unpack_neg_grad(s1.rg) * w1
		+ bark_unpack_neg_grad(s2.rg) * w2
		+ bark_unpack_neg_grad(s3.rg) * w3) * inv_rms;
	h = clamp(0.5 + ((s0.b - 0.5) * w0 + (s1.b - 0.5) * w1 + (s2.b - 0.5) * w2 + (s3.b - 0.5) * w3) * inv_rms, 0.0, 1.0);
	ao = s0.a * w0 + s1.a * w1 + s2.a * w2 + s3.a * w3;
}

void vertex() {
	detail_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	detail_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	detail_view_position = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = detail_world_position;
	vec3 original_color = base_color.rgb;
	if (use_vertex_color) {
		original_color *= COLOR.rgb;
	}

	if (detail_kind == 0 && bark_textures_enabled) {
		float view_d = length(detail_view_position);
		float near_detail = 1.0 - smoothstep(28.0, 92.0, view_d);
		vec3 wn = normalize(detail_world_normal);
		vec3 weights = pow(abs(wn), vec3(4.0));
		weights /= max(dot(weights, vec3(1.0)), 0.0001);

		vec3 bark_col = vec3(0.0);
		vec3 world_grad = vec3(0.0);
		float bark_h = 0.0;
		float bark_ao = 0.0;

		if (weights.x > 0.005) {
			vec2 uv_x = vec2(p.z / bark_tile_width, -p.y / bark_tile_height);
			bark_col += bark_periodic_albedo(uv_x) * weights.x;
			if (near_detail > 0.001) {
				vec2 g; float hx; float ax;
				bark_periodic_relief(uv_x, g, hx, ax);
				world_grad += vec3(0.0, -g.y, g.x) * weights.x;
				bark_h += hx * weights.x;
				bark_ao += ax * weights.x;
			}
		}
		if (weights.z > 0.005) {
			vec2 uv_z = vec2(p.x / bark_tile_width, -p.y / bark_tile_height);
			bark_col += bark_periodic_albedo(uv_z) * weights.z;
			if (near_detail > 0.001) {
				vec2 g; float hz; float az;
				bark_periodic_relief(uv_z, g, hz, az);
				world_grad += vec3(g.x, -g.y, 0.0) * weights.z;
				bark_h += hz * weights.z;
				bark_ao += az * weights.z;
			}
		}
		if (weights.y > 0.005) {
			vec2 uv_y = vec2(p.x / bark_tile_width, p.z / bark_tile_width);
			bark_col += bark_periodic_albedo(uv_y) * weights.y;
			if (near_detail > 0.001) {
				vec2 g; float hy; float ay;
				bark_periodic_relief(uv_y, g, hy, ay);
				world_grad += vec3(g.x, 0.0, g.y) * weights.y;
				bark_h += hy * weights.y;
				bark_ao += ay * weights.y;
			}
		}

		// Preserve each trunk's natural wood hue while projecting realistic bark fissures & plates.
		float luma = dot(bark_col, vec3(0.2126, 0.7152, 0.0722));
		float avg = OUTPUT_IS_SRGB ? bark_mean_luma_srgb : bark_mean_luma;
		float mod_val = clamp(mix(1.0, luma / max(avg, 0.001), bark_albedo_strength), 0.36, 1.52);
		float macro_var = 0.92 + 0.16 * surface_noise(p * vec3(0.35, 0.18, 0.35));
		ALBEDO = original_color * mod_val * macro_var;

		if (near_detail > 0.001) {
			ALBEDO *= mix(1.0, bark_ao, bark_ao_strength * 0.42 * near_detail);
			AO = mix(1.0, bark_ao, bark_ao_strength * 1.25 * near_detail);
			AO_LIGHT_AFFECT = 0.55;
			float target_rough = clamp(mix(0.95, 0.82, smoothstep(0.26, 0.86, bark_h)), 0.80, 0.96);
			ROUGHNESS = mix(base_roughness, target_rough, near_detail);
			SPECULAR = mix(base_specular, max(base_specular, 0.24), near_detail);
			vec3 view_grad = mat3(VIEW_MATRIX) * (world_grad * bark_normal_strength * near_detail);
			view_grad -= NORMAL * dot(NORMAL, view_grad);
			NORMAL = normalize(NORMAL + view_grad);
		} else {
			ROUGHNESS = base_roughness;
			SPECULAR = base_specular;
		}
	} else {
		float detail;
		float height;
		float contrast;
		float strength;
		if (detail_kind == 0) {
			// Fallback procedural bark if textures are disabled.
			float warp = surface_noise(p * vec3(0.7, 0.16, 0.7));
			float grain = surface_noise(p * vec3(14.0, 0.8, 14.0) + vec3(warp, 0.0, warp));
			float fine = surface_noise(p * vec3(42.0, 3.5, 42.0));
			detail = smoothstep(0.25, 0.75, grain) * 0.75 + fine * 0.25;
			height = detail * 0.009;
			contrast = 0.22;
			strength = 0.65;
		} else {
			// Soft mineral mottling and small grains, matching the scale of the ground noise.
			float patches = surface_noise(p * 2.1);
			float grain = surface_noise(p * 8.0);
			float fine = surface_noise(p * 32.0);
			detail = patches * 0.45 + grain * 0.40 + fine * 0.15;
			height = (grain * 0.7 + fine * 0.3) * 0.008;
			contrast = detail_kind == 2 ? 0.12 : 0.32;
			strength = detail_kind == 2 ? 0.3 : 0.7;
		}
		// Fine detail fades at distance to preserve the original broad colour shapes.
		float near_detail = 1.0 - smoothstep(16.0, 65.0, length(detail_view_position));
		ALBEDO = original_color * (1.0 + (detail - 0.5) * contrast * near_detail);
		ROUGHNESS = clamp(base_roughness + (detail - 0.5) * 0.035 * near_detail, 0.0, 1.0);
		SPECULAR = base_specular;
		// Surface-gradient bump changes lighting only, not vertices or collision geometry.
		vec3 n = normalize(NORMAL);
		vec3 dx = dFdx(detail_view_position);
		vec3 dy = dFdy(detail_view_position);
		vec3 rx = cross(dy, n);
		vec3 ry = cross(n, dx);
		float determinant = dot(dx, rx);
		vec3 gradient = sign(determinant) * (dFdx(height) * rx + dFdy(height) * ry);
		if (abs(determinant) > 0.000001) {
			NORMAL = normalize(abs(determinant) * n - gradient * strength * near_detail);
		}
	}
}
