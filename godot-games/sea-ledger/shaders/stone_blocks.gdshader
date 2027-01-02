// 부두: 발전도에 따라 땅이 바뀐다(오너 2026-12-27 16:01).
// 1 흙바닥·바퀴 자국·물웅덩이 → 2 자갈과 널길 → 3 막돌 포장 → 4 다듬은 돌과 물길 → 5 광장에 고장 무늬.
// 포장은 광장에서 시작해 바깥으로 번진다. 옆은 이끼 낀 석축이고 물 닿는 아래쪽은 젖어 있다.
shader_type spatial;
#include "res://shaders/mare_world_style.gdshaderinc"
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nrm : filter_linear_mipmap, repeat_enable;
uniform vec4 stone : source_color = vec4(0.62, 0.56, 0.47, 1.0);
uniform vec4 earth : source_color = vec4(0.40, 0.31, 0.22, 1.0);
uniform float level = 3.0;
uniform int motif = 0;            // 5단계 무늬: 0 잔돌 1 벽돌 오늬 2 넓은 박석 3 별 새김 4 산호돌 5 널돌
uniform vec3 mid = vec3(0.0);     // 부두 가운데
varying vec3 wp;
varying vec3 wn;
vec3 T(vec2 p, float l) { return pow(texture(tex, vec3(p, l)).rgb, vec3(2.2)) * 2.0; }
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ns(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	if (abs(wn.y) <= 0.6) {   // 옆면 석축
		vec2 q = vec2(abs(wn.z) > 0.6 ? wp.x : wp.z, -wp.y) * 0.17;
		float broad_stone = T(q * 0.13, 8.0).g;
		vec3 c = stone.rgb * T(q, 11.0) * mix(0.72, 1.15, smoothstep(0.5, 1.5, broad_stone));
		float wet = 1.0 - smoothstep(0.2, 1.6, wp.y);
		c = mix(c, stone.rgb * mix(0.84, 1.04, broad_stone), 0.26 * mare_visual_toon);
		c = mix(c, c * vec3(0.32, 0.40, 0.24), wet);
		vec3 n = texture(nrm, vec3(q, 11.0)).rgb;
		vec3 t = abs(wn.z) > 0.6 ? vec3(n.r - 0.5, n.g - 0.5, 0.0) : vec3(0.0, n.g - 0.5, n.r - 0.5);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(t * 2.0, 0.0)).xyz * mix(1.0, 0.26, mare_visual_toon));
		ALBEDO = mare_outdoor_color(c, 1.02, 0.40); ROUGHNESS = mix(n.b, 0.25, wet); SPECULAR = 0.35;
	} else {
		vec2 p = wp.xz - mid.xz;
		float far = length(p * vec2(0.55, 1.0) - vec2(0.0, -10.0));
		float edge = ns(p * 0.35) * 0.5 + ns(p * 1.7) * 0.25;
		float at = level - smoothstep(16.0, 52.0, far) * 0.95 + (edge - 0.375) * 0.8;   // 이 자리의 포장 단계
		float big = ns(p * 0.09);
		// 흙
		float rut = smoothstep(0.55, 0.95, sin(p.x * 0.0 + (p.y + sin(p.x * 0.05) * 3.0) * 1.9)) * smoothstep(9.0, 3.0, abs(p.y - 4.0));
		vec3 dirt = earth.rgb * mix(0.70, 1.12, ns(p * 0.8) * 0.5 + ns(p * 3.1) * 0.3 + ns(p * 11.0) * 0.2) * (1.0 - 0.28 * rut);
		// 걸어서 가까이 볼 때: 모래알과 드문드문 박힌 잔돌(멀면 사라진다)
		float px = max(length(fwidth(p)), 0.0005), near = clamp(0.030 / px, 0.0, 1.0);
		dirt *= mix(1.0, 0.66 + 0.40 * ns(p * 37.0) + 0.34 * ns(p * 96.0), near * mix(1.0, 0.42, mare_visual_toon));
		vec2 si = floor(p * 3.3), sf = fract(p * 3.3) - 0.5 - (vec2(h1(si + 2.0), h1(si + 6.0)) - 0.5) * 0.5;
		float sr = 0.06 + 0.13 * h1(si + 4.0), sd = length(sf * vec2(1.0, 1.0 + 0.6 * h1(si))), rock = step(0.62, h1(si + 12.0));
		float stn = rock * smoothstep(sr, sr * 0.7, sd) * near, shd = rock * smoothstep(sr * 1.7, sr * 0.8, length(sf - vec2(0.03, 0.05))) * near;
		dirt = mix(dirt * (1.0 - 0.45 * shd), stone.rgb * mix(0.42, 0.80, h1(si + 21.0)) * (1.12 - 0.5 * sd / sr), stn);
		float pud = smoothstep(0.71, 0.76, ns(p * 0.16 + 7.3) * 0.75 + ns(p * 0.6) * 0.25 + rut * 0.05);
		float grass = smoothstep(0.62, 0.80, ns(p * 0.22 + 31.0)) * smoothstep(20.0, 42.0, far);
		dirt = mix(dirt, vec3(0.16, 0.20, 0.07) * (0.7 + ns(p * 9.0) * 0.7), grass * 0.8);
		dirt = mix(dirt, earth.rgb * mix(0.84, 1.06, big) * (1.0 - 0.18 * rut), 0.32 * mare_visual_toon);
		// 자갈
		vec2 gi = floor(p * 5.0), gf = fract(p * 5.0) - 0.5;
		float peb = smoothstep(0.42, 0.20, length(gf + (vec2(h1(gi), h1(gi + 3.7)) - 0.5) * 0.35));
		vec3 grav = mix(dirt * 0.85, stone.rgb * mix(0.45, 0.95, h1(gi + 9.1)), peb * 0.85);
		grav = mix(grav, mix(dirt * 0.94, stone.rgb * mix(0.72, 0.96, big), peb * 0.55), 0.28 * mare_visual_toon);
		// 막돌(사진)
		vec2 q = wp.xz * 0.30;
		vec3 cob = stone.rgb * T(q, 7.0) * mix(0.72, 1.15, smoothstep(0.5, 1.5, T(q * 0.07, 8.0).g));
		cob = mix(cob, stone.rgb * 0.62, 0.38); cob = mix(cob, cob * vec3(0.72, 0.66, 0.58), smoothstep(0.9, 1.4, T(q * 0.17, 10.0).g)); cob *= mix(0.78, 1.06, big);
		// 다듬은 돌: 엇갈려 깐 큰 널돌
		vec2 bs = motif == 2 ? vec2(1.9, 1.3) : vec2(1.25, 0.72);
		vec2 b = p / bs; b.x += 0.5 * mod(floor(b.y), 2.0) + h1(vec2(floor(b.y), 2.0)) * 0.2;
		vec2 bi = floor(b), bf = fract(b); vec2 dj = min(bf, 1.0 - bf) * bs; float aa = max(fwidth(p.x) + fwidth(p.y), 0.004);
		float joint = 1.0 - smoothstep(0.012, 0.022 + aa, min(dj.x, dj.y)); joint *= clamp(0.05 / aa, 0.0, 1.0);
		vec3 ash = stone.rgb * mix(0.72, 1.0, h1(bi)) * mix(0.82, 1.08, ns(p * 6.0) * 0.6 + ns(p * 23.0) * 0.4) * mix(0.86, 1.04, big);
		ash = mix(ash, earth.rgb * 0.34, joint * 0.85);
		// 물길: 광장 앞뒤로 두 줄
		float gut = 1.0 - smoothstep(0.16, 0.20, min(abs(p.y - 8.6), abs(p.y + 27.0)));
		ash = mix(ash, vec3(0.05, 0.06, 0.06), gut * 0.8);
		// 고장 광장(5단계): 돌띠로 칸을 나누고 칸 안은 고장 재료로 채운다. 빛깔 차이는 작게 — 천을 깐 것처럼 보이면 안 된다
		vec2 pz = p - vec2(0.0, -11.0);
		float plz = step(abs(pz.x), 45.0) * step(abs(pz.y), 14.0);
		vec2 cell = abs(fract(pz / vec2(9.0, 7.0)) - 0.5) * vec2(9.0, 7.0);
		float band = max(step(4.5 - 0.34, cell.x), step(3.5 - 0.34, cell.y)); float rr = length(pz); band = max(band, step(abs(rr - 6.4), 0.40)); band *= step(6.0, rr);
		vec3 fill = cob * 0.95;                                    // 0 이베리아: 잔돌
		if (motif == 1) { vec2 r = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * p * 3.4; float k = floor(r.x) + floor(r.y); vec2 br = mod(k, 2.0) < 1.0 ? r.xy : r.yx; vec2 id = vec2(floor(br.x), floor(br.y * 0.5)); vec2 f = vec2(fract(br.x), fract(br.y * 0.5)); float mj = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y) * 2.0); fill = mix(vec3(0.27, 0.15, 0.105), vec3(0.36, 0.215, 0.15), h1(id)) * mix(0.62, 1.0, smoothstep(0.03, 0.10, mj)); }
		else if (motif == 2) { fill = ash * mix(0.86, 1.08, h1(bi + 5.0)); }
		else if (motif == 3) { vec2 st = (fract(pz / vec2(9.0, 7.0)) - 0.5) * vec2(9.0, 7.0); vec2 a = abs(st) / 1.5; float sq = max(a.x, a.y), di = (a.x + a.y) * 0.7071; fill = mix(ash, ash * vec3(0.62, 0.66, 0.68), step(min(sq, di), 1.0) - step(min(sq, di), 0.86)); }
		else if (motif == 4) { fill = mix(ash * vec3(1.10, 1.06, 0.98), earth.rgb * 1.1, 0.20 * step(0.6, h1(bi + 2.0))); }
		else if (motif == 5) { fill = ash; }
		vec3 mot = mix(fill, stone.rgb * mix(0.80, 0.98, h1(floor(p * vec2(1.1, 1.1)))) * mix(0.88, 1.05, ns(p * 7.0)), band) * mix(0.84, 1.04, big);
		// 섞기
		vec3 c = mix(dirt, grav, smoothstep(1.35, 1.75, at));
		c = mix(c, cob, smoothstep(2.35, 2.75, at + (peb - 0.5) * 0.2));
		c = mix(c, ash, smoothstep(3.42, 3.50, at));
		float five = smoothstep(4.4, 4.6, level) * plz;
		c = mix(c, mot, five * 0.92);
		c *= mix(1.0, 0.80, smoothstep(0.55, 0.9, ns(p * 0.5 + 50.0)) * 0.6);   // 때
		// 널길: 1·2단계에서 바닷가를 따라
		float low = 1.0 - smoothstep(2.4, 2.8, level);
		float walk = low * step(abs(p.y - 12.4), 1.5) * step(1.5, level);
		float bx = fract(p.x * 1.9); vec3 wood = vec3(0.26, 0.17, 0.10) * mix(0.7, 1.15, h1(vec2(floor(p.x * 1.9), 1.0))) * (0.8 + 0.4 * ns(vec2(p.x * 9.0, p.y * 1.2))) * (0.35 + 0.65 * smoothstep(0.02, 0.07, min(bx, 1.0 - bx)));
		c = mix(c, wood, walk);
		float mud = pud * (1.0 - smoothstep(1.6, 2.4, at)) * (1.0 - walk);
		c = mix(c, earth.rgb * 0.30, mud);
		float cobn = smoothstep(2.3, 2.8, at) * (1.0 - smoothstep(3.3, 3.5, at)) * mix(1.0, motif == 0 ? 1.0 : 0.0, five);
		vec3 n = texture(nrm, vec3(q, 7.0)).rgb;
		vec3 t = vec3(n.r - 0.5, 0.0, n.g - 0.5) * cobn * 2.0;
		t += vec3(ns(p * 4.0 + 1.0) - 0.5, 0.0, ns(p * 4.0 + 9.0) - 0.5) * 0.5 * (1.0 - smoothstep(2.0, 2.7, at)) * (1.0 - mud);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(t, 0.0)).xyz * mix(1.0, 0.26, mare_visual_toon));
		ALBEDO = mare_outdoor_color(c, 1.02, 0.40); ROUGHNESS = mix(mix(0.92, n.b, cobn), 0.06, mud); ROUGHNESS = mix(ROUGHNESS, 0.72, smoothstep(3.4, 3.6, at)); SPECULAR = mix(0.35, 0.7, mud);
	}
}

