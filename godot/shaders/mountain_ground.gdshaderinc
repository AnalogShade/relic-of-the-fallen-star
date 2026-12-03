// Independent procedural masks, in the same world coordinates as paths/grass.
uniform bool mountain_textures_enabled = false;
uniform bool mountain_relief_enabled = false;
uniform bool mountain_snow_enabled = true;
uniform float mountain_tile_meters : hint_range(1.0, 64.0) = 24.0;
uniform float mountain_detail_tile_meters : hint_range(1.5, 16.0) = 5.5;
uniform float snow_tile_meters : hint_range(1.0, 12.0) = 4.0;
uniform float snow_line_meters : hint_range(20.0, 80.0) = 36.0;
uniform float snow_transition_meters : hint_range(1.0, 20.0) = 10.0;
uniform float mountain_normal_strength : hint_range(0.0, 3.5) = 2.15;
uniform float mountain_detail_normal_strength : hint_range(0.0, 3.0) = 1.45;
uniform float snow_normal_strength : hint_range(0.0, 3.0) = 1.35;
uniform float mountain_ao_strength : hint_range(0.0, 1.0) = 0.62;
// 0: beauty, 1: mountain mask, 2: snow mask.
uniform int mountain_mask_preview : hint_range(0, 2) = 0;
uniform sampler2D mountain_granite : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mountain_schist : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mountain_snow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Layers: 0 = granite, 1 = schist, 2 = snow.
uniform sampler2DArray mountain_relief : filter_linear_mipmap_anisotropic, repeat_enable;

// Edge-free periodic reconstruction: each raw image boundary receives zero
// weight, including imperfect AI-generated tile borders. No image resampling.
vec3 mountain_periodic(sampler2D tex, vec2 uv) {
    vec2 w = 0.5-0.5*cos(6.28318530718*uv);
    return texture(tex,uv).rgb*w.x*w.y
        + texture(tex,uv+vec2(.5,0.0)).rgb*(1.0-w.x)*w.y
        + texture(tex,uv+vec2(0.0,.5)).rgb*w.x*(1.0-w.y)
        + texture(tex,uv+vec2(.5)).rgb*(1.0-w.x)*(1.0-w.y);
}

vec3 mountain_triplanar(sampler2D tex, vec3 p, vec3 weights) {
    vec3 acc = vec3(0.0);
    if (weights.x > 0.005) { acc += mountain_periodic(tex,p.zy)*weights.x; }
    if (weights.y > 0.005) { acc += mountain_periodic(tex,p.xz)*weights.y; }
    if (weights.z > 0.005) { acc += mountain_periodic(tex,p.xy)*weights.z; }
    return acc;
}

// Three overlapping, randomly rotated/offset tiles on a triangular lattice.
// Explicit derivatives keep filtering stable where the lattice cell changes.
vec3 mountain_random_tile(sampler2D tex, vec2 uv, vec2 cell, vec2 dx, vec2 dy) {
    float angle = floor(hash(cell+vec2(13.7,91.3))*4.0)*1.57079632679;
    mat2 turn = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
    vec2 offset = vec2(hash(cell+vec2(31.0,7.0)),hash(cell+vec2(5.0,59.0)));
    vec2 q = turn*uv+offset;
    vec2 gx = turn*dx;
    vec2 gy = turn*dy;
    vec2 w = .5-.5*cos(6.28318530718*q);
    return textureGrad(tex,q,gx,gy).rgb*w.x*w.y
        + textureGrad(tex,q+vec2(.5,0.0),gx,gy).rgb*(1.0-w.x)*w.y
        + textureGrad(tex,q+vec2(0.0,.5),gx,gy).rgb*w.x*(1.0-w.y)
        + textureGrad(tex,q+vec2(.5),gx,gy).rgb*(1.0-w.x)*(1.0-w.y);
}

