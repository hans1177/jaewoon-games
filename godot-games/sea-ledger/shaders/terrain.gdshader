// 땅: 풀·바위·모래·돌길·눈 사진 재질을 경사와 높이로 섞는다. 정점 색 rgb = 풀빛, a = 돌길 정도. 물가에는 밀려오는 흰 거품.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/mare_world_style.gdshaderinc"
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nrm : filter_linear_mipmap, repeat_enable;
uniform vec4 rock : source_color = vec4(0.5, 0.46, 0.41, 1.0);
uniform vec4 beach : source_color = vec4(0.79, 0.7, 0.53, 1.0);
uniform float snow = 999.0;
uniform float strata = 0.3;
uniform float road_layer = 7.0;     // 7 돌길 · 10 흙길(탐험)
uniform float near_detail = 0.0;    // 눈높이 장면: 무늬를 촘촘히
varying vec3 lp;
varying vec3 ln;
varying vec4 vc;
vec3 T(vec2 p, float l) { return pow(texture(tex, vec3(p, l)).rgb, vec3(2.2)) * 2.0; }
float hh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// 눈높이 땅: 박힌 잔돌 · 마른 금 · 축축한 자리 · 이끼 얼룩. xyz = 색 곱, w = 돌 높이
vec4 close_ground(vec2 p, float road, inout vec2 nn) {
	vec3 k = vec3(1.0); float st = 0.0;
	for (int o = 0; o < 2; o++) {
		float f = o == 0 ? 3.6 : 9.5; vec2 q = p * f + float(o) * 31.0; vec2 i = floor(q);
		for (int a = 0; a < 4; a++) {
			vec2 c = i + vec2(float(a & 1), float(a >> 1)) - step(fract(q), vec2(0.5)); float r = hh(c + 3.7);
			if (r > 0.42 + 0.26 * road) continue;
			vec2 d = q - c - 0.5 - (vec2(hh(c), hh(c + 9.1)) - 0.5) * 0.5; d *= vec2(1.0, 1.0 + 0.6 * hh(c + 5.0)); float l = length(d); float R = 0.10 + 0.24 * hh(c + 2.0);
			float m = smoothstep(R, R * 0.72, l);
			if (m > 0.0) { st = max(st, m); nn += d / R * m * 1.3; k = mix(k, vec3(0.95, 0.98, 1.05) * (0.85 + 0.75 * hh(c + 6.0)), m * 0.85); }
			k *= 1.0 - 0.38 * smoothstep(R * 1.55, R, l) * (1.0 - m);        // 돌 둘레 그늘
		}
	}
	return vec4(k, st);
}
void vertex() {
	lp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; ln = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
}
void fragment() {
	vec2 p = lp.xz; float gentle = near_detail * mare_visual_toon; float coast_paint = mix(0.62, 1.0, near_detail) * mare_visual_toon; float up = normalize(ln).y; float far = smoothstep(200.0, 520.0, -VERTEX.z);
	float big = T(p * 0.011, 8.0).g; float mid = T(p * 0.047 + 0.3, 12.0).g;
	vec3 grain = T(p * mix(mix(0.10, 0.03, far), mix(0.45, 0.28, gentle), near_detail), 12.0);
	vec3 macro_color = mix(vec3(0.70, 0.78, 0.62), vec3(1.18, 1.12, 0.92), smoothstep(0.5, 1.5, big));
	float meso = mix(0.8, 1.15, smoothstep(0.6, 1.4, mid));
	vec3 g = vc.rgb * mix(grain, vec3(0.96), 0.42 * coast_paint) * mix(macro_color, vec3(1.0), 0.45 * coast_paint) * mix(meso, 1.0, 0.45 * coast_paint);
	vec2 side = abs(ln.x) > abs(ln.z) ? lp.zy : lp.xy; side.y = -side.y;
	float rs = mix(mix(0.045, 0.012, far), 0.22, near_detail);
	vec3 r = rock.rgb * T(side * rs, 9.0) * mix(0.72, 1.18, T(side * rs * 0.27, 9.0).g);
	float band = sin(lp.y * 0.55 + (big - 1.0) * 2.5) * 0.5 + sin(lp.y * 1.7 + big * 2.0) * 0.3;
	r *= 1.0 + band * 0.45 * strata;
	r = mix(r, r * vec3(0.62, 0.70, 0.48), smoothstep(0.55, 0.85, up) * 0.6);          // 바위 턱의 이끼·풀
	vec3 s = beach.rgb * T(p * 0.12, 10.0);
	vec3 road_tex = T(p * mix(0.16, mix(0.42, 0.30, gentle), near_detail), road_layer);
	vec3 k = (road_layer > 8.0 ? vec3(0.27, 0.20, 0.13) : vec3(0.36, 0.32, 0.27)) * mix(road_tex, vec3(0.95), 0.36 * coast_paint);
	float rk = smoothstep(0.86, 0.66, up + (big - 1.0) * 0.12);
	float sd = smoothstep(3.6, 2.2, lp.y + (mid - 1.0) * 1.5) * (1.0 - rk) * (1.0 - near_detail);
	float rd = smoothstep(0.35, 0.65, vc.a + (mid - 1.0) * 0.25);
	vec3 c = mix(mix(mix(g, r, rk), k, rd * (1.0 - rk)), s, sd * (1.0 - rd));
	float sn = smoothstep(snow - 14.0, snow + 22.0, lp.y + (big - 1.0) * 45.0) * smoothstep(0.42, 0.68, up);
	c = mix(c, vec3(0.86, 0.90, 0.96), sn);
	c *= mix(0.42, 1.0, smoothstep(-0.4, 1.3, lp.y));                                   // 젖은 물가
	float surf = lp.y + sin(TIME * 0.7 + p.x * 0.05) * 0.35 + (mid - 1.0) * 0.8;
	float foam = smoothstep(0.75, 0.35, surf) * smoothstep(-1.2, 0.1, surf) * smoothstep(0.7, 1.2, T(p * 0.21 + vec2(0.0, TIME * 0.02), 9.0).g);
	c = mix(c, vec3(0.86, 0.90, 0.90), foam * 0.85 * (1.0 - far));
	vec2 n = (texture(nrm, vec3(rk > 0.5 ? side * rs : p * mix(0.16, 0.45, near_detail), rk > 0.5 ? 9.0 : (rd > 0.5 ? road_layer : 12.0))).rg * 2.0 - 1.0) * mix(0.9, 1.4, rk);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(n.x, rk > 0.5 ? n.y : 0.0, rk > 0.5 ? 0.0 : n.y, 0.0)).xyz * mix(mix(1.0, mix(0.26, 0.40, near_detail), mare_visual_toon), 0.25, gentle));
	if (near_detail > 0.5) { vec2 q = lp.xz * 0.028 - vec2(0.82, 0.57) * TIME * 0.10; vec2 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453); c *= mix(mix(0.66, 1.05, smoothstep(0.36, 0.60, mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y))), 1.0, 0.52 * gentle); }   // 구름 그림자(잎과 같은 식)
	float shine = 0.0;
	if (near_detail > 0.5 && -VERTEX.z < 26.0) {
		float nk = smoothstep(26.0, 14.0, -VERTEX.z) * (1.0 - rk);
		float fine = T(p * 1.9, 10.0).g; float moss = smoothstep(1.02, 1.30, T(p * 0.13 + 0.7, 12.0).g); float damp = smoothstep(0.98, 0.72, T(p * 0.09 + 0.2, 10.0).g) * rd;
		vec2 sn2 = vec2(0.0); vec4 cg = close_ground(p, rd, sn2);
		vec3 d = c * mix(1.0, fine, 0.75); d = mix(d, d * vec3(0.70, 0.92, 0.50) * 1.25, moss * 0.55 * (1.0 - cg.a)); d *= cg.xyz; d *= mix(1.0, 0.58, damp); shine = damp * nk;
		c = mix(c, d, nk * mix(1.0, 0.42, gentle));
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(sn2.x, 0.0, sn2.y, 0.0)).xyz * nk * mix(mix(1.0, 0.38, mare_visual_toon), 0.16, gentle));
	}
	ALBEDO = near_detail > 0.5 ? mare_outdoor_color(c * 0.85, 0.90, 0.45) : mare_outdoor_color(c * 0.85, 0.98, 0.35); ROUGHNESS = mix(0.45, 0.95, smoothstep(-0.2, 1.4, lp.y)) * mix(1.0, 0.55, shine); SPECULAR = 0.25;
}

