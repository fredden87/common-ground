shader_type spatial;
// Cars, trucks and pedestrians. Vertex alpha flags lamps: 0.2 = headlight, 0.6 = tail light,
// so instance tinting (the paint job) never touches their colour at night.

#include "res://shaders/world_fx.gdshaderinc"

uniform float night_amount : hint_range(0.0, 1.0) = 0.0;

varying float flag;
varying vec2 world_xz;

void vertex() {
	flag = COLOR.a;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * cloud_shade(world_xz, TIME);
	ROUGHNESS = 0.4;
	METALLIC = 0.15;
	float lights = smoothstep(0.2, 0.55, night_amount);
	if (flag < 0.4) {
		EMISSION = vec3(1.0, 0.9, 0.7) * lights * 7.0;
	} else if (flag < 0.8) {
		EMISSION = vec3(1.0, 0.08, 0.05) * lights * 4.0;
	}
}