void mountain_random_tile_relief(float layer, vec2 uv, vec2 cell, vec2 dx, vec2 dy,
        out vec2 neg_grad, out float h, out float ao) {
    float angle = floor(hash(cell+vec2(13.7,91.3))*4.0)*1.57079632679;
    mat2 turn = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
    vec2 offset = vec2(hash(cell+vec2(31.0,7.0)),hash(cell+vec2(5.0,59.0)));
    vec2 q = turn*uv+offset;
    vec2 gx = turn*dx;
    vec2 gy = turn*dy;
    vec2 g_local;
    relief_periodic_sample_grad(mountain_relief, layer, q, gx, gy, g_local, h, ao);
    neg_grad = relief_unrotate_grad(turn, g_local);
}

vec3 mountain_stochastic(sampler2D tex, vec2 uv) {
    vec2 dx = dFdx(uv);
    vec2 dy = dFdy(uv);
    vec2 cell = floor(uv);
    vec2 f = fract(uv);
    vec2 c1;
    vec2 c2;
    vec3 w;
    if (f.x+f.y<1.0) {
        c1=cell+vec2(1.0,0.0);
        c2=cell+vec2(0.0,1.0);
        w=vec3(1.0-f.x-f.y,f.x,f.y);
    } else {
        c1=cell+vec2(0.0,1.0);
        c2=cell+vec2(1.0,0.0);
        cell+=vec2(1.0);
        w=vec3(f.x+f.y-1.0,1.0-f.x,1.0-f.y);
    }
    // Concentrate the blend to retain the large cracks and slab patterns.
    w=pow(w,vec3(3.0));
    w/=max(dot(w,vec3(1.0)),.00001);
    return mountain_random_tile(tex,uv,cell,dx,dy)*w.x
        + mountain_random_tile(tex,uv,c1,dx,dy)*w.y
        + mountain_random_tile(tex,uv,c2,dx,dy)*w.z;
}

void mountain_stochastic_relief(float layer, vec2 uv, out vec2 neg_grad, out float h, out float ao) {
    vec2 dx = dFdx(uv);
    vec2 dy = dFdy(uv);
    vec2 cell = floor(uv);
    vec2 f = fract(uv);
    vec2 c1;
    vec2 c2;
    vec3 w;
    if (f.x+f.y<1.0) {
        c1=cell+vec2(1.0,0.0);
        c2=cell+vec2(0.0,1.0);
        w=vec3(1.0-f.x-f.y,f.x,f.y);
    } else {
        c1=cell+vec2(0.0,1.0);
        c2=cell+vec2(1.0,0.0);
        cell+=vec2(1.0);
        w=vec3(f.x+f.y-1.0,1.0-f.x,1.0-f.y);
    }
    w=pow(w,vec3(3.0));
    w/=max(dot(w,vec3(1.0)),.00001);
    vec2 g0, g1, g2;
    float h0, h1, h2;
    float a0, a1, a2;
    mountain_random_tile_relief(layer, uv, cell, dx, dy, g0, h0, a0);
    mountain_random_tile_relief(layer, uv, c1, dx, dy, g1, h1, a1);
    mountain_random_tile_relief(layer, uv, c2, dx, dy, g2, h2, a2);
    float inv_rms = inversesqrt(max(dot(w, w), 0.34));
    neg_grad = (g0*w.x + g1*w.y + g2*w.z) * inv_rms;
    h = clamp(0.5 + ((h0-0.5)*w.x + (h1-0.5)*w.y + (h2-0.5)*w.z) * inv_rms, 0.0, 1.0);
    ao = a0*w.x + a1*w.y + a2*w.z;
}

vec3 mountain_rock_triplanar(sampler2D tex, vec3 p, vec3 weights) {
    vec3 acc = vec3(0.0);
    if (weights.x > 0.005) { acc += mountain_stochastic(tex,p.zy)*weights.x; }
    if (weights.y > 0.005) { acc += mountain_stochastic(tex,p.xz)*weights.y; }
    if (weights.z > 0.005) { acc += mountain_stochastic(tex,p.xy)*weights.z; }
    return acc;
}

