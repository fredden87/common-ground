shader_type spatial;
// One surface for the whole world: grass, sandy shores and animated water, driven by a
// per-tile data texture (R = water mask, G = distance from shore).

uniform sampler2D map_data : filter_linear, repeat_disable;
uniform float map_size_world = 512.0;
uniform float tile_size = 4.0;
uniform bool show_grid = false;

const vec3 GRASS_A = vec3(0.27, 0.43, 0.15);
const vec3 GRASS_B = vec3(0.35, 0.50, 0.18);
const vec3 GRASS_DRY = vec3(0.54, 0.52, 0.23);
const vec3 SAND = vec3(0.78, 0.70, 0.50);
const vec3 WATER_SHALLOW = vec3(0.09, 0.56, 0.53);
const vec3 WATER_DEEP = vec3(0.03, 0.23, 0.35);

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 3.1) * 0.15;
}

float ripple(vec2 p, float t) {
	return noise(p * 0.55 + vec2(t * 0.22, t * 0.13)) + 0.6 * noise(p * 1.3 - vec2(t * 0.3, -t * 0.17));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 uv = p / map_size_world;
	vec2 data = texture(map_data, uv).rg;
	// Averaging taps about a tile apart rounds off the per-tile staircase on the shore.
	float tap = tile_size * 0.7 / map_size_world;
	float soft = data.r * 0.2;
	soft += texture(map_data, uv + vec2(tap, tap)).r * 0.2;
	soft += texture(map_data, uv + vec2(-tap, tap)).r * 0.2;
	soft += texture(map_data, uv + vec2(tap, -tap)).r * 0.2;
	soft += texture(map_data, uv + vec2(-tap, -tap)).r * 0.2;
	float mask = soft + (fbm(p * 0.22) - 0.5) * 0.16;
	float is_water = smoothstep(0.48, 0.52, mask);
	float is_sand = smoothstep(0.24, 0.36, mask) * (1.0 - is_water);

	float n = fbm(p * 0.045);
	float fine = noise(p * 0.9);
	vec3 grass = mix(GRASS_A, GRASS_B, smoothstep(0.3, 0.7, n));
	grass = mix(grass, GRASS_DRY, smoothstep(0.62, 0.8, fbm(p * 0.018 + 40.0)) * 0.3);
	grass *= 0.82 + fine * 0.14 + fbm(p * 0.34 + 11.0) * 0.28;
	vec3 land = mix(grass, SAND * (0.95 + fine * 0.1), is_sand);

	vec3 water = mix(WATER_SHALLOW, WATER_DEEP, smoothstep(0.05, 0.75, data.g));
	// Broken surf hugging the shoreline, drifting slowly.
	float surf = (1.0 - smoothstep(0.52, 0.74, mask)) * smoothstep(0.38, 0.72, noise(p * 0.7 + TIME * 0.12));
	water = mix(water, vec3(0.84, 0.92, 0.87), surf * 0.75);
	float e = 1.0;
	vec2 q = p * 0.42;
	float r0 = ripple(q, TIME);
	vec3 rn = vec3(0.5 + (r0 - ripple(q + vec2(e, 0.0), TIME)) * 0.16,
		0.5 + (r0 - ripple(q + vec2(0.0, e), TIME)) * 0.16, 1.0);

	ALBEDO = mix(land, water, is_water);
	ROUGHNESS = mix(0.95, 0.3, is_water);
	SPECULAR = mix(0.2, 0.6, is_water);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), rn, is_water);

	if (show_grid) {
		vec2 cell = abs(fract(p / tile_size + 0.5) - 0.5) * tile_size;
		float d = min(cell.x, cell.y);
		float w = fwidth(d) * 1.2;
		ALBEDO = mix(ALBEDO, vec3(1.0), (1.0 - smoothstep(0.03, 0.03 + w, d)) * 0.13);
	}

	// The palette above is authored in sRGB; lighting needs linear.
	ALBEDO = pow(ALBEDO, vec3(2.2));

	// Land beyond the buildable map recedes so the playable edge reads clearly.
	vec2 outside = max(max(-p, p - vec2(map_size_world)), vec2(0.0));
	float beyond = smoothstep(0.0, 14.0, max(outside.x, outside.y));
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.72, 0.76, 0.82), beyond);
}
