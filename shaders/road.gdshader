shader_type spatial;
// Roads, sidewalks and power lines. Vertex colour (sRGB) is the paint; vertex alpha says
// which surface it is (RoadView.KIND_*), so asphalt and paving get their own texture.

#include "res://shaders/world_fx.gdshaderinc"

varying vec2 world_xz;
varying float kind;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	kind = COLOR.a;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	vec2 p = world_xz;
	float detail = 1.0 - smoothstep(60.0, 190.0, length(VERTEX));
	float height = 0.0;
	float rough = 0.9;
	if (kind < 0.35) {  // asphalt: aggregate speckle, tar patches and thin cracks
		float grain = noise(p * 18.0);
		float patches = smoothstep(0.6, 0.7, fbm(p * 0.33));
		float crack = 1.0 - smoothstep(0.0, 0.035, abs(fbm(p * 0.8 + 21.0) - 0.5));
		paint *= 0.88 + grain * 0.24 * detail;
		paint *= 1.0 - patches * 0.17;
		paint *= 1.0 - crack * 0.5 * detail;
		height = grain * 0.008 - crack * 0.015;
		rough = 0.82 - patches * 0.12;
	} else if (kind < 0.75) {  // sidewalk: square slabs
		vec2 slab = p / 1.0;
		vec2 f = abs(fract(slab) - 0.5) * 2.0;
		float joint = smoothstep(0.92, 1.0, max(f.x, f.y));
		float tone = hash(floor(slab));
		paint *= 0.9 + tone * 0.18;
		paint *= 1.0 - joint * 0.3 * detail;
		height = -joint * 0.01;
	} else {  // paint and wires: road markings wear through in places
		paint *= 0.72 + fbm(p * 3.0) * 0.45;
		rough = 0.7;
	}
	if (detail > 0.001 && height != 0.0) {
		NORMAL = bump_normal(VERTEX, NORMAL, height * detail);
	}
	ALBEDO = paint * cloud_shade(p, TIME);
	ROUGHNESS = rough;
}
