// 물에 떨어진 자리에서 번지는 거품 고리: 시간이 갈수록 얇아지며 뜯어진다
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float age = 0.0;
float h(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 k = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453); return mix(mix(k.x, k.y, f.x), mix(k.z, k.w, f.x), f.y); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = atan(p.y, p.x);
	float n = h(vec2(a * 5.0, r * 6.0) + 3.0) * 0.6 + h(p * 14.0) * 0.4;
	float w = mix(0.34, 0.12, age);
	float ring = smoothstep(w, 0.0, abs(r - 0.82 + n * 0.14)) + 0.45 * smoothstep(0.7, 0.0, r) * (1.0 - age);
	ALBEDO = vec3(0.95, 0.98, 1.0); ALPHA = clamp(ring * smoothstep(age * 0.9, age * 0.9 + 0.25, n) * (1.0 - age) * 1.2, 0.0, 0.9);
}
