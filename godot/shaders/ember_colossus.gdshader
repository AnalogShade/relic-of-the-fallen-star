shader_type spatial;
uniform sampler2D stone : source_color;
uniform sampler2D relief : hint_normal;
uniform float heat : hint_range(0.0,2.0) = 0.8;
uniform bool rubble = false;

// Distance between the two closest cell boundaries produces broken veins.
// Sample the original unwrap so the hot seams move with the skin.
vec2 point(vec2 id) {
	return fract(sin(vec2(dot(id,vec2(51.32,19.74)),dot(id,vec2(29.13,97.46))))*4321.09);
}
void fragment() {
	vec3 rock = texture(stone,UV).rgb;
	float luma = dot(rock,vec3(.299,.587,.114));
	vec2 p = UV * (rubble ? 10.0 : 16.0);
	p += sin(p.yx*3.1)*.084 + sin(p.yx*8.0)*.032;
	vec2 d = vec2(8.0);
	for (int i=-1;i<=1;i++) {
		for (int j=-1;j<=1;j++) {
			vec2 c = vec2(float(i),float(j));
			vec2 diff = c + point(floor(p)+c)*.81 - fract(p);
			float x = dot(diff,diff);
			d = x < d.x ? vec2(x,d.x) : vec2(d.x,min(d.y,x));
		}
	}
	float dist = sqrt(d.y) - sqrt(d.x);
	float pool = smoothstep(-.7,.76,sin(p.x*1.8+p.y)*cos(p.y*.87)+.46*sin(p.x*1.3));
	float pulse = heat*(.93+.07*sin(TIME*3.2+p.y));
	float seam = (1.0-smoothstep(.002,.034+.013*heat,dist))*pool;
	vec3 base = rubble ? vec3(.48,.52,.61) : vec3(.54,.126,.061);
	ALBEDO = mix(base*(luma*1.75+.036),vec3(.085,.026,.033),.29);
	NORMAL_MAP = texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = .72;
	METALLIC = .14;
	EMISSION = pulse * (vec3(1.0,.135,.014)*(.18*exp(-dist*11.0)*pool+seam*1.85)
		+vec3(1.0,.52,.095)*pow(seam,3.0)*1.65);
	if (!rubble) {
		// Cool reflected cave light picks out the silhouette above the water.
		float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.,1.),3.0);
		EMISSION += vec3(.045,.123,.215) * rim
			+ vec3(.16,.027,.004) * pulse * (pool*.42+exp(-dist*4.)*.5);
	}
}