void mountain_rock_triplanar_relief(float layer, vec3 p, vec3 weights,
        out vec3 world_grad, out float h, out float ao) {
    world_grad = vec3(0.0);
    h = 0.0;
    ao = 0.0;
    if (weights.x > 0.005) {
        vec2 g; float hx; float ax;
        mountain_stochastic_relief(layer, p.zy, g, hx, ax);
        world_grad += vec3(0.0, g.y, g.x) * weights.x;
        h += hx * weights.x;
        ao += ax * weights.x;
    }
    if (weights.y > 0.005) {
        vec2 g; float hy; float ay;
        mountain_stochastic_relief(layer, p.xz, g, hy, ay);
        world_grad += vec3(g.x, 0.0, g.y) * weights.y;
        h += hy * weights.y;
        ao += ay * weights.y;
    }
    if (weights.z > 0.005) {
        vec2 g; float hz; float az;
        mountain_stochastic_relief(layer, p.xy, g, hz, az);
        world_grad += vec3(g.x, g.y, 0.0) * weights.z;
        h += hz * weights.z;
        ao += az * weights.z;
    }
}

void mountain_periodic_triplanar_relief(float layer, vec3 p, vec3 weights,
        out vec3 world_grad, out float h, out float ao) {
    world_grad = vec3(0.0);
    h = 0.0;
    ao = 0.0;
    if (weights.x > 0.005) {
        vec2 g; float hx; float ax;
        relief_periodic_sample(mountain_relief, layer, p.zy, g, hx, ax);
        world_grad += vec3(0.0, g.y, g.x) * weights.x;
        h += hx * weights.x;
        ao += ax * weights.x;
    }
    if (weights.y > 0.005) {
        vec2 g; float hy; float ay;
        relief_periodic_sample(mountain_relief, layer, p.xz, g, hy, ay);
        world_grad += vec3(g.x, 0.0, g.y) * weights.y;
        h += hy * weights.y;
        ao += ay * weights.y;
    }
    if (weights.z > 0.005) {
        vec2 g; float hz; float az;
        relief_periodic_sample(mountain_relief, layer, p.xy, g, hz, az);
        world_grad += vec3(g.x, g.y, 0.0) * weights.z;
        h += hz * weights.z;
        ao += az * weights.z;
    }
}

void mountain_snow_triplanar_relief(vec3 p, vec3 weights,
        out vec3 world_grad, out float h, out float ao) {
    mountain_periodic_triplanar_relief(2.0, p, weights, world_grad, h, ao);
}

float mountain_surface_mask(float rocky, float region, float desert, float protected_mask) {
    // Exact original rock/slate contribution. Any sand/protected coverage
    // excludes the pixel entirely, including partially blended boundaries.
    float coverage = rocky*(1.0-region)+region;
    return desert>0.0 || protected_mask>0.0 ? 0.0 : clamp(coverage,0.0,1.0);
}

float mountain_snow_mask(vec3 p, vec3 normal, float mountain_mask) {
    float drift = (noise(p.xz*.13+vec2(73.0,29.0))-.5)*5.0
        + (noise(p.xz*.71)-.5)*1.6;
    float altitude = smoothstep(snow_line_meters,snow_line_meters+snow_transition_meters,p.y+drift);
    // Accumulates on summits/ledges, leaves steep faces exposed.
    float deposit = smoothstep(.40,.83,normal.y);
    return mountain_snow_enabled ? mountain_mask*altitude*deposit : 0.0;
}

