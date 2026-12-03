// Shared world-space surface-gradient relief helpers for ground shaders.
// Packed RGBA relief format:
//   R = OpenGL tangent normal X (0..1)
//   G = OpenGL tangent normal Y (0..1)
//   B = multi-scale height / bump (0..1)
//   A = crevice ambient occlusion (0..1)

vec2 relief_unpack_neg_grad(vec2 rg) {
	vec2 n_xy = rg * 2.0 - 1.0;
	float nz = sqrt(max(0.0625, 1.0 - dot(n_xy, n_xy)));
	// Convert OpenGL (+X right, +Y up) to UV slope (-dH/du, -dH/dv) where +v is down.
	return vec2(n_xy.x, -n_xy.y) / nz;
}

// Transform a UV gradient from rotated tile space (q = turn * uv + offset) back to uv space.
vec2 relief_unrotate_grad(mat2 turn, vec2 g) {
	return vec2(dot(turn[0], g), dot(turn[1], g));
}

// Edge-free cosine periodic sample on a Texture2DArray layer (for albedo/color).
vec4 relief_periodic_array(sampler2DArray arr, float layer, vec2 uv) {
	vec2 w = 0.5 - 0.5 * cos(6.28318530718 * uv);
	return texture(arr, vec3(uv, layer)) * w.x * w.y
		+ texture(arr, vec3(uv + vec2(0.5, 0.0), layer)) * (1.0 - w.x) * w.y
		+ texture(arr, vec3(uv + vec2(0.0, 0.5), layer)) * w.x * (1.0 - w.y)
		+ texture(arr, vec3(uv + vec2(0.5), layer)) * (1.0 - w.x) * (1.0 - w.y);
}

// Variance-preserving periodic relief sample: preserves full normal slope amplitude
// even where the 4 half-tile phases overlap equally (prevents normal washout).
void relief_periodic_sample(sampler2DArray arr, float layer, vec2 uv,
		out vec2 neg_grad, out float h, out float ao) {
	vec2 w = 0.5 - 0.5 * cos(6.28318530718 * uv);
	float w0 = w.x * w.y;
	float w1 = (1.0 - w.x) * w.y;
	float w2 = w.x * (1.0 - w.y);
	float w3 = (1.0 - w.x) * (1.0 - w.y);
	vec4 s0 = texture(arr, vec3(uv, layer));
	vec4 s1 = texture(arr, vec3(uv + vec2(0.5, 0.0), layer));
	vec4 s2 = texture(arr, vec3(uv + vec2(0.0, 0.5), layer));
	vec4 s3 = texture(arr, vec3(uv + vec2(0.5), layer));
	float inv_rms = inversesqrt(max(w0 * w0 + w1 * w1 + w2 * w2 + w3 * w3, 0.25));
	neg_grad = (relief_unpack_neg_grad(s0.rg) * w0
		+ relief_unpack_neg_grad(s1.rg) * w1
		+ relief_unpack_neg_grad(s2.rg) * w2
		+ relief_unpack_neg_grad(s3.rg) * w3) * inv_rms;
	h = clamp(0.5 + ((s0.b - 0.5) * w0 + (s1.b - 0.5) * w1 + (s2.b - 0.5) * w2 + (s3.b - 0.5) * w3) * inv_rms, 0.0, 1.0);
	ao = s0.a * w0 + s1.a * w1 + s2.a * w2 + s3.a * w3;
}

// Explicit-derivative cosine periodic sample for rotated stochastic albedo tiles.
vec4 relief_periodic_array_grad(sampler2DArray arr, float layer, vec2 uv, vec2 gx, vec2 gy) {
	vec2 w = 0.5 - 0.5 * cos(6.28318530718 * uv);
	return textureGrad(arr, vec3(uv, layer), gx, gy) * w.x * w.y
		+ textureGrad(arr, vec3(uv + vec2(0.5, 0.0), layer), gx, gy) * (1.0 - w.x) * w.y
		+ textureGrad(arr, vec3(uv + vec2(0.0, 0.5), layer), gx, gy) * w.x * (1.0 - w.y)
		+ textureGrad(arr, vec3(uv + vec2(0.5), layer), gx, gy) * (1.0 - w.x) * (1.0 - w.y);
}

// Variance-preserving periodic relief sample with explicit derivatives for stochastic tiles.
void relief_periodic_sample_grad(sampler2DArray arr, float layer, vec2 uv, vec2 gx, vec2 gy,
		out vec2 neg_grad, out float h, out float ao) {
	vec2 w = 0.5 - 0.5 * cos(6.28318530718 * uv);
	float w0 = w.x * w.y;
	float w1 = (1.0 - w.x) * w.y;
	float w2 = w.x * (1.0 - w.y);
	float w3 = (1.0 - w.x) * (1.0 - w.y);
	vec4 s0 = textureGrad(arr, vec3(uv, layer), gx, gy);
	vec4 s1 = textureGrad(arr, vec3(uv + vec2(0.5, 0.0), layer), gx, gy);
	vec4 s2 = textureGrad(arr, vec3(uv + vec2(0.0, 0.5), layer), gx, gy);
	vec4 s3 = textureGrad(arr, vec3(uv + vec2(0.5), layer), gx, gy);
	float inv_rms = inversesqrt(max(w0 * w0 + w1 * w1 + w2 * w2 + w3 * w3, 0.25));
	neg_grad = (relief_unpack_neg_grad(s0.rg) * w0
		+ relief_unpack_neg_grad(s1.rg) * w1
		+ relief_unpack_neg_grad(s2.rg) * w2
		+ relief_unpack_neg_grad(s3.rg) * w3) * inv_rms;
	h = clamp(0.5 + ((s0.b - 0.5) * w0 + (s1.b - 0.5) * w1 + (s2.b - 0.5) * w2 + (s3.b - 0.5) * w3) * inv_rms, 0.0, 1.0);
	ao = s0.a * w0 + s1.a * w1 + s2.a * w2 + s3.a * w3;
}

// Project a world-space surface gradient onto Godot's view-space NORMAL.
vec3 relief_apply_world_grad(vec3 view_normal, mat4 view_matrix, vec3 world_grad) {
	vec3 view_grad = mat3(view_matrix) * world_grad;
	view_grad -= view_normal * dot(view_normal, view_grad);
	return normalize(view_normal + view_grad);
}
