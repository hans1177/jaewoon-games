// 건축 재질: 정점 색의 알파 = 재질 번호. 사진 재질 묶음(무늬만)에 나라별 색을 입힌다. 기왓골·창호 살은 계산으로 그린다.
// 10 회벽 · 9 벽돌 · 8 세로 널판 · 7 동아시아 기와 · 6 이엉 · 5 돌 · 4 민무늬 · 3 창호 살 · 2 가로 널판 · 1 서양 기와(붉은색=반원, 회색=돌판)
shader_type spatial;
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nrm : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
varying vec3 ln;
varying float mid;
varying vec3 base;
varying vec3 ax;
varying vec3 ay;
varying vec3 az;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void vertex() {
	lp = VERTEX; ln = NORMAL; mid = COLOR.a * 10.0;
	base = pow(COLOR.rgb, vec3(2.2));
	mat3 m = mat3(MODELVIEW_MATRIX);
	ax = m[0]; ay = m[1]; az = m[2];
}
void fragment() {
	vec3 a = abs(ln);
	int m = int(mid + 0.5);
	bool sideways = a.x > a.z;
	vec3 vu = sideways ? az : ax; vec3 vv = ay;
	float u = sideways ? lp.z : lp.x; float v = lp.y;
	if (a.y > max(a.x, a.z)) { v = sideways ? lp.x : lp.z; vv = sideways ? ax : az; }
	vec2 q = vec2(u, -v);
	vec3 c = base; float rough = 0.9; vec2 n = vec2(0.0);
	float L = -1.0; vec2 t = q * 0.25; float ns = 1.0; float ts = 1.0;
	if (m == 10) { L = 0.0; t = q * 0.16; ns = 1.2; }
	else if (m == 9) { L = 1.0; t = q * 0.30; }
	else if (m == 8) { L = 2.0; t = q.yx * 0.34; }
	else if (m == 2) { L = 2.0; t = q * 0.34; }
	else if (m == 1) { L = base.r > base.b * 2.0 ? 4.0 : 3.0; t = q * (L > 3.5 ? 0.20 : 0.26); }
	else if (m == 7) { L = 3.0; t = q * 0.45; ns = 0.35; ts = 0.6; }
	else if (m == 6) { L = 5.0; t = q * 0.30; ns = 1.4; }
	else if (m == 5) { L = 6.0; t = q * 0.24; }
	else if (m == 4) { L = 15.0; t = q.yx * 0.5; ts = 0.35; ns = 0.25; }
	if (L >= 0.0) {
		vec3 s = texture(tex, vec3(t, L)).rgb; s = pow(s, vec3(2.2)) * 2.0;
		vec3 nn = texture(nrm, vec3(t, L)).rgb;
		c *= mix(vec3(1.0), s, ts); n = (nn.rg * 2.0 - 1.0) * ns; rough = clamp(nn.b, 0.35, 1.0);
		if (m == 8) { n = n.yx; }
	}
	if (m == 7) {   // 기왓골: 둥근 수키와 줄 + 겹친 단
		float p = u * 2.4; float k = 1.0 - smoothstep(0.15, 0.5, fwidth(p));
		float s = sin(p * 6.28318); float row = fract(v * 1.9);
		c *= mix(0.92, mix(0.50, 1.12, smoothstep(-0.8, 0.5, s)) * mix(0.72, 1.04, smoothstep(0.0, 0.22, row)), k);
		c *= mix(0.84, 1.16, h21(vec2(floor(p), floor(v * 1.9))));
		n.x += cos(p * 6.28318) * -0.8 * k; rough = 0.62;
	} else if (m == 3) {
		vec2 f = fract(q * 3.2); float k = 1.0 - smoothstep(0.1, 0.45, max(fwidth(q.x), fwidth(q.y)) * 3.2);
		c = mix(c * 0.72, mix(c * 0.22, c, step(0.16, f.x) * step(0.16, f.y)), k);
	} else if (m == 4 && max(base.r, max(base.g, base.b)) < 0.035) { rough = 0.14; n *= 0.3; }   // 유리·어두운 구멍은 하늘을 비춘다
	if (m == 10 || m == 9 || m == 5) {   // 빗물 자국·아래쪽 습기·이끼
		float st = texture(tex, vec3(vec2(u * 0.11, v * 0.018), 6.0)).g; float w = texture(tex, vec3(q * 0.045, 8.0)).g;
		c *= mix(0.78, 1.08, smoothstep(0.35, 0.75, st)) * mix(0.72, 1.0, smoothstep(0.3, 2.8, lp.y + w * 1.2));
		c = mix(c, c * vec3(0.62, 0.72, 0.42), (1.0 - smoothstep(0.2, 1.8, lp.y)) * smoothstep(0.55, 0.75, w) * 0.7);
	}
	// 처마 밑·모서리 때: 집 전체 색이 한 가지로 안 보이게 큰 얼룩
	c *= mix(0.80, 1.12, texture(tex, vec3(q * 0.021 + 0.4, 8.0)).g);
	NORMAL = normalize(NORMAL + normalize(vu) * n.x * 0.8 + normalize(vv) * n.y * 0.8);
	ALBEDO = c * 0.80; ROUGHNESS = rough; SPECULAR = 0.35;
}
