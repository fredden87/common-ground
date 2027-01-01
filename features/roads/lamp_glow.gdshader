shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Soft pool of lamplight on the ground, far cheaper than a real light per lamp.

uniform float night_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float pool = pow(max(1.0 - d, 0.0), 2.0);
	ALBEDO = vec3(1.0, 0.68, 0.36) * pool * smoothstep(0.25, 0.6, night_amount) * 0.55;
}
