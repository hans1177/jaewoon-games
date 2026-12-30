// 오래 바다를 떠돈 배: 흘러내린 때, 물에 닿는 곳의 물이끼, 그을음. 원래 색 위에 곱해 덮는다.
shader_type spatial;
render_mode blend_mul, unshaded, depth_draw_never, shadows_disabled;
varying vec3 wp; varying vec3 lp; varying vec3 n0;
float h(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 k = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453); return mix(mix(k.x, k.y, f.x), mix(k.z, k.w, f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - vec3(MODEL_MATRIX[3].x, 0.0, MODEL_MATRIX[3].z); n0 = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	float a = wp.x + wp.z;
	float streak = smoothstep(0.35, 0.85, h(vec2(a * 2.6, wp.y * 0.22)) * 0.65 + h(vec2(a * 7.0, wp.y * 0.5)) * 0.35);
	float blot = smoothstep(0.45, 0.75, h(vec2(a * 0.35, wp.y * 0.45)));
	vec3 c = mix(vec3(1.0, 0.97, 0.93), vec3(0.80, 0.74, 0.68), streak * 0.7);
	c = mix(c, vec3(0.78, 0.72, 0.68), blot * 0.35);
	c = mix(vec3(0.66, 0.74, 0.56), c, smoothstep(0.2, 2.6, wp.y + h(vec2(a * 1.4, 3.0)) * 1.4));
	ALBEDO = c;
}
