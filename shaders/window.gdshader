shader_type spatial;
// Building glass. Vertex colour is the daytime glass; alpha marks windows lit at night.

uniform float night_amount : hint_range(0.0, 1.0) = 0.0;  // driven by the day/night cycle
uniform vec3 lit_color : source_color = vec3(1.0, 0.76, 0.42);

varying float lit;

// Map overlay: while strength > 0 the building is greyed and takes its tile's heatmap colour.
uniform sampler2D overlay_tiles : filter_nearest, repeat_disable, source_color;
uniform float overlay_strength = 0.0;
uniform float map_size_world = 512.0;

varying vec2 world_xz;

void vertex() {
	lit = COLOR.a;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	vec4 o = texture(overlay_tiles, world_xz / map_size_world);
	vec3 muted = mix(base, vec3(dot(base, vec3(0.3, 0.59, 0.11))) * 0.75, overlay_strength * 0.8);
	ALBEDO = mix(muted, o.rgb, overlay_strength * o.a);
	ROUGHNESS = 0.14;
	METALLIC = 0.35;
	EMISSION = lit_color * step(0.5, lit) * night_amount * 2.4;
}
