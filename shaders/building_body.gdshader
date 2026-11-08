shader_type spatial;
// Building walls and roofs. Vertex colour (sRGB) is the paint; instance alpha 0 marks an
// abandoned building, which loses its colour.

varying float occupied;

void vertex() {
	occupied = COLOR.a;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	float grey = dot(paint, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(vec3(grey) * 0.6, paint, occupied);
	ROUGHNESS = 0.9;
}
