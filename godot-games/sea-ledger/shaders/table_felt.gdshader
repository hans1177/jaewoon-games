shader_type canvas_item;
// 위에서 내려다본 주점 식탁(오너 2026-12-27 18:33 "카지노 언발란스해"): 닳은 참나무 널 + 손으로 짠 아마천 한 폭 + 촛불 빛. 카지노 천판·테두리는 쓰지 않는다.
uniform float aspect = 1.7778;
uniform vec3 cloth_c : source_color = vec3(0.043, 0.2, 0.25);
uniform float heat = 0.0;        // 더 갈수록 가장자리가 금빛으로 달아오른다
uniform sampler2D oak : source_color, repeat_enable, filter_linear_mipmap;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 q = (UV - 0.5) * vec2(aspect, 1.0);
	float d = min(aspect * 0.5 - abs(q.x), 0.5 - abs(q.y));
	// 널 다섯 장
	float by = (q.y + 0.5) * 5.0 + 0.02 * n(vec2(q.x * 3.0, 1.0));
	float id = floor(by), fy = fract(by);
	float g = n(vec2(q.x * 2.2 + id * 9.0, by * 9.0)) * 0.55 + n(vec2(q.x * 7.0 + id * 3.0, by * 42.0)) * 0.45;
	vec3 wood = mix(vec3(0.17, 0.095, 0.048), vec3(0.40, 0.245, 0.135), g) * (0.86 + 0.28 * h(vec2(id, 3.0)));
	wood *= 0.82 + 0.36 * dot(texture(oak, vec2(q.x * 1.3 + id * 0.37, fy * 0.22 + id * 0.2)).rgb, vec3(0.4));
	wood *= 1.0 - 0.75 * smoothstep(0.030, 0.0, min(fy, 1.0 - fy));                       // 널 틈
	wood *= 1.0 + 0.10 * smoothstep(0.09, 0.03, fy) * smoothstep(0.0, 0.03, fy);
	vec2 mug = q - vec2(-0.62 * aspect * 0.5, 0.30);                                         // 잔 자국
	wood *= 1.0 - 0.22 * smoothstep(0.006, 0.0, abs(length(mug) - 0.055)) * (0.5 + 0.5 * n(mug * 60.0));
	wood *= 1.0 - 0.16 * smoothstep(0.005, 0.0, abs(length(q - vec2(0.36 * aspect, -0.16)) - 0.050)) * (0.4 + 0.6 * n(q * 50.0));
	// 아마천 한 폭: 올이 보이고 끝은 술이 풀렸다
	float hw = aspect * 0.5 - 0.17 + 0.004 * n(vec2(q.y * 9.0, 2.0));
	float hh = 0.395 + 0.004 * n(vec2(q.x * 7.0, 5.0));
	float inx = hw - abs(q.x), iny = hh - abs(q.y);
	float th = 0.5 + 0.25 * sin(q.x * 620.0) + 0.25 * sin(q.y * 620.0);
	vec3 base = mix(cloth_c, vec3(0.42, 0.36, 0.26), 0.26);
	vec3 cl = base * (0.66 + 0.34 * n(q * 6.0) + 0.09 * th + 0.08) + 0.015;
	cl *= 0.94 + 0.10 * n(vec2(q.x * 90.0, q.y * 6.0));
	float ax = abs(abs(q.x) - (hw - 0.070));                                                   // 양 끝 짜 넣은 줄무늬
	cl = mix(cl, vec3(0.60, 0.50, 0.33) * (0.8 + 0.3 * th), smoothstep(0.014, 0.011, ax) * 0.85);
	cl = mix(cl, vec3(0.42, 0.13, 0.08) * (0.8 + 0.3 * th), smoothstep(0.004, 0.002, abs(ax - 0.022)) * 0.9);
	cl *= 1.0 - 0.10 * smoothstep(0.010, 0.0, abs(fract(q.x * 2.1 + 0.02 * sin(q.y * 9.0)) - 0.5) * 0.4);   // 접힌 자국
	float fr = step(0.45, fract(q.y * 74.0)) * step(-0.022 * (0.6 + 0.6 * h(vec2(floor(q.y * 74.0), 1.0))), inx) * step(inx, 0.0);
	float in_ = smoothstep(0.0, 0.002, min(inx, iny));
	float shade = smoothstep(-0.022, 0.0, min(inx, iny)) * (1.0 - in_);
	wood *= 1.0 - 0.45 * shade;
	vec3 c = mix(wood, cl, max(in_, fr * step(0.0, iny) * 0.9));
	// 촛불: 위쪽에서 번지는 빛
	float fl = 0.96 + 0.03 * sin(TIME * 9.0) * sin(TIME * 5.3) + 0.02 * n(vec2(TIME * 4.0, 0.0));
	float li = exp(-dot(q - vec2(0.0, -0.30), q - vec2(0.0, -0.30)) * 1.5) * fl;
	c *= 0.50 + 1.15 * li;
	c += vec3(0.09, 0.045, 0.012) * li;
	c *= 1.0 - 0.35 * smoothstep(0.10, 0.0, d);
	c += vec3(1.0, 0.62, 0.16) * heat * smoothstep(0.16, 0.0, d) * (0.32 + 0.08 * sin(TIME * 6.0));
	COLOR = vec4(c, 1.0);
}
