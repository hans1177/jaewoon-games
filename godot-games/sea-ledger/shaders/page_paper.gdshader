// 오래된 종이: 섬유 얼룩·가장자리 바램·책등 쪽 그늘. side 0 왼쪽 1 오른쪽
shader_type canvas_item;
uniform float side = 0.0;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 u = UV; float s = side > 0.5 ? u.x : 1.0 - u.x;
	float f = n(u * vec2(5.0, 7.0) + side * 9.0) * 0.5 + n(u * vec2(21.0, 27.0)) * 0.3 + n(u * vec2(160.0, 60.0)) * 0.2;
	vec3 c = mix(vec3(0.90, 0.80, 0.60), vec3(0.985, 0.935, 0.80), smoothstep(0.2, 0.7, f));
	vec2 e = min(u, 1.0 - u); float edge = smoothstep(0.0, 0.09, min(e.y, 1.0 - s) + (f - 0.5) * 0.05);
	c *= mix(vec3(0.80, 0.68, 0.48), vec3(1.0), edge);
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.16, s)) * (1.0 + 0.05 * smoothstep(0.35, 0.2, abs(s - 0.24)));
	COLOR = vec4(c, 1.0);
}
