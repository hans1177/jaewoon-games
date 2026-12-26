// 입던 옷: 햇볕에 바랜 얼룩, 불에 탄 듯 짙은 때, 발목 쪽 흙먼지(오너 2026-12-26 "너무 깔끔하다"). wear 0 새 옷 … 1 뱃일꾼
uniform float wear = 0.5;
varying float lift;      // 발밑에서의 높이(m)
float _wh(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }
float _wn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(_wh(i), _wh(i + vec2(1.0, 0.0)), f.x), mix(_wh(i + vec2(0.0, 1.0)), _wh(i + vec2(1.0, 1.0)), f.x), f.y); }
vec4 worn(vec3 c, float rough, vec2 uv) {
	float big = _wn(uv * 5.0) * 0.6 + _wn(uv * 13.0) * 0.4;
	float fine = _wn(uv * 46.0) * 0.6 + _wn(uv * 120.0) * 0.4;
	float lum = dot(c, vec3(0.3, 0.6, 0.1));
	float fade = smoothstep(0.42, 0.78, big) * wear;
	c = mix(c, mix(vec3(lum), c, 0.55) * 1.35 + vec3(0.018, 0.015, 0.010), fade * 0.62);             // 바램
	float grime = (1.0 - smoothstep(0.20, 0.52, big)) * smoothstep(0.30, 0.75, fine) * wear;
	c = mix(c, c * vec3(0.42, 0.36, 0.30), grime * 0.75);                                            // 때
	float mud = (1.0 - smoothstep(0.05, 0.62, lift + (fine - 0.5) * 0.30)) * wear;
	c = mix(c, vec3(0.115, 0.080, 0.050) * (0.7 + 0.6 * fine), mud * 0.62);                          // 흙먼지
	c *= 1.0 + (fine - 0.5) * 0.34 * wear;                                                           // 고르지 않은 물들임
	return vec4(c, mix(max(rough, 0.55), 1.0, max(max(fade, mud), grime) * 0.6));
}
