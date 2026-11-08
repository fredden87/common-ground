shader_type spatial;
render_mode skip_vertex_transform, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Camera-facing soft puffs on a unit quad, for chimney smoke and construction dust.
// Chimney smoke loops by itself: INSTANCE_CUSTOM.r is the puff's phase.
// Dust is driven from script: INSTANCE_CUSTOM.r is its age 0..1, .g its size.

uniform bool looping = true;
uniform vec3 tint : source_color = vec3(0.86, 0.84, 0.82);
uniform float cycle_speed = 0.11;
uniform float opacity = 0.55;

varying float life;
varying vec2 quad_uv;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float size;
	if (looping) {
		life = fract(TIME * cycle_speed + INSTANCE_CUSTOM.r);
		center += vec3(pow(life, 1.5) * 6.0, life * 11.0, pow(life, 1.5) * 2.5);
		size = 1.1 + life * 4.2;
	} else {
		life = clamp(INSTANCE_CUSTOM.r, 0.0, 1.0);
		center.y += life * 1.6;
		size = INSTANCE_CUSTOM.g * (0.5 + sqrt(life) * 1.0);
	}
	vec4 view_center = VIEW_MATRIX * vec4(center, 1.0);
	VERTEX = view_center.xyz + vec3(VERTEX.xy * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	quad_uv = UV;
}

void fragment() {
	float d = length(quad_uv - vec2(0.5)) * 2.0;
	float shape = smoothstep(1.0, 0.2, d);
	ALBEDO = tint;
	ALPHA = shape * opacity * smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.45, 1.0, life));
}
