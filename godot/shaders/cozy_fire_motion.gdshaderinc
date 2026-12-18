uniform float phase = 0.0;
varying vec3 flame_pos;
varying vec3 radial;

void vertex() {
	VERTEX.x += sin(TIME * 4.4 + UV.y * 6.0 + phase) * UV.y * 0.13;
	VERTEX.z += cos(TIME * 3.7 + UV.y * 5.0 + phase) * UV.y * 0.08;
	VERTEX.y *= 0.87 + 0.13 * sin(TIME * 5.3 + phase);
	flame_pos = VERTEX;
	radial = MODELVIEW_NORMAL_MATRIX * vec3(cos(TAU * UV.x), 0.0, sin(TAU * UV.x));
}