void mountain_surface(vec3 p, vec3 normal, vec3 original_rock, float mask, float snow,
        float near_fade, float dist_fade, inout vec3 albedo, inout float roughness, inout float ao_out,
        out float height, inout vec3 world_grad) {
    height = 0.0;
    if (!mountain_textures_enabled || mask<=.001) { return; }
    vec3 weights = pow(abs(normal),vec3(4.0));
    weights /= max(dot(weights,vec3(1.0)),.0001);
    vec3 pa = p/mountain_tile_meters;
    vec3 pb = p/(mountain_tile_meters*1.173)+vec3(.37,.19,.61);
    vec3 a = mountain_rock_triplanar(mountain_granite,pa,weights);
    // Different phase/scale plus slow geological blending breaks repetition.
    vec3 b = mountain_rock_triplanar(mountain_schist,pb,weights);
    float variation = smoothstep(.24,.76,noise(p.xz*.047+vec2(17.0,61.0)));
    vec3 rock = mix(a,b,variation);
    rock *= mix(.70,.86,noise(p.xz*.11));

    vec3 finish = rock;
    float snow_ratio = clamp(snow/max(mask,.001),0.0,1.0);
    float snow_blend = snow_ratio;
    float rock_rough = 0.94;
    float snow_rough = 0.86;

    if (mountain_relief_enabled && dist_fade > 0.001) {
        vec3 ga, gb;
        float ha, hb, ao_a, ao_b;
        mountain_rock_triplanar_relief(0.0, pa, weights, ga, ha, ao_a);
        mountain_rock_triplanar_relief(1.0, pb, weights, gb, hb, ao_b);
        float inv_var = inversesqrt(max(variation*variation + (1.0-variation)*(1.0-variation), 0.5));
        vec3 rock_grad = mix(ga, gb, variation) * inv_var * mountain_normal_strength;
        float rock_h = clamp(0.5 + (mix(ha, hb, variation) - 0.5) * inv_var, 0.0, 1.0);
        float rock_ao = mix(ao_a, ao_b, variation);

        // Close-range rock detail layer (5.5 m scale): gives chiseled cracks and mineral
        // relief right next to the player while macro 24 m slabs prevent distant tiling.
        if (near_fade > 0.001 && snow_ratio < 0.999) {
            vec3 pd = p / mountain_detail_tile_meters + vec3(0.23, 0.41, 0.17);
            vec3 gd; float hd; float aod;
            mountain_periodic_triplanar_relief(1.0, pd, weights, gd, hd, aod);
            rock_grad += gd * mountain_detail_normal_strength * near_fade;
            rock_h = clamp(mix(rock_h, hd, 0.42 * near_fade), 0.0, 1.0);
            rock_ao *= mix(1.0, aod, 0.55 * near_fade);
            // Crisp close-range crevice contrast in albedo without shifting overall rock tone.
            rock *= mix(1.0, clamp(0.78 + hd * 0.44, 0.72, 1.24), 0.48 * near_fade);
            finish = rock;
        }

        // Exposed rock facets catch grazing light cleanly while dusty crevices stay matte.
        rock_rough = clamp(mix(0.98, 0.54, smoothstep(0.26, 0.86, rock_h)), 0.50, 0.98);

        // Height-modulated snow accumulation: snow fills rock crevices first.
        if (snow_ratio > 0.001 && snow_ratio < 0.999) {
            float crevice_bias = (0.52 - rock_h) * 0.45 * (1.0 - abs(snow_ratio * 2.0 - 1.0));
            snow_blend = clamp(snow_ratio + crevice_bias, 0.0, 1.0);
        }

        vec3 surf_grad = rock_grad;
        float surf_ao = rock_ao;
        if (snow_blend > 0.001) {
            vec3 ice = mountain_triplanar(mountain_snow, p/snow_tile_meters, weights);
            finish = mix(rock, ice*.82, snow_blend);
            vec3 gs; float hs; float aos;
            mountain_snow_triplanar_relief(p/snow_tile_meters, weights, gs, hs, aos);
            surf_grad = mix(rock_grad, gs * snow_normal_strength, snow_blend);
            surf_ao = mix(rock_ao, aos, snow_blend);
            snow_rough = clamp(mix(0.88, 0.42, smoothstep(0.30, 0.90, hs)), 0.40, 0.90);
        }
        float w = mask * dist_fade;
        ao_out = mix(ao_out, mix(1.0, surf_ao, mountain_ao_strength * 1.35), w);
        finish *= mix(1.0, surf_ao, mountain_ao_strength * 0.58 * dist_fade);
        world_grad += surf_grad * w;
    } else {
        float grain = dot(rock,vec3(.2126,.7152,.0722));
        height = grain*.012*mask;
        if (snow>.001) {
            vec3 ice = mountain_triplanar(mountain_snow,p/snow_tile_meters,weights);
            finish = mix(rock,ice*.82,snow_ratio);
            height *= 1.0-snow;
        }
    }
    // Replace only the existing rock contribution; retain the original grass
    // term verbatim on mixed grassy/rocky slopes.
    albedo += (finish-original_rock)*mask;
    roughness = mix(roughness,mix(rock_rough,snow_rough,snow_blend),mask);
}
