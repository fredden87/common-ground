shader_type spatial;
// Lamp posts: vertex alpha 0 marks the lamp head, which glows at night.

uniform float night_amount : hint_range(0.0, 1.0) = 0.0;

varying float head;

void vertex() {
	head = 1.0 - COLOR.a;
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.55;
	EMISSION = vec3(1.0, 0.76, 0.46) * head * smoothstep(0.25, 0.6, night_amount) * 5.5;
}
