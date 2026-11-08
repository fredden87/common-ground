shader_type spatial;
// One surface for the whole world: meadow, soil, rock, sandy shores and animated water,
// driven by per-tile data textures (map_data: R = water mask, G = distance from shore;
// usage_map: R = built-on tile, which wears the ground around it).

#include "res://shaders/world_fx.gdshaderinc"

uniform sampler2D map_data : filter_linear, repeat_disable;
uniform sampler2D usage_map : filter_linear, repeat_disable;
uniform float map_size_world = 512.0;
uniform float tile_size = 4.0;
uniform bool show_grid = false;

const vec3 GRASS_A = vec3(0.30, 0.40, 0.17);
const vec3 GRASS_B = vec3(0.40, 0.47, 0.21);
const vec3 GRASS_DRY = vec3(0.58, 0.53, 0.27);
const vec3 SOIL = vec3(0.42, 0.33, 0.23);
const vec3 ROCK = vec3(0.52, 0.50, 0.46);
const vec3 SAND = vec3(0.78, 0.70, 0.50);
const vec3 WATER_SHALLOW = vec3(0.10, 0.50, 0.50);
const vec3 WATER_DEEP = vec3(0.03, 0.20, 0.32);

varying vec3 world_pos;

float ripple(vec2 p, float t) {
	return noise(p * 0.55 + vec2(t * 0.22, t * 0.13)) + 0.6 * noise(p * 1.3 - vec2(t * 0.3, -t * 0.17));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float soft_tap(sampler2D tex, vec2 uv, float tap) {
	float s = texture(tex, uv).r * 0.2;
	s += texture(tex, uv + vec2(tap, tap)).r * 0.2;
	s += texture(tex, uv + vec2(-tap, tap)).r * 0.2;
	s += texture(tex, uv + vec2(tap, -tap)).r * 0.2;
	s += texture(tex, uv + vec2(-tap, -tap)).r * 0.2;
	return s;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 uv = p / map_size_world;
	vec2 data = texture(map_data, uv).rg;
	// Averaging taps about a tile apart rounds off the per-tile staircase on the shore.
	float mask = soft_tap(map_data, uv, tile_size * 0.7 / map_size_world) + (fbm(p * 0.22) - 0.5) * 0.16;
	float is_water = smoothstep(0.48, 0.52, mask);
	float is_sand = smoothstep(0.24, 0.36, mask) * (1.0 - is_water);

	float n = fbm(p * 0.045);
	float fine = noise(p * 0.9);
	float blade = noise(p * vec2(5.3, 4.7));
	vec3 grass = mix(GRASS_A, GRASS_B, smoothstep(0.3, 0.7, n));
	grass = mix(grass, GRASS_DRY, smoothstep(0.5, 0.74, fbm(p * 0.018 + 40.0)) * 0.55);
	grass *= 0.78 + fine * 0.14 + fbm(p * 0.34 + 11.0) * 0.26 + blade * 0.08;

	// The ground is flat, so bare earth and stone follow large noise fields instead of slope.
	float bare = smoothstep(0.66, 0.8, fbm(p * 0.032 + 91.0) * 0.8 + fine * 0.2);
	vec3 land = mix(grass, SOIL * (0.82 + fine * 0.3), bare * 0.75);
	float rocks = smoothstep(0.71, 0.76, noise(p * 0.21 + 5.0) * 0.6 + noise(p * 1.1) * 0.4) * smoothstep(0.45, 0.7, fbm(p * 0.02 + 17.0));
	land = mix(land, ROCK * (0.72 + fine * 0.5), rocks);

	// Trodden, darker earth hugging whatever has been built.
	float used = soft_tap(usage_map, uv, tile_size * 0.42 / map_size_world);
	float worn = smoothstep(0.08, 0.62, used + (fbm(p * 0.5) - 0.5) * 0.3);
	land = mix(land, SOIL * (0.68 + fine * 0.3), worn * 0.72);
	land = mix(land, SAND * (0.95 + fine * 0.1), is_sand);

	vec3 water = mix(WATER_SHALLOW, WATER_DEEP, smoothstep(0.05, 0.75, data.g));
	water *= 0.92 + fbm(p * 0.03 + vec2(TIME * 0.02, 0.0)) * 0.18;
	// Broken surf hugging the shoreline, drifting slowly.
	float surf = (1.0 - smoothstep(0.52, 0.74, mask)) * smoothstep(0.38, 0.72, noise(p * 0.7 + TIME * 0.12));
	water = mix(water, vec3(0.84, 0.92, 0.87), surf * 0.75);
	float e = 1.0;
	vec2 q = p * 0.42;
	float r0 = ripple(q, TIME);
	vec3 rn = vec3(0.5 + (r0 - ripple(q + vec2(e, 0.0), TIME)) * 0.22,
		0.5 + (r0 - ripple(q + vec2(0.0, e), TIME)) * 0.22, 1.0);

	ALBEDO = mix(land, water, is_water);
	ROUGHNESS = mix(0.95, 0.16 + fine * 0.1, is_water);
	SPECULAR = mix(0.2, 0.75, is_water);
	NORMAL_MAP = mix(vec3(0.5 + (fine - 0.5) * 0.12, 0.5 + (blade - 0.5) * 0.12, 1.0), rn, is_water);

	if (show_grid) {
		vec2 cell = abs(fract(p / tile_size + 0.5) - 0.5) * tile_size;
		float d = min(cell.x, cell.y);
		float w = fwidth(d) * 1.2;
		ALBEDO = mix(ALBEDO, vec3(1.0), (1.0 - smoothstep(0.03, 0.03 + w, d)) * 0.13);
	}

	// The palette above is authored in sRGB; lighting needs linear.
	ALBEDO = pow(ALBEDO, vec3(2.2));
	ALBEDO *= cloud_shade(p, TIME);

	// Land beyond the buildable map recedes so the playable edge reads clearly.
	vec2 outside = max(max(-p, p - vec2(map_size_world)), vec2(0.0));
	float beyond = smoothstep(0.0, 14.0, max(outside.x, outside.y));
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.72, 0.76, 0.82), beyond);
}
