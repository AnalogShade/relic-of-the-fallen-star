shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/water_ripples.gdshaderinc"
varying vec3 world_pos;
float shore_sample(float x){return 151.0+6.0*sin(x*.035)+3.0*sin(x*.079+.8);}
float shore(float x){
    // Match ocean.glb's coastline vertices, including the sparse western coast.
    // Evaluating the sine between those vertices makes foam cut across the beach.
    float a = floor(x);
    float b = a + 1.0;
    if (x < -96.0) {
        if (x < -2000.0) { a = -3000.0; b = -2000.0; }
        else if (x < -1000.0) { a = -2000.0; b = -1000.0; }
        else if (x < -500.0) { a = -1000.0; b = -500.0; }
        else if (x < -200.0) { a = -500.0; b = -200.0; }
        else { a = -200.0; b = -96.0; }
    } else if (x > 224.0) {
        if (x < 350.0) { a = 224.0; b = 350.0; }
        else if (x < 600.0) { a = 350.0; b = 600.0; }
        else if (x < 1100.0) { a = 600.0; b = 1100.0; }
        else if (x < 2100.0) { a = 1100.0; b = 2100.0; }
        else { a = 2100.0; b = 3100.0; }
    }
    return mix(shore_sample(a), shore_sample(b), clamp((x-a)/(b-a), 0.0, 1.0));
}
void vertex(){
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    float offshore=smoothstep(0.0,22.0,world_pos.z-shore(world_pos.x));
    VERTEX.y+=(sin(world_pos.z*.18+world_pos.x*.045-TIME*.8)*.13+sin(world_pos.x*.31+TIME*.6)*.045)*offshore;
    VERTEX.y+=sample_water_ripple_vertex(world_pos.xz, 0.09);
}
void fragment(){
    float distance_to_shore=world_pos.z-shore(world_pos.x);
    float deep=smoothstep(3.0,100.0,distance_to_shore);
    float ripple=sin(world_pos.x*.37+world_pos.z*.22+TIME*.6)*sin(world_pos.z*.53-TIME*.8);
    float detail=1.0-smoothstep(.15,1.0,length(fwidth(world_pos.xz)));
    vec3 shallow=vec3(.035,.36,.35);
    vec3 ocean=vec3(.018,.095,.18);
    vec3 color=mix(shallow,ocean,deep)+ripple*.006*detail;
    // Harmonize the ocean surface directly under and beyond the river-mouth plume,
    // keeping all offshore ocean waves, swells and coastal beaches untouched.
    float mouth_center = 0.1474 + 6.0 * sin((min(world_pos.z, 155.0) - 88.0) * 0.045);
    float mouth_dx = abs(world_pos.x - mix(mouth_center, 3.0, smoothstep(148.0, 162.0, world_pos.z)));
    float plume_lat = 1.0 - smoothstep(9.0, 22.0 + max(0.0, distance_to_shore) * 0.45, mouth_dx);
    float plume_out = smoothstep(-2.0, 2.0, distance_to_shore) * (1.0 - smoothstep(10.0, 28.0, distance_to_shore));
    float mouth_plume = plume_lat * plume_out;
    vec3 estuary_tint = vec3(0.08, 0.28, 0.28);
    color = mix(color, estuary_tint, mouth_plume * 0.55);
    float wave=sin(distance_to_shore*2.4-TIME*1.5+sin(world_pos.x*.7)*.3)*.5+.5;
    float mouth=1.0-smoothstep(10.0,18.0,mouth_dx);
    float foam=(1.0-smoothstep(.0,2.8,distance_to_shore))*smoothstep(.45,.8,wave)*(1.0-mouth);
    foam*=smoothstep(-.8,.1,distance_to_shore);
    // Offshore crests arrive in parallel sets, retaining the original shore wash.
    // Positive time sends these rows toward land (decreasing shore distance).
    float swell_phase=distance_to_shore*(6.2831853/5.5)+TIME*.85+sin(world_pos.x*.7)*.3;
    float crest=sin(swell_phase)*.5+.5;
    float crest_width=max(fwidth(swell_phase)*.08,.015);
    float rows=smoothstep(.90-crest_width,.99+crest_width,crest);
    float row_envelope=smoothstep(1.8,4.0,distance_to_shore)*(1.0-smoothstep(14.0,22.0,distance_to_shore));
    float row_variation=.78+.22*sin(world_pos.x*.19+sin(world_pos.x*.043)+TIME*.22);
    // Let outer parallel crests softly meet the river plume rather than cutting off abruptly.
    float mouth_row_damp = 1.0 - mouth * (1.0 - smoothstep(8.0, 18.0, distance_to_shore));
    foam=max(foam,rows*row_envelope*row_variation*mouth_row_damp*.72);
    vec4 swim_rip = sample_water_ripple_data(world_pos.xz);
    float swim_foam = compute_water_ripple_foam(world_pos.xz, swim_rip, TIME);
    float rip_crest = max(swim_rip.z, 0.0);
    float rip_trough = max(-swim_rip.z, 0.0);
    color = color * (1.0 + rip_crest * 0.24 - rip_trough * 0.16) + vec3(0.06, 0.18, 0.18) * rip_crest;
    float combined_foam = clamp(max(foam * 0.40, swim_foam * 0.52), 0.0, 0.85);
    ALBEDO=mix(color,vec3(.78,.89,.86),combined_foam);
    float plume_chop = sin(world_pos.x * 1.9 + world_pos.z * 1.4 - TIME * 1.8) * cos(world_pos.z * 2.1 + TIME * 1.3);
    vec3 swim_n_view = mat3(VIEW_MATRIX) * vec3(-swim_rip.x * 0.62, 0.0, -swim_rip.y * 0.62);
    NORMAL=normalize(NORMAL+vec3((ripple*.016 + plume_chop * mouth_plume * .045),0.0,(cos(world_pos.z*.6+TIME)*.012 + plume_chop * mouth_plume * .035))*detail + swim_n_view);
    float rip_gloss = clamp(length(swim_rip.xy) * 0.55, 0.0, 0.14);
    METALLIC=.12; ROUGHNESS=clamp(mix(.26 - rip_gloss, .36, swim_foam * 0.5), .08, .42); SPECULAR=.62;
}
