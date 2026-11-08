shader_type spatial;
// Building walls and roofs. Vertex colour (sRGB) is the paint and UV.x the surface style
// (BuildingParts.STYLE_*). Instance alpha 0 marks an abandoned building, which loses its
// colour. INSTANCE_CUSTOM: r = per-building random, g = weathering 0..1.

#include "res://shaders/world_fx.gdshaderinc"

const float PLASTER = 1.0;
const float BRICK = 2.0;
const float PANEL = 3.0;
const float METAL = 4.0;
const float TILE = 5.0;

varying float occupied;
varying flat float style;
varying vec3 local_pos;
varying vec3 local_normal;
varying vec2 world_xz;
varying vec2 instance_data;

// Map overlay: while strength > 0 the building is greyed and takes its tile's heatmap colour.
uniform sampler2D overlay_tiles : filter_nearest, repeat_disable, source_color;
uniform float overlay_strength = 0.0;
uniform float map_size_world = 512.0;

void vertex() {
	occupied = COLOR.a;
	style = round(UV.x);
	local_pos = VERTEX;
	local_normal = NORMAL;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	instance_data = INSTANCE_CUSTOM.rg;
}

float line_mask(float v, float width) {
	float d = abs(fract(v) - 0.5) * 2.0;
	return smoothstep(1.0 - width, 1.0, d);
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	float random = instance_data.x;
	float weather = instance_data.y;
	bool surfaced = style > 0.5;
	bool on_x_face = abs(local_normal.x) > abs(local_normal.z);
	float u = on_x_face ? local_pos.z : local_pos.x;
	float v = local_pos.y;

	// Fine detail fades out before it can shimmer at city-wide zoom.
	float detail = 1.0 - smoothstep(55.0, 175.0, length(VERTEX));
	float height = 0.0;
	float rough = 0.92;
	float metal = 0.0;
	if (surfaced) {
		paint *= 0.92 + random * 0.16;
		paint.r *= 0.97 + fract(random * 7.3) * 0.06;
		paint.b *= 0.97 + fract(random * 13.1) * 0.06;
	}
	if (style == PLASTER) {
		float n = fbm(vec2(u, v) * 3.1 + random * 31.0);
		paint *= 0.95 + n * 0.1;
		height = n * 0.012;
	} else if (style == BRICK) {
		float row = v / 0.21;
		float shift = mod(floor(row), 2.0) * 0.5;
		vec2 cell = vec2(u / 0.44 + shift, row);
		float mortar = max(line_mask(cell.y + 0.5, 0.16), line_mask(cell.x + 0.5, 0.08));
		float tone = hash(floor(cell) + random);
		paint *= 0.82 + tone * 0.32;
		paint = mix(paint, paint * 0.55 + vec3(0.2), mortar * detail);
		height = (1.0 - mortar) * 0.022;
	} else if (style == PANEL) {
		float joint = max(line_mask(u / 1.3 + 0.5, 0.03), line_mask(v / 1.45 + 0.5, 0.04));
		float slab = hash(floor(vec2(u / 1.3, v / 1.45)) + random);
		paint *= 0.94 + slab * 0.12;
		paint *= 1.0 - joint * 0.42 * detail;
		height = -joint * 0.02;
		rough = 0.78;
	} else if (style == METAL) {
		float wave = sin(u * 15.0);
		paint *= 0.95 + wave * 0.05 * detail;
		height = wave * 0.016;
		rough = 0.55;
		metal = 0.3;
	} else if (style == TILE) {
		float along = local_normal.y > 0.0 ? (on_x_face ? local_pos.x : local_pos.z) : 0.0;
		float row = (v + abs(along) * 0.45) / 0.2;
		float shift = mod(floor(row), 2.0) * 0.5;
		float course = line_mask(row + 0.5, 0.2);
		float joint = line_mask((on_x_face ? local_pos.z : local_pos.x) / 0.25 + shift + 0.5, 0.12);
		float tone = hash(vec2(floor(row), floor((on_x_face ? local_pos.z : local_pos.x) / 0.25 + shift)) + random);
		paint *= 0.84 + tone * 0.3;
		paint *= 1.0 - max(course, joint) * 0.32 * detail;
		height = (1.0 - course) * 0.018;
		rough = 0.68;
		paint = mix(paint, paint * vec3(0.72, 0.8, 0.52), smoothstep(0.58, 0.82, fbm(vec2(u, v) * 1.7 + random * 9.0)) * (0.2 + weather * 0.5));
	}

	if (surfaced) {  // patchy sheen, so no surface reads as one flat material
		rough = clamp(rough + (fbm(vec2(u, v) * 2.3 + random * 11.0) - 0.5) * 0.28, 0.08, 1.0);
	}

	if (surfaced && style != TILE) {
		// Damp, dirty footing and long rain streaks; heavier on older buildings.
		float footing = 1.0 - smoothstep(0.0, 0.95, v);
		float streak = smoothstep(0.58, 0.86, noise(vec2(u * 2.7 + random * 53.0, v * 0.2)));
		paint *= 1.0 - (footing * (0.2 + 0.3 * weather) + streak * (0.05 + 0.2 * weather));
		if (style == METAL) {
			float rust = smoothstep(0.6, 0.82, fbm(vec2(u, v) * 1.3 + random * 17.0)) * weather;
			paint = mix(paint, vec3(0.2, 0.09, 0.04), rust * 0.65);
			rough = mix(rough, 0.95, rust);
			metal *= 1.0 - rust;
		}
	}

	if (detail > 0.001 && height != 0.0) {
		NORMAL = bump_normal(VERTEX, NORMAL, height * detail);
	}

	float grey = dot(paint, vec3(0.3, 0.59, 0.11));
	vec3 base = mix(vec3(grey) * 0.6, paint, occupied);
	base *= cloud_shade(world_xz, TIME);
	vec4 o = texture(overlay_tiles, world_xz / map_size_world);
	vec3 muted = mix(base, vec3(dot(base, vec3(0.3, 0.59, 0.11))) * 0.75, overlay_strength * 0.8);
	ALBEDO = mix(muted, o.rgb, overlay_strength * o.a);
	ROUGHNESS = rough;
	METALLIC = metal;
}
