// 건축 재질: 정점 색의 알파 = 재질 번호. 사진 재질 묶음(무늬만)에 나라별 색을 입힌다. 기왓골·창호 살은 계산으로 그린다.
// 10 회벽 · 9 벽돌 · 8 세로 널판 · 7 동아시아 기와 · 6 이엉 · 5 돌 · 4 민무늬 · 3 창호 살 · 2 가로 널판 · 1 서양 기와(붉은색=반원, 회색=돌판)
shader_type spatial;
#include "res://shaders/mare_world_style.gdshaderinc"
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nrm : filter_linear_mipmap, repeat_enable;
varying vec3 lp;
varying vec3 ln;
varying float mid;
varying vec3 base;
varying vec3 ax;
varying vec3 ay;
varying vec3 az;
varying float own;   // 집마다 다른 나이(0 갓 고친 집 ~ 1 오래 버려둔 집)
uniform float age = 0.62;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i + 0.17), h21(i + vec2(1.17, 0.17)), f.x), mix(h21(i + vec2(0.17, 1.17)), h21(i + 1.17), f.x), f.y); }
void vertex() {
	own = clamp(age + (fract(sin(dot(floor(MODEL_MATRIX[3].xz * 2.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.7, 0.0, 1.0);
	VERTEX += vec3(sin(VERTEX.y * 0.9 + VERTEX.z * 0.7), sin(VERTEX.x * 0.55 + VERTEX.z * 0.4) * 0.8, sin(VERTEX.y * 0.8 + VERTEX.x * 0.6)) * 0.07 * own;   // 반듯하지 않은 벽과 처진 지붕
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
	// 세월(오너 16:10): 벗겨진 회벽, 창 밑 물자국, 바랜 나무, 지붕 이끼
	float g1 = vn(q * 0.42 + own * 37.0), g2 = vn(q * 1.7 + 11.0), g3 = vn(q * 6.3);
	if (m == 10) {
		float low = 1.0 - smoothstep(0.4, 5.0, lp.y);
		float pk = g1 * 0.62 + g2 * 0.28 + g3 * 0.10 + low * 0.13; float th = mix(0.90, 0.655, own);
		float peel = smoothstep(th, th + 0.015, pk), lip = smoothstep(th - 0.045, th, pk) * (1.0 - peel);
		float raw = base.b > base.r * 0.80 ? 6.0 : 1.0;   // 흰 벽 속은 막돌, 누런 벽 속은 벽돌
		vec2 rt = q * (raw > 3.0 ? 0.30 : 0.36); vec3 rs = pow(texture(tex, vec3(rt, raw)).rgb, vec3(2.2)) * 2.0; vec3 rn = texture(nrm, vec3(rt, raw)).rgb;
		vec3 under = (raw > 3.0 ? vec3(0.40, 0.355, 0.29) : vec3(0.30, 0.16, 0.105)) * rs;
		c = mix(c * (1.0 + 0.10 * lip), under, peel); n = mix(n, (rn.rg * 2.0 - 1.0) * 1.2, peel); c *= 1.0 - 0.30 * smoothstep(0.985, 1.0, 1.0 - abs(vn(q * 0.9 + 5.0) - 0.5) * 2.0) * own;   // 실금
		float run = vn(vec2(u * 2.6, v * 0.10)) * 0.6 + vn(vec2(u * 7.0, v * 0.22)) * 0.4; c = mix(c, c * vec3(0.62, 0.58, 0.50), smoothstep(0.42, 0.72, run) * 0.9 * own * (1.0 - peel));
		c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.12, 1.03, 0.90), 0.14 + 0.26 * own);   // 볕에 바랜 칠
	} else if (m == 9) { c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.25, 0.98, 0.86), 0.22 + 0.25 * own); c = mix(c, vec3(0.50, 0.46, 0.40), smoothstep(0.62, 0.85, g1 * 0.6 + g2 * 0.4) * 0.35 * own); c *= mix(1.0, 0.72, step(0.90, h21(floor(q * vec2(3.2, 9.0)))) * own); }
	else if (m == 8 || m == 2 || m == 4) { if (max(base.r, max(base.g, base.b)) > 0.035) { float gr = own * (0.35 + 0.5 * g1); c = mix(c, vec3(dot(c, vec3(0.35, 0.40, 0.25))) * vec3(1.08, 1.05, 1.0) * 1.12, gr * 0.75); c *= mix(1.0, 0.62, (1.0 - smoothstep(0.1, 1.6, lp.y)) * own) * mix(0.86, 1.08, g3); } }
	else if (m == 1 || m == 7) {
		vec2 tl = floor(q * vec2(2.2, 2.6)); c *= mix(1.0, mix(0.68, 1.26, h21(tl)), 0.55 * own);
		c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.30, 1.02, 0.80), 0.26 + 0.34 * own);
		float li = smoothstep(0.60, 0.80, g1 * 0.55 + g2 * 0.45); c = mix(c, vec3(0.17, 0.18, 0.075) * mix(0.7, 1.3, g3), li * 0.62 * own); rough = mix(rough, 0.95, li);
		c = mix(c, vec3(0.42, 0.40, 0.26), smoothstep(0.80, 0.90, g3) * smoothstep(0.45, 0.7, g2) * 0.45 * own);
	} else if (m == 6) { c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.05, 1.0, 0.92), 0.55 * own); c = mix(c, vec3(0.12, 0.15, 0.05), smoothstep(0.62, 0.85, g1 * 0.6 + g2 * 0.4) * 0.6 * own); }
	else if (m == 5) { c = mix(c, vec3(0.30, 0.31, 0.22), smoothstep(0.62, 0.82, g2 * 0.6 + g3 * 0.4) * 0.4 * own); }
	// 처마 밑·모서리 때: 집 전체 색이 한 가지로 안 보이게 큰 얼룩
	c *= mix(0.80, 1.12, texture(tex, vec3(q * 0.021 + 0.4, 8.0)).g);
	// Broad pigment planes retain material texture, aged details and window geometry.
	float wash = m == 10 || m == 5 ? 0.38 : (m == 9 || m == 6 ? 0.25 : 0.17);
	if (m == 3 || m == 4) { wash = 0.0; }
	vec3 painted = base * mix(0.88, 1.08, g1) * mix(1.0, 0.90, own);
	c = mix(c, painted, wash * mare_visual_toon);
	NORMAL = normalize(NORMAL + (normalize(vu) * n.x + normalize(vv) * n.y) * 0.8 * mix(1.0, m == 10 ? 0.18 : 0.27, mare_visual_toon));
	ALBEDO = mare_outdoor_color(c * 0.80, 1.03, 0.50); ROUGHNESS = mix(rough, min(rough + 0.06, 1.0), mare_visual_toon); SPECULAR = mix(0.35, 0.25, mare_visual_toon);
}

