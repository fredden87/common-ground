// Shared by the world shaders: value noise, drifting cloud shadows and height-to-normal bump.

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

// 1.0 in clear sun, down to about 0.74 under a passing cloud. Same field on every surface,
// so a shadow crosses ground and rooftops as one shape.
float cloud_shade(vec2 world_xz, float t) {
	float c = fbm(world_xz * 0.0075 + vec2(t * 0.011, t * 0.006));
	return 1.0 - smoothstep(0.54, 0.72, c) * 0.26;
}

// View-space normal perturbed by the screen-space gradient of `height` (Mikkelsen's method),
// which needs no tangents and so works on the generated vertex-colour meshes.
vec3 bump_normal(vec3 view_pos, vec3 n, float height) {
	vec3 dx = dFdx(view_pos);
	vec3 dy = dFdy(view_pos);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	return normalize(abs(det) * n - grad);
}
