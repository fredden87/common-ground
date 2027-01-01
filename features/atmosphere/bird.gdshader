shader_type spatial;
render_mode cull_disabled;
// Distant birds: wing tips (|x| large) flap around the body; each bird has its own beat.

void vertex() {
	float phase = MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 0.4;
	VERTEX.y += abs(VERTEX.x) * sin(TIME * 7.5 + phase) * 0.75;
}

void fragment() {
	ALBEDO = vec3(0.05, 0.05, 0.06);
	ROUGHNESS = 1.0;
}
