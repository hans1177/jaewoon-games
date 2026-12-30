shader_type canvas_item;
// 놋쇠 촛대와 초. 불꽃 빛깔 = 상대의 성격, 크기·흔들림 = 속마음
uniform vec3 fire : source_color = vec3(1.0, 0.6, 0.2);
uniform float up = 0.0;      // 활활
uniform float lo = 0.0;      // 파르르
float el(vec2 p, vec2 r) { return (length(p / r) - 1.0) * min(r.x, r.y); }
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
vec3 brass(float x) { return mix(vec3(0.20, 0.11, 0.03), vec3(0.95, 0.74, 0.34), pow(clamp(1.0 - abs(x + 0.30) * 0.95, 0.0, 1.0), 1.4)) + vec3(0.9, 0.8, 0.5) * smoothstep(0.12, 0.0, abs(x + 0.42)) * 0.5; }
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.0)) * vec2(1.0, 1.0);      // 정사각 그림판, 초 가운데 x = 0
	float a = 0.0; vec3 c = vec3(0.0);
	float aa = fwidth(p.x);
	float s;
	// 바닥 그림자
	a = 0.45 * smoothstep(0.30, 0.0, length((p - vec2(0.02, 0.925)) / vec2(1.0, 0.28)));
	// 접시
	s = smoothstep(aa, -aa, el(p - vec2(0, 0.895), vec2(0.235, 0.060)));
	c = mix(c, brass(p.x / 0.235) * 0.75, s); a = max(a, s);
	s = smoothstep(aa, -aa, el(p - vec2(0, 0.880), vec2(0.215, 0.046)));
	c = mix(c, brass(-p.x / 0.215) * 0.45, s);
	// 손잡이 고리
	float r = abs(length((p - vec2(0.245, 0.865)) * vec2(1.0, 1.1)) - 0.045) - 0.012;
	s = smoothstep(aa, -aa, r) * smoothstep(0.205, 0.222, p.x); c = mix(c, brass((p.x - 0.245) / 0.06), s); a = max(a, s);
	// 대와 받침
	float w = 0.040 + 0.030 * smoothstep(0.82, 0.885, p.y) + 0.020 * smoothstep(0.035, 0.0, abs(p.y - 0.80));
	s = smoothstep(aa, -aa, abs(p.x) - w) * step(0.735, p.y) * step(p.y, 0.888); c = mix(c, brass(p.x / w), s); a = max(a, s);
	s = smoothstep(aa, -aa, el(p - vec2(0, 0.735), vec2(0.098, 0.026))); c = mix(c, brass(p.x / 0.098), s); a = max(a, s);
	// 초: 위쪽은 속에서 빛이 비친다
	float cw = 0.060 + 0.005 * n(vec2(p.y * 24.0, sign(p.x) * 3.0));
	float ty = 0.478 + 0.006 * cos(p.x * 60.0);
	s = smoothstep(aa, -aa, abs(p.x) - cw) * smoothstep(-aa, aa, p.y - ty) * step(p.y, 0.735);
	vec3 wax = mix(vec3(0.55, 0.43, 0.28), vec3(0.98, 0.93, 0.80), clamp(1.0 - abs(p.x / cw + 0.25) * 0.8, 0.0, 1.0));
	wax = mix(wax, fire * 1.25 + 0.15, smoothstep(0.64, 0.47, p.y) * 0.62);
	float drip = smoothstep(aa, -aa, length(vec2(p.x - 0.046, max(0.0, abs(p.y - 0.53) - 0.045))) - 0.013);
	c = mix(c, wax, s); a = max(a, s);
	c = mix(c, vec3(0.99, 0.94, 0.82), drip); a = max(a, drip);
	// 심지와 불꽃
	float fl = TIME;
	float sway = 0.012 * sin(fl * 2.3) + lo * 0.030 * sin(fl * 23.0) + 0.012 * up * sin(fl * 11.0);
	float hi = (0.215 + 0.115 * up - 0.085 * lo) * (1.0 + 0.05 * sin(fl * 9.0) + 0.14 * lo * sin(fl * 31.0));
	s = smoothstep(aa, -aa, abs(p.x - sway * 0.2) - 0.005) * step(0.445, p.y) * step(p.y, ty + 0.004); c = mix(c, vec3(0.10, 0.06, 0.04), s); a = max(a, s);
	float y = clamp((0.470 - p.y) / hi, -0.2, 1.4);
	float x = p.x - sway * y * y - (n(vec2(p.y * 14.0 + fl * 5.0, 1.0)) - 0.5) * 0.020 * y;
	float fw = 0.050 * sqrt(max(0.0, y + 0.06)) * (1.0 - smoothstep(0.25, 1.0, y)) * 2.0;
	float f = smoothstep(fw + 0.004, fw * 0.45, abs(x)) * step(-0.06, y) * step(y, 1.0);
	float core = smoothstep(fw * 0.72, 0.0, abs(x)) * smoothstep(0.85, 0.15, y);
	vec3 fc = mix(fire, vec3(1.0, 0.97, 0.86), core);
	fc = mix(fc, vec3(0.20, 0.35, 0.95), smoothstep(0.10, -0.04, y) * 0.5);
	c = mix(c, fc, f); a = max(a, f);
	// 번지는 빛
	float g = exp(-pow(length((p - vec2(sway, 0.40)) * vec2(1.0, 0.9)) / (0.17 + 0.07 * up - 0.05 * lo), 1.25)) * (0.62 + 0.22 * up - 0.22 * lo);
	c = mix(c + fire * g * 0.35, fire, g * (1.0 - a)); a = max(a, g * smoothstep(0.5, 0.36, length(p - vec2(0, 0.42))));
	COLOR = vec4(c, a);
}
