shader_type spatial;
// Building glass. Vertex colour is the daytime glass; alpha marks windows that can light up
// at night and UV.x (0..1, per window) staggers when each one comes on and its lamp colour.

uniform float night_amount : hint_range(0.0, 1.0) = 0.0;  // driven by WorldLook
uniform vec3 lit_color : source_color = vec3(1.0, 0.72, 0.38);
uniform vec3 lit_color_cool : source_color = vec3(0.82, 0.88, 1.0);

varying float lit;
varying float window_id;

// Map overlay: while strength > 0 the building is greyed and takes its tile's heatmap colour.
uniform sampler2D overlay_tiles : filter_nearest, repeat_disable, source_color;
uniform float overlay_strength = 0.0;
uniform float map_size_world = 512.0;

varying vec2 world_xz;

void vertex() {
	lit = COLOR.a;
	window_id = UV.x;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	vec4 o = texture(overlay_tiles, world_xz / map_size_world);
	vec3 muted = mix(base, vec3(dot(base, vec3(0.3, 0.59, 0.11))) * 0.75, overlay_strength * 0.8);
	ALBEDO = mix(muted, o.rgb, overlay_strength * o.a);
	ROUGHNESS = 0.14;
	METALLIC = 0.35;
	// Windows switch on one by one as dusk deepens rather than all at once.
	float on = step(0.5, lit) * smoothstep(0.1 + window_id * 0.72, 0.16 + window_id * 0.72, night_amount);
	vec3 lamp = mix(lit_color, lit_color_cool, step(0.8, fract(window_id * 7.0)));
	EMISSION = lamp * on * (1.9 + fract(window_id * 13.0) * 1.1) * (1.0 - overlay_strength);
}
