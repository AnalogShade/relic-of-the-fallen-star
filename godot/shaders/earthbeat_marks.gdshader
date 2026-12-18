shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never;
uniform sampler2D skin : source_color;
uniform vec3 palm;
uniform float beat;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 ink = texture(skin, UV).rgb;
	float band = smoothstep(0.04,0.32,ink.b - ink.g*0.62);
	float hand = 1.0 - smoothstep(0.04,0.21,distance(world,palm));
	ALBEDO = vec3(0.34,0.86,0.72);
	ALPHA = beat * (band*0.44 + hand*0.6);
}
