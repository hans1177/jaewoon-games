shader_type canvas_item;
// 위에서 내려다본 놀이판: 호두나무 테두리 + 짙은 천 + 옅은 나침반 + 촛불 빛. 나라·사람을 가리키는 것은 없다.
uniform float aspect = 1.7778;
uniform vec3 cloth_c : source_color = vec3(0.043, 0.2, 0.25);
uniform float heat = 0.0;        // 더 갈수록 가장자리가 금빛으로 달아오른다
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 q = (UV - 0.5) * vec2(aspect, 1.0);
	vec2 e = vec2(aspect * 0.5, 0.5) - abs(q);           // 가장자리까지
	float d = min(e.x, e.y);
	// 천: 가는 올과 얼룩
	float weave = 0.5 + 0.25 * sin(UV.x * 1500.0 * aspect) * sin(UV.y * 1500.0) + 0.25 * h(floor(UV * vec2(900.0 * aspect, 900.0)));
	vec3 cloth = mix(cloth_c * 0.72 + 0.012, cloth_c * 1.30 + 0.024, n(q * 5.0) * 0.6 + weave * 0.22);
	// 나침반
	float r = length(q), a = atan(q.y, q.x);
	float star = smoothstep(0.012, 0.0, r - 0.30 * pow(abs(cos(a * 4.0)), 8.0) - 0.05) * 0.5 + smoothstep(0.010, 0.0, r - 0.19 * pow(abs(cos(a * 4.0 + 1.5708)), 10.0) - 0.04) * 0.4;
	float ring = smoothstep(0.0022, 0.0, abs(r - 0.36)) + smoothstep(0.0016, 0.0, abs(r - 0.375)) + smoothstep(0.0016, 0.0, abs(r - 0.33)) * step(0.5, fract(a * 57.2958 / 5.0));
	cloth += vec3(0.55, 0.42, 0.18) * (star * 0.10 + ring * 0.13);
	float line = smoothstep(0.0020, 0.0, abs(d - 0.072));
	cloth = mix(cloth, vec3(0.62, 0.46, 0.20), line * 0.75);
	// 나무
	vec2 g = e.x < e.y ? q.yx : q;
	float grain = n(vec2(g.x * 3.0, g.y * 70.0)) * 0.6 + n(vec2(g.x * 11.0, g.y * 190.0)) * 0.4;
	vec3 wood = mix(vec3(0.115, 0.052, 0.024), vec3(0.30, 0.150, 0.068), grain);
	wood *= 0.72 + 0.5 * smoothstep(0.0, 0.02, d) - 0.45 * smoothstep(0.040, 0.050, d);
	vec3 c = mix(wood, cloth, smoothstep(0.047, 0.050, d));
	c *= 1.0 - 0.55 * smoothstep(0.075, 0.049, d) * step(0.049, d);
	// 촛불: 위쪽 가운데에서 번지는 빛
	float fl = 0.96 + 0.03 * sin(TIME * 9.0) * sin(TIME * 5.3) + 0.02 * n(vec2(TIME * 4.0, 0.0));
	float li = exp(-dot(q - vec2(0.0, -0.36), q - vec2(0.0, -0.36)) * 1.7) * fl;
	c *= 0.52 + 1.25 * li;
	c += vec3(0.10, 0.050, 0.012) * li;
	c += vec3(1.0, 0.62, 0.16) * heat * smoothstep(0.16, 0.0, d) * (0.32 + 0.08 * sin(TIME * 6.0));
	COLOR = vec4(c, 1.0);
}
