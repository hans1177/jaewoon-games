// 시작 화면의 장부 한 쪽: 가죽 표지 위 양피지, 겹친 책장 결, 모서리 쇠붙이
shader_type canvas_item;
uniform vec2 px = vec2(330.0, 250.0);
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	vec2 p = (UV - 0.5) * px;
	vec2 b = px * 0.5;
	float f = n(UV * px / 90.0) * 0.55 + n(UV * px / 26.0) * 0.28 + n(UV * px * vec2(0.9, 0.12)) * 0.17;
	// 가죽 표지
	float d0 = box(p, b, 9.0);
	vec3 c = mix(vec3(0.17, 0.075, 0.035), vec3(0.30, 0.145, 0.07), f) * (0.85 + 0.3 * n(UV * px * 0.45));
	c *= 0.70 + 0.5 * smoothstep(-b.y, b.y, -p.y);
	float line = smoothstep(1.1, 0.2, abs(d0 + 5.0));
	c = mix(c, vec3(0.86, 0.64, 0.30), line * 0.85);
	// 책장 묶음(오른쪽·아래로 살짝 겹친 결)
	float d1 = box(p - vec2(1.5, 1.5), b - 10.0, 4.0);
	vec3 pages = mix(vec3(0.62, 0.50, 0.32), vec3(0.90, 0.80, 0.60), step(0.5, fract((p.x + p.y) * 0.5)));
	c = mix(c, pages, smoothstep(0.8, -0.8, d1));
	// 맨 위 양피지
	float d2 = box(p + vec2(1.5, 1.5), b - 14.0, 3.0);
	vec3 paper = mix(vec3(0.90, 0.80, 0.60), vec3(0.975, 0.915, 0.765), smoothstep(0.25, 0.75, f));
	paper *= mix(0.74, 1.0, smoothstep(0.0, 26.0, -d2 + (f - 0.5) * 12.0));
	paper *= mix(0.72, 1.0, smoothstep(0.0, 34.0, p.x + b.x - 12.0));
	c = mix(c, paper, smoothstep(0.8, -0.8, d2));
	// 네 모서리 황동
	vec2 q = b - abs(p);
	float br = smoothstep(0.8, -0.8, q.x + q.y - 30.0) * smoothstep(0.8, -0.8, d0);
	float sh = 0.55 + 0.45 * sin((q.x - q.y) * 0.16 + 1.0);
	c = mix(c, mix(vec3(0.36, 0.22, 0.08), vec3(0.98, 0.80, 0.44), sh), br);
	c = mix(c, vec3(0.20, 0.11, 0.04), smoothstep(1.0, 0.2, abs(q.x + q.y - 30.0)) * step(d0, 0.0) * 0.8);
	c = mix(c, vec3(1.0, 0.88, 0.58), smoothstep(3.2, 2.0, length(q - vec2(9.0))) * step(d0, 0.0));
	COLOR = vec4(c, smoothstep(0.8, -0.8, d0));
}
