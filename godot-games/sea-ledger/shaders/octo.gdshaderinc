// 크라켄 살결(머리통·촉수·눈꺼풀이 같이 쓴다). p = 미터 자리. 돌려주는 값: rgb 살빛, a 높이
float oh(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float on(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(oh(i), oh(i + vec3(1,0,0)), f.x), mix(oh(i + vec3(0,1,0)), oh(i + vec3(1,1,0)), f.x), f.y), mix(mix(oh(i + vec3(0,0,1)), oh(i + vec3(1,0,1)), f.x), mix(oh(i + vec3(0,1,1)), oh(i + vec3(1,1,1)), f.x), f.y), f.z); }
// 돌기: 칸마다 하나씩 솟은 사마귀. x 높이, y 칸 무작위
vec2 wart(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); float d = 9.0; float id = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 o = vec3(float(x), float(y), float(z)); float r = oh(i + o); vec3 c = o + 0.5 + 0.38 * (vec3(r, fract(r * 7.7), fract(r * 13.3)) * 2.0 - 1.0) - f; float q = length(c) / (0.24 + 0.34 * fract(r * 3.1));
		if (q < d) { d = q; id = r; } }
	return vec2(1.0 - smoothstep(0.35, 1.0, d), id); }
vec4 octo(vec3 p, float back) {
	vec3 q = p + 0.5 * vec3(on(p * 0.8), on(p * 0.8 + 7.0), on(p * 0.8 + 13.0));
	float big = on(q * 0.42); float mid = on(q * 1.5); float fine = on(q * 6.5);
	float fold = pow(1.0 - abs(on(q * vec3(0.9, 1.7, 0.9)) * 2.0 - 1.0), 5.0);               // 가는 주름
	vec2 w = wart(q * 1.15); vec2 w2 = wart(q * 3.0 + 5.0);
	float h = big * 0.5 + mid * 0.32 + fine * 0.10 + w.x * 0.34 * step(0.55, w.y) + w2.x * 0.15 + wart(q * 7.0).x * 0.05 - fold * 0.26;
	vec3 c = mix(vec3(0.140, 0.055, 0.045), vec3(0.215, 0.092, 0.070), mid);
	c = mix(c, vec3(0.075, 0.028, 0.034), smoothstep(0.45, 0.85, big) * 0.65);                 // 짙은 구름무늬
	c = mix(c, vec3(0.36, 0.215, 0.155), smoothstep(0.55, 0.20, big) * smoothstep(0.25, 0.8, mid) * 0.60);
	c = mix(c, vec3(0.44, 0.30, 0.22), w.x * step(0.55, w.y) * 0.24 + w2.x * 0.10);           // 돌기 끝은 옅다
	c *= mix(0.74, 1.10, clamp(h, 0.0, 1.0)); c *= 1.0 - fold * 0.45;
	c = mix(vec3(0.34, 0.215, 0.175) * (0.75 + 0.4 * mid), c, back);
	float l = dot(c, vec3(0.3, 0.6, 0.1)); c = mix(vec3(l), c, 0.80);   // 불꽃처럼 붉지 않게
	return vec4(c * 1.15, h);
}
