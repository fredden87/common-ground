shader_type spatial;
// Trees. Vertex x instance colour is the leaf/bark colour; the crown sways in the wind,
// each tree a little out of step with its neighbours.

#include "res://shaders/world_fx.gdshaderinc"

uniform float sway = 0.018;

varying vec3 world_pos;
varying float tree_height;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = VERTEX.y;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + root.x * 0.02);
	VERTEX.x += sin(TIME * 1.35 + root.x * 0.31 + root.z * 0.23 + h * 0.4) * h * h * sway * gust;
	VERTEX.z += cos(TIME * 1.08 + root.z * 0.27 - root.x * 0.19) * h * h * sway * 0.6 * gust;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tree_height = h;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	float mottling = fbm(world_pos.xz * 1.6 + world_pos.y * 0.9);
	// Inner, lower foliage sits in its own shade; the crown catches the light.
	paint *= 0.68 + mottling * 0.46 + smoothstep(0.5, 6.0, tree_height) * 0.22;
	ALBEDO = paint * cloud_shade(world_pos.xz, TIME);
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
	BACKLIGHT = paint * 0.55;
}
