shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled, skip_vertex_transform;

// Rubans d'air stylisés en 3D pour le vol plané et la chute rapide de Naël.
// Chaque ruban s'oriente automatiquement face à la caméra en espace vue,
// ondule organiquement et s'effile en pointe aux deux extrémités.

uniform vec4 ribbon_color : source_color = vec4(0.96, 0.99, 1.0, 0.62);
uniform float base_width : hint_range(0.005, 0.25) = 0.048;
uniform float wave_frequency : hint_range(1.0, 18.0) = 7.5;
uniform float wave_speed : hint_range(0.0, 20.0) = 9.0;
uniform float near_fade_start : hint_range(0.1, 3.0) = 0.55;
uniform float near_fade_end : hint_range(0.5, 5.0) = 1.75;
uniform float far_fade_start : hint_range(6.0, 30.0) = 15.0;
uniform float far_fade_end : hint_range(10.0, 45.0) = 24.0;

varying float v_life_alpha;
varying float v_phase;
varying float v_view_dist;

void vertex() {
	float u = UV.x;
	float side = UV.y * 2.0 - 1.0;

	v_life_alpha = INSTANCE_CUSTOM.r;
	v_phase = INSTANCE_CUSTOM.g;
	float width_scale = max(INSTANCE_CUSTOM.b, 0.05);
	float wave_amp = INSTANCE_CUSTOM.a;

	// Ondulation sinusoïdale douce le long du ruban (aspect courant d'air organique)
	float wave_arg = u * wave_frequency - TIME * wave_speed + v_phase;
	float envelope = sin(u * 3.14159265);
	float wx = sin(wave_arg) * wave_amp * envelope;
	float wy = cos(wave_arg * 0.73 + v_phase * 1.37) * wave_amp * 0.55 * envelope;

	float u_next = min(1.0, u + 0.025);
	float wave_arg_next = u_next * wave_frequency - TIME * wave_speed + v_phase;
	float env_next = sin(u_next * 3.14159265);
	float wx_next = sin(wave_arg_next) * wave_amp * env_next;
	float wy_next = cos(wave_arg_next * 0.73 + v_phase * 1.37) * wave_amp * 0.55 * env_next;

	vec3 spine_local = vec3(wx, wy, VERTEX.z);
	vec3 spine_next_local = vec3(wx_next, wy_next, VERTEX.z + 0.025);

	vec3 view_pos = (MODELVIEW_MATRIX * vec4(spine_local, 1.0)).xyz;
	vec3 view_next = (MODELVIEW_MATRIX * vec4(spine_next_local, 1.0)).xyz;

	vec3 view_tangent = view_next - view_pos;
	float tan_len = length(view_tangent);
	view_tangent = tan_len > 0.0001 ? (view_tangent / tan_len) : vec3(0.0, 0.0, 1.0);

	vec3 to_cam = normalize(-view_pos);
	vec3 side_vec = cross(view_tangent, to_cam);
	float side_len = length(side_vec);
	side_vec = side_len > 0.0001 ? (side_vec / side_len) : vec3(1.0, 0.0, 0.0);

	// Profil effilé : pointe fine devant, ventre souple au premier tiers, longue queue soyeuse
	float head_taper = smoothstep(0.0, 0.20, u);
	float tail_taper = pow(max(0.0, 1.0 - u), 1.18);
	float taper = head_taper * tail_taper * 1.45;

	vec3 final_view_pos = view_pos + side_vec * (side * base_width * width_scale * taper);
	VERTEX = final_view_pos;
	v_view_dist = -final_view_pos.z;
}

void fragment() {
	// Cœur blanc soyeux avec bords latéraux fondus
	float edge = abs(UV.y * 2.0 - 1.0);
	float cross_alpha = pow(max(0.0, 1.0 - edge), 1.4);

	// Fondu avant/arrière le long du ruban
	float length_alpha = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.32, UV.x);

	// Léger frémissement lumineux le long du filet d'air
	float shimmer = 0.84 + 0.16 * sin(UV.x * 9.0 - TIME * 11.0 + v_phase);

	// Fondu doux près de la caméra et au loin
	float near_fade = smoothstep(near_fade_start, near_fade_end, v_view_dist);
	float far_fade = 1.0 - smoothstep(far_fade_start, far_fade_end, v_view_dist);

	float final_alpha = ribbon_color.a * v_life_alpha * cross_alpha * length_alpha * shimmer * near_fade * far_fade;
	ALBEDO = ribbon_color.rgb;
	ALPHA = clamp(final_alpha, 0.0, 1.0);
}
