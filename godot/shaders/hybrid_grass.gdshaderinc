// Image detail modulates the existing procedural green, never replaces its hue.
// Disabled until the material binds both project-local generated textures.
uniform bool hybrid_grass_enabled = false;
uniform bool hybrid_grass_relief_enabled = false;
uniform float hybrid_grass_strength : hint_range(0.0, 1.0) = 0.72;
uniform float hybrid_grass_tile_meters : hint_range(0.5, 12.0) = 4.8;
uniform float hybrid_grass_normal_strength : hint_range(0.0, 3.5) = 1.45;
uniform float hybrid_grass_ao_strength : hint_range(0.0, 1.0) = 0.44;
uniform sampler2D hybrid_grass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hybrid_grass_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray hybrid_grass_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 hybrid_grass_mean_luma = vec2(0.182297, 0.171937);
uniform vec2 hybrid_grass_mean_luma_srgb = vec2(0.407655, 0.414639);

// Overlapping half-tile phases fade each source edge to zero. This also
// conceals imperfect generated seams without alpha or transparent terrain.
vec3 hybrid_grass_periodic(sampler2D image, vec2 uv) {
    vec2 w = 0.5 - 0.5 * cos(6.28318530718 * uv);
    return texture(image, uv).rgb * w.x * w.y
        + texture(image, uv + vec2(0.5, 0.0)).rgb * (1.0-w.x) * w.y
        + texture(image, uv + vec2(0.0, 0.5)).rgb * w.x * (1.0-w.y)
        + texture(image, uv + vec2(0.5)).rgb * (1.0-w.x) * (1.0-w.y);
}

float hybrid_grass_modulation(vec2 p) {
    vec2 uv = p / hybrid_grass_tile_meters;
    vec3 a = hybrid_grass_periodic(hybrid_grass_a, uv);
    vec3 b = hybrid_grass_periodic(hybrid_grass_b,
        mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv * 1.173 + vec2(0.37, 0.19));
    vec3 luminance = vec3(0.2126, 0.7152, 0.0722);
    // Compatibility renders in sRGB; Forward+/Mobile work in linear space.
    vec2 average = OUTPUT_IS_SRGB ? hybrid_grass_mean_luma_srgb : hybrid_grass_mean_luma;
    float la = dot(a, luminance) / average.x;
    float lb = dot(b, luminance) / average.y;
    float variant = smoothstep(0.25, 0.75, noise(p * 0.19 + vec2(41.0, 17.0)));
    return clamp(mix(la, lb, variant), 0.55, 1.65);
}

// Pixel-aligned variance-preserving derived normal, native AO, and roughness for meadow grass.
void hybrid_grass_surface_relief(vec2 p, float mask, float dist_fade,
        inout vec3 albedo, inout float roughness, inout float ao_out, inout vec3 world_grad) {
    if (!hybrid_grass_relief_enabled || mask <= 0.001 || dist_fade <= 0.001) { return; }
    vec2 uv = p / hybrid_grass_tile_meters;
    mat2 rot_b = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
    vec2 uv_b = rot_b * uv * 1.173 + vec2(0.37, 0.19);
    float variant = smoothstep(0.25, 0.75, noise(p * 0.19 + vec2(41.0, 17.0)));

    vec2 ga, gb;
    float ha, hb, ao_a, ao_b;
    relief_periodic_sample(hybrid_grass_relief, 0.0, uv, ga, ha, ao_a);
    relief_periodic_sample(hybrid_grass_relief, 1.0, uv_b, gb, hb, ao_b);
    gb = relief_unrotate_grad(rot_b, gb);

    float inv_var = inversesqrt(max(variant * variant + (1.0 - variant) * (1.0 - variant), 0.5));
    vec2 g = mix(ga, gb, variant) * inv_var;
    float h = clamp(0.5 + (mix(ha, hb, variant) - 0.5) * inv_var, 0.0, 1.0);
    float ao = mix(ao_a, ao_b, variant);

    float w = mask * dist_fade;
    world_grad += vec3(g.x, 0.0, g.y) * hybrid_grass_normal_strength * w;
    // Deepen micro-crevices via both native Godot AO (works in shadows!) and gentle albedo cavity.
    ao_out = mix(ao_out, mix(1.0, ao, hybrid_grass_ao_strength * 1.35), w);
    albedo *= mix(1.0, mix(1.0, ao, hybrid_grass_ao_strength * 0.55), w);
    // Keep organic matte grass feel while letting angled turf ridges catch sunlight.
    float target_rough = clamp(mix(0.97, 0.76, smoothstep(0.25, 0.88, h)), 0.74, 0.98);
    roughness = mix(roughness, target_rough, w);
}

// Smooth height-aware clearance matching stream_stones so elevated banks stay grass
// and cobble transitions never produce grid staircases.
float grass_clearance_from_sample(vec3 p, vec2 river) {
    float height_mask = 1.0 - smoothstep(0.9, 1.8, p.y - river.y);
    return 1.0 - smoothstep(0.06, 0.55, river.x) * height_mask;
}

// Standalone mask previews and the grass baker query just the clearance.
float hybrid_grass_stream_clearance(vec3 p) {
    return grass_clearance_from_sample(p, stream_sample(p));
}
