shader_type spatial;
// Building glass. Vertex colour is the daytime glass; alpha marks windows lit at night.

uniform float night_amount : hint_range(0.0, 1.0) = 0.0;  // driven by the day/night cycle
uniform vec3 lit_color : source_color = vec3(1.0, 0.76, 0.42);

varying float lit;

void vertex() {
	lit = COLOR.a;
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.14;
	METALLIC = 0.35;
	EMISSION = lit_color * step(0.5, lit) * night_amount * 2.4;
}
