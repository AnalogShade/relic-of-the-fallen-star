shader_type spatial;
uniform sampler2D camp_soil : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 world_pos;
varying vec3 world_normal;
varying float view_dist;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){
	vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}

float segment_distance(vec2 p, vec2 a, vec2 b) {
    vec2 ab = b-a;
    return length(p-a-ab*clamp(dot(p-a,ab)/dot(ab,ab),0.0,1.0));
}
#include "res://shaders/forest_trails.gdshaderinc"
#include "res://shaders/forest_path_soil.gdshaderinc"
// Village wear uses the editable Blender castle coordinates (no overlay planes).
vec2 castle_village_point(vec2 p) {
    vec2 d=p-vec2(-226.0,-32.0);
    return vec2(2.0+0.342897807*d.x-0.939372713*d.y,
                4.0-0.939372713*d.x-0.342897807*d.y);
}
float village_patch(vec2 p,vec2 center,vec2 radius) {
    float r=length((p-center)/radius);
    float irregular=(noise(p*1.8)-.5)*.12+(noise(p*.57)-.5)*.19;
    return 1.0-smoothstep(.72,1.10,r+irregular);
}
float castle_village_wear(vec3 wp) {
    // The last fade is zero outside this elevation. The largest local lane
    // or patch ends within 32 m of the village origin on either axis.
    if (abs(wp.y-12.0) >= .80) { return 0.0; }
    vec2 p=castle_village_point(wp.xz);
    if (max(abs(p.x),abs(p.y)) > 32.0) { return 0.0; }
    float wear=village_patch(p,vec2(12.0,-16.0),vec2(8.2,6.4));
    wear=max(wear,village_patch(p,vec2(-18.000,-12.000),vec2(4.5,4.5)));
    wear=max(wear,village_patch(p,vec2(-22.000,-4.000),vec2(4.5,4.5)));
    wear=max(wear,village_patch(p,vec2(-20.000,5.000),vec2(4.5,4.5)));
    wear=max(wear,village_patch(p,vec2(-24.000,15.000),vec2(4.5,4.5)));
    wear=max(wear,village_patch(p,vec2(-3.000,-18.500),vec2(4.5,4.5)));
    wear=max(wear,village_patch(p,vec2(2.000,-24.000),vec2(4.5,4.5)));
    wear=max(wear,village_patch(p,vec2(-6.000,-5.000),vec2(4.5,4.5)));
    wear=max(wear,village_patch(p,vec2(-10.000,4.000),vec2(4.5,4.5)));
    // Quarter layout from Blender, 2026-10-21: additive earth only.
    wear=max(wear,village_patch(p,vec2(-23.298,-12.428),vec2(4.5,4.8)));
    wear=max(wear,village_patch(p,vec2(-24.508,-3.021),vec2(4.5,4.8)));
    wear=max(wear,village_patch(p,vec2(-22.579,7.960),vec2(4.5,4.8)));
    wear=max(wear,village_patch(p,vec2(-20.237,17.207),vec2(4.5,4.8)));
    wear=max(wear,village_patch(p,vec2(-7.787,-7.798),vec2(4.5,4.8)));
    wear=max(wear,village_patch(p,vec2(-9.984,24.595),vec2(4.5,4.8)));
    wear=max(wear,village_patch(p,vec2(-9.603,2.849),vec2(4.5,4.8)));
    wear=max(wear,village_patch(p,vec2(-10.380,16.019),vec2(4.5,4.8)));
    float road=1000.0;
    road=min(road,segment_distance(p,vec2(-12.50,-26.00),vec2(-10.00,-20.00)));
    road=min(road,segment_distance(p,vec2(-10.00,-20.00),vec2(-11.00,-13.00)));
    road=min(road,segment_distance(p,vec2(-11.00,-13.00),vec2(-11.00,2.00)));
    road=min(road,segment_distance(p,vec2(-11.00,2.00),vec2(-21.00,14.00)));
    road=min(road,segment_distance(p,vec2(-11.00,-13.00),vec2(-19.00,-12.00)));
    road=min(road,segment_distance(p,vec2(-11.00,-5.00),vec2(-21.00,-4.00)));
    road=min(road,segment_distance(p,vec2(-11.00,2.00),vec2(-20.00,5.00)));
    road=min(road,segment_distance(p,vec2(-10.00,-20.00),vec2(-3.00,-18.50)));
    road=min(road,segment_distance(p,vec2(-3.00,-18.50),vec2(2.00,-24.00)));
    road=min(road,segment_distance(p,vec2(-3.00,-18.50),vec2(4.00,-20.00)));
    road=min(road,segment_distance(p,vec2(4.00,-20.00),vec2(12.00,-19.00)));
    road=min(road,segment_distance(p,vec2(-11.00,-5.00),vec2(-6.00,-5.00)));
    road=min(road,segment_distance(p,vec2(-11.00,2.00),vec2(-10.00,4.00)));
    road=min(road,segment_distance(p,vec2(-3.00,-18.50),vec2(-1.00,-12.00)));
    road=min(road,segment_distance(p,vec2(-10.0,-13.5),vec2(2.0,-13.5)));
    road=min(road,segment_distance(p,vec2(2.0,-13.5),vec2(3.8,-20.0)));
    road=min(road,segment_distance(p,vec2(3.8,-20.0),vec2(12.0,-20.0)));
    // Access lanes through the relocated residential quarter.
    road=min(road,segment_distance(p,vec2(-16.000,-13.000),vec2(-16.000,-3.000)));
    road=min(road,segment_distance(p,vec2(-16.000,-3.000),vec2(-16.000,8.000)));
    road=min(road,segment_distance(p,vec2(-16.000,8.000),vec2(-14.700,18.000)));
    road=min(road,segment_distance(p,vec2(-14.700,18.000),vec2(-11.500,23.000)));
    road=min(road,segment_distance(p,vec2(-16.000,-11.649),vec2(-20.781,-11.649)));
    road=min(road,segment_distance(p,vec2(-16.000,-2.742),vec2(-21.727,-2.742)));
    road=min(road,segment_distance(p,vec2(-16.000,6.856),vec2(-19.200,6.856)));
    road=min(road,segment_distance(p,vec2(-15.000,17.934),vec2(-17.373,17.934)));
    road=min(road,segment_distance(p,vec2(-16.000,-7.468),vec2(-10.401,-7.468)));
    road=min(road,segment_distance(p,vec2(-11.500,22.014),vec2(-11.422,22.014)));
    road=min(road,segment_distance(p,vec2(-16.000,1.458),vec2(-12.874,1.458)));
    road=min(road,segment_distance(p,vec2(-15.000,13.611),vec2(-12.041,13.611)));
    float width=forest_path_width(wp.xz);
    wear=max(wear,1.0-smoothstep(width-.20,width+.30,road+forest_path_edge(wp.xz)));
    return wear*(1.0-smoothstep(.30,.80,abs(wp.y-12.0)));
}
#include "res://shaders/ground_relief.gdshaderinc"
#include "res://shaders/stream_stones.gdshaderinc"
#include "res://shaders/hybrid_grass.gdshaderinc"
#include "res://shaders/mountain_ground.gdshaderinc"
#include "res://shaders/desert_ground.gdshaderinc"
#include "res://shaders/corrupted_ground.gdshaderinc"
void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	view_dist=length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz);
}
void fragment(){
	float n=noise(world_pos.xz*1.3)*0.65+noise(world_pos.xz*4.0)*0.25+noise(world_pos.xz*12.0)*0.1;
	vec3 grass=mix(vec3(0.13,0.19,0.055),vec3(0.34,0.40,0.13),n);
	vec3 rock=mix(vec3(0.19,0.24,0.23),vec3(0.43,0.46,0.38),n);
	float slope=1.0-abs(normalize(world_normal).y);
	float outer=smoothstep(0.0,12.0,max(max(abs(world_pos.x)-32.0,0.0),max(-40.0-world_pos.z,world_pos.z-24.0)));
	float rocky=max(smoothstep(0.17,0.42,slope),smoothstep(25.0,39.0,world_pos.y)*0.8)*outer;
	// Dirt belongs to the ground itself: no raised ribbon or rectangular ends.
    vec2 warped=world_pos.xz+vec2(noise(world_pos.xz*0.35),noise(world_pos.zx*0.35+19.0))*0.32;
    float d=trail_distance(warped);
    float width=forest_path_width(world_pos.xz);
    float edge=forest_path_edge(world_pos.xz);
    float worn=1.0-smoothstep(width-.20,width+.30,d+edge);
    worn*=1.0-smoothstep(0.20,0.36,slope);
    // Compacted earth around homes, bridge entrance and the public market.
    float village_wear=castle_village_wear(world_pos);
    worn=max(worn,village_wear*(1.0-smoothstep(.25,.50,slope)));
    vec3 dirt=mix(vec3(0.19,0.15,0.085),vec3(0.32,0.27,0.16),n);
    float flecks=smoothstep(0.80,0.94,noise(world_pos.xz*32.0));
    dirt=mix(dirt,vec3(0.40,0.37,0.27),flecks*0.22);
    float path_height=0.0;
    if (worn>.001) {
        forest_path_soil(world_pos.xz,dirt,path_height);
    }
    // Continuous world-space textures across all eleven new sectors.
    float expansion=max(world_pos.x-96.0,-world_pos.z-104.0);
    float mountain=smoothstep(0.0,26.0,expansion);
    float desert=smoothstep(39.0,93.0,expansion);
    float western_grass=1.0-smoothstep(96.0,144.0,-world_pos.x);
    mountain*=western_grass;
    desert*=western_grass;
    float northern_sand=smoothstep(168.0,195.0,-world_pos.z)*smoothstep(-210.0,-90.0,world_pos.x);
    desert=max(desert,northern_sand);
    float strata=noise(vec2(world_pos.y*1.8+noise(world_pos.xz*.14)*2.0,world_pos.x*.08));
    vec3 slate=mix(vec3(.22,.235,.25),vec3(.43,.44,.45),n*.65+strata*.35);
    float ripple=sin(world_pos.x*.95+world_pos.z*.43+noise(world_pos.xz*.13)*3.0)*.5+.5;
    vec3 sand=mix(vec3(.48,.32,.16),vec3(.72,.56,.32),n*.75+ripple*.25);
    vec3 dry_rock=mix(vec3(.37,.28,.20),vec3(.59,.45,.29),n);
    vec3 base=mix(mix(grass,rock,rocky),slate,mountain);
    vec3 original_desert=mix(sand,dry_rock,smoothstep(.19,.48,slope));
    base=mix(base,original_desert,desert);
    ALBEDO=base;
    // One 16 m soil map centred on the camp. Alpha stores height, not opacity.
    float camp_radius=length((world_pos.xz-vec2(22.0,-60.0))/vec2(5.3,7.0));
    float camp_wear=(1.0-smoothstep(.60,1.05,camp_radius+(noise(world_pos.xz*1.8)-.5)*.16));
    float camp_access=1.0-smoothstep(.45,1.05,segment_distance(world_pos.xz,vec2(16.8,-56.0),vec2(21.0,-58.0)));
    float camp_mask=max(camp_wear,camp_access);
    float camp_height=0.0;
    if (camp_mask>0.001) {
        vec2 camp_uv=(world_pos.xz-vec2(22.0,-60.0))/16.0+0.5;
        vec4 soil=texture(camp_soil,camp_uv);
        float weight=camp_mask*(1.0-worn);
        ALBEDO=mix(ALBEDO,soil.rgb,camp_mask);
        camp_height=(soil.a-.38)*.028*weight;
    }
    // Castle plains farmhouse yard & plowed wheat field soil (world-space, seamless on terrain).
    float farm_yard=0.0;
    float wheat_field=0.0;
    float furrow_wave=0.0;
    if (abs(world_pos.x+154.0) < 17.0 && abs(world_pos.z-12.0) < 15.0) {
        float farm_yard_r=length((world_pos.xz-vec2(-160.8,5.6))/vec2(7.6,6.0));
        farm_yard=1.0-smoothstep(.58,1.05,farm_yard_r+(noise(world_pos.xz*1.4)-.5)*.20);
        vec2 field_d=abs(world_pos.xz-vec2(-147.2,16.0))-vec2(8.8,7.3);
        float field_edge=max(field_d.x,field_d.y)+(noise(world_pos.xz*0.9)-.5)*0.55;
        wheat_field=1.0-smoothstep(-0.35,0.65,field_edge);
        furrow_wave=sin(world_pos.z*5.4+noise(world_pos.xz*0.45)*0.65)*0.5+0.5;
        vec3 plowed_trough=vec3(0.115,0.082,0.048);
        vec3 plowed_ridge=vec3(0.245,0.185,0.105);
        vec3 plowed_soil=mix(plowed_trough,plowed_ridge,furrow_wave*0.72+n*0.28);
        ALBEDO=mix(ALBEDO,dirt,farm_yard*0.74);
        ALBEDO=mix(ALBEDO,plowed_soil,wheat_field*0.92);
    }
    // Southern littoral: world-space grass flecks, dry sand, then wet sand.
    float coast=0.0;
    float grain=0.0;
    float beach_ripple=0.0;
    float wet=0.0;
    if (world_pos.z > 89.0) {
        coast=smoothstep(92.0,135.0,world_pos.z+(noise(world_pos.xz*.19)-.5)*5.0);
        grain=noise(world_pos.xz*34.0);
        beach_ripple=sin(world_pos.x*1.6+world_pos.z*2.2+noise(world_pos.xz*.24)*3.0)*.5+.5;
        vec3 beach=mix(vec3(.59,.44,.25),vec3(.83,.69,.44),n*.65+grain*.2+beach_ripple*.15);
        wet=1.0-smoothstep(.12,1.4,world_pos.y);
        beach=mix(beach,beach*vec3(.65,.72,.76),wet*.8);
        ALBEDO=mix(ALBEDO,beach,coast);
    }
    // Damp sand and sparse green fringe belong to the oasis shore, in world space.
    float damp=0.0;
    float fringe=0.0;
    if (world_pos.z < -183.0 && abs(world_pos.x-7.0) < 42.0) {
        vec2 lake_delta=(world_pos.xz-vec2(7.0,-213.0))/vec2(24.0,18.0);
        float lake_angle=atan(-lake_delta.y,lake_delta.x);
        float lake_r=length(lake_delta)/(1.0+.085*sin(3.0*lake_angle+.5)+.045*cos(5.0*lake_angle));
        float oasis_zone=smoothstep(183.0,195.0,-world_pos.z)*(1.0-smoothstep(1.15,1.5,lake_r));
        damp=(1.0-smoothstep(5.6,6.35,world_pos.y))*oasis_zone;
        fringe=smoothstep(.94,1.1,lake_r)*(1.0-smoothstep(1.13,1.4,lake_r))*smoothstep(.42,.67,noise(world_pos.xz*.7))*oasis_zone;
        ALBEDO=mix(ALBEDO,vec3(.34,.31,.17),damp*.65);
        ALBEDO=mix(ALBEDO,mix(vec3(.22,.29,.09),vec3(.38,.40,.15),n),fringe*.65);
    }
    // Forêt maléfique: unified organic border & wilted-grass transition band
    // Matches scripts/corrupted_forest_zone.gd so soil corruption starts right at the first dead trees.
    float corrupt_mask = 0.0;
    float corrupt_wilt = 0.0;
    // Maximum boundary warp 12.75 m plus 22 m for withered grass.
    if (world_pos.x < -103.0 && world_pos.z < -57.0) {
        corrupted_zone_masks(world_pos.xz, corrupt_mask, corrupt_wilt);
    }
    // Withered/parched olive-brown grass halo right outside the dark soil edge
    vec3 wilted_grass = mix(vec3(0.20, 0.17, 0.075), vec3(0.30, 0.23, 0.095), n);
    ALBEDO = mix(ALBEDO, wilted_grass, corrupt_wilt * (1.0 - desert) * 0.78);
    // Base corrupted soil fallback before PBR texture pass below
    vec3 corrupt_soil_dark = vec3(0.075, 0.055, 0.040);
    vec3 corrupt_soil_mid = vec3(0.15, 0.11, 0.072);
    vec3 corrupt_dirt = mix(corrupt_soil_dark, corrupt_soil_mid, n * 0.7 + noise(world_pos.xz * 0.4) * 0.3);
    ALBEDO = mix(ALBEDO, corrupt_dirt, corrupt_mask * 0.94);

    // Apply the approved brown earth after regional ground colors; subtly ash-darken
    // the trail inside the corrupted forest while keeping it clearly readable end-to-end.
    vec3 trail_dirt = mix(dirt, dirt * vec3(0.68, 0.63, 0.58) + vec3(0.015, 0.012, 0.010), corrupt_mask * 0.72);
    ALBEDO=mix(ALBEDO,trail_dirt,worn*.88);

    // Conceal the back walls inside both the south mountain spring arch and north desert exutoire arch.
    float spring_n = (noise(world_pos.xz * 1.4) - 0.5) * 0.65;
    float spring_width = 1.0 - smoothstep(2.4, 3.6, abs(world_pos.x - 6.45) + spring_n * 0.45);
    float spring_depth = smoothstep(105.6, 107.4, -world_pos.z + spring_n * 0.35) * (1.0 - smoothstep(110.2, 111.5, -world_pos.z));
    float spring_height = 1.0 - smoothstep(1.35, 2.35, world_pos.y + spring_n * 0.25);
    float exutoire_width = 1.0 - smoothstep(1.9, 3.0, abs(world_pos.x - 7.35) + spring_n * 0.40);
    float exutoire_depth = smoothstep(180.5, 182.0, -world_pos.z) * (1.0 - smoothstep(184.8, 186.2, -world_pos.z + spring_n * 0.35));
    float exutoire_height = 1.0 - smoothstep(5.9, 6.8, world_pos.y + spring_n * 0.20);
    float spring_shadow = max(spring_width * spring_depth * spring_height, exutoire_width * exutoire_depth * exutoire_height * 0.92);
    ALBEDO = mix(ALBEDO, vec3(0.008, 0.011, 0.012), spring_shadow);

    // Fine grain follows the ground; paths have no separate geometry.
    ROUGHNESS=mix(.95,.88,desert)+noise(world_pos.xz*21.0)*.035;
    ROUGHNESS=mix(ROUGHNESS,mix(.94,.48,wet),coast);
    ROUGHNESS=mix(ROUGHNESS,0.96,corrupt_mask*0.4);
    ROUGHNESS=mix(ROUGHNESS,.97,village_wear);
    SPECULAR=0.36;

    // Subtle relief on the paths; no added meshes or collisions.
    vec3 dpdx=dFdx(VERTEX);
    vec3 dpdy=dFdy(VERTEX);
    vec3 r1=cross(dpdy,NORMAL);
    vec3 r2=cross(NORMAL,dpdx);
    float determinant=dot(dpdx,r1);
    float near_relief_fade=1.0-smoothstep(35.0,105.0,view_dist);
    float mid_relief_fade=1.0-smoothstep(65.0,210.0,view_dist);
    // Add subtle procedural micro-relief for beach ripples & corrupted forest floor.
    float beach_height=(beach_ripple*0.014+grain*0.003)*coast*(1.0-wet*0.65)*near_relief_fade;
    float corrupt_height=(n*0.014+noise(world_pos.xz*18.0)*0.005)*corrupt_mask*(1.0-worn*0.88)*near_relief_fade;
    float furrow_height=(furrow_wave*0.022+n*0.004)*wheat_field*near_relief_fade;
    float soil_height=path_height*worn+camp_height*near_relief_fade+beach_height+corrupt_height+furrow_height;
    NORMAL=normalize(NORMAL-sign(determinant)*(dFdx(soil_height)*r1+dFdy(soil_height)*r2)/max(abs(determinant),.00001));
    ROUGHNESS=mix(ROUGHNESS,.94,worn);
    ROUGHNESS=mix(ROUGHNESS,mix(0.82,0.96,furrow_wave),wheat_field*0.85);

    vec2 river = stream_sample(world_pos);
    float stream_clearance = grass_clearance_from_sample(world_pos, river);
    float ground_ao=1.0;
    vec3 relief_world_grad=vec3(0.0);
    // Detail the grass continuously wherever grass actually contributes to ALBEDO.
    // Smoothly feathers across rocky slopes, camp rims, foothills, coasts, and stream banks
    // (eliminates binary sawtooth/pixellated bald patches on grassy hills).
    float grass_clearance=1.0-smoothstep(.65,1.0,worn);
    float grass_biome_weight=(1.0-rocky)*(1.0-mountain)*(1.0-desert)*(1.0-coast)*(1.0-corrupt_mask)*(1.0-corrupt_wilt*0.65)*(1.0-spring_shadow);
    grass_biome_weight*=(1.0-smoothstep(0.0,0.85,max(camp_wear,camp_access)))*(1.0-damp)*(1.0-fringe)*(1.0-wheat_field*0.95)*(1.0-farm_yard*0.75);
    float protected_ground=step(0.995,max(max(worn,max(mountain,desert)),max(max(coast,corrupt_mask),max(rocky,spring_shadow))));
    if (hybrid_grass_enabled && protected_ground <= 0.0 && grass_biome_weight > 0.001) {
        float grass_mask=grass_biome_weight*grass_clearance*(1.0-worn*.88)*stream_clearance;
        if (grass_mask > 0.001) {
            ALBEDO+=grass*(hybrid_grass_modulation(world_pos.xz)-1.0)*hybrid_grass_strength*grass_mask;
            hybrid_grass_surface_relief(world_pos.xz, grass_mask, near_relief_fade, ALBEDO, ROUGHNESS, ground_ao, relief_world_grad);
        }
    }
    // Reuse regional/path/grass exclusions; mountain detail cannot spill onto
    // the desert, coastal sand, corrupted ground, camps, spring or river gravel.
    float mountain_protected=max(max(coast,damp),max(fringe,corrupt_mask));
    mountain_protected=max(mountain_protected,max(max(camp_wear,camp_access),max(village_wear,spring_shadow)));
    mountain_protected=max(mountain_protected,1.0-stream_clearance);
    mountain_protected=max(mountain_protected,step(0.995,worn));
    float mountain_mask=mountain_surface_mask(rocky,mountain,desert,mountain_protected)*(1.0-worn*.88);
    // Feather entirely on the mountain side, before the original sand begins.
    mountain_mask*=1.0-smoothstep(31.0,39.0,expansion);
    float original_rock_coverage=rocky*(1.0-mountain)+mountain;
    vec3 original_mountain_color=(rock*rocky*(1.0-mountain)+slate*mountain)/max(original_rock_coverage,.00001);
    float snow_mask=mountain_snow_mask(world_pos,normalize(world_normal),mountain_mask);
    float mountain_height=0.0;
    mountain_surface(world_pos,normalize(world_normal),original_mountain_color,mountain_mask,snow_mask,near_relief_fade,mid_relief_fade,ALBEDO,ROUGHNESS,ground_ao,mountain_height,relief_world_grad);
    if (mountain_height > 0.0) {
        NORMAL=normalize(NORMAL-sign(determinant)*(dFdx(mountain_height)*r1+dFdy(mountain_height)*r2)/max(abs(determinant),.00001));
    }
    // Desert sand & arid sandstone rock stay strictly inside the desert mask,
    // feathering cleanly under oasis shore, oasis fringe, and trails.
    float desert_hard_protected=max(max(coast,corrupt_mask),max(camp_wear,camp_access));
    desert_hard_protected=max(desert_hard_protected,max(village_wear,spring_shadow));
    desert_hard_protected=max(desert_hard_protected,1.0-stream_clearance);
    float desert_mask=desert_surface_mask(desert,desert_hard_protected)*(1.0-damp*.65)*(1.0-fringe*.65)*(1.0-worn*.88);
    desert_surface(world_pos,normalize(world_normal),original_desert,slope,desert_mask,mid_relief_fade,ALBEDO,ROUGHNESS,ground_ao,relief_world_grad);
    corrupted_ground_surface(world_pos,slope,corrupt_mask,worn,near_relief_fade,mid_relief_fade,ALBEDO,ROUGHNESS,ground_ao,relief_world_grad);
    float cobble_height=0.0;
    stream_stones_with_height(world_pos, river, ALBEDO, ROUGHNESS, cobble_height);
    if (cobble_height > 0.0) {
        NORMAL=normalize(NORMAL-sign(determinant)*(dFdx(cobble_height)*r1+dFdy(cobble_height)*r2)/max(abs(determinant),.00001));
    }
    if (dot(relief_world_grad, relief_world_grad) > 1e-8) {
        NORMAL=relief_apply_world_grad(NORMAL, VIEW_MATRIX, relief_world_grad);
    }
    AO=ground_ao;
    AO_LIGHT_AFFECT=0.50;
    if (mountain_mask_preview==1) { ALBEDO=vec3(mountain_mask); }
    if (mountain_mask_preview==2) { ALBEDO=vec3(snow_mask); }
    if (desert_mask_preview==1) { ALBEDO=vec3(desert_mask); }
}
