shader_type spatial;
// Building walls and roofs. Vertex colour (sRGB) is the paint; instance alpha 0 marks an
// abandoned building, which loses its colour.

varying float occupied;

// Map overlay: while strength > 0 the building is greyed and takes its tile's heatmap colour.
uniform sampler2D overlay_tiles : filter_nearest, repeat_disable, source_color;
uniform float overlay_strength = 0.0;
uniform float map_size_world = 512.0;

varying vec2 world_xz;

void vertex() {
	occupied = COLOR.a;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	float grey = dot(paint, vec3(0.3, 0.59, 0.11));
	vec3 base = mix(vec3(grey) * 0.6, paint, occupied);
	vec4 o = texture(overlay_tiles, world_xz / map_size_world);
	vec3 muted = mix(base, vec3(dot(base, vec3(0.3, 0.59, 0.11))) * 0.75, overlay_strength * 0.8);
	ALBEDO = mix(muted, o.rgb, overlay_strength * o.a);
	ROUGHNESS = 0.9;
}
