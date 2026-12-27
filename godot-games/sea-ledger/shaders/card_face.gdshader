shader_type canvas_item;
// 놀이 카드 앞면: 원화(0.7 비율)가 카드 전체를 꽉 채우고, 그 위에 금속 테·모서리 장식·이름띠가 얹힌다.
uniform sampler2D art : source_color, filter_linear_mipmap;
uniform float art_ratio = 0.7;
uniform float has_art = 1.0;
uniform vec3 tint : source_color = vec3(0.4, 0.3, 0.2);
uniform float gold = 0.0;       // 내가 찾은 카드
uniform float plate = 0.125;    // 이름띠 높이(카드 높이에 대한 비율, 0 = 없음)
uniform float seed = 0.0;
uniform float grow = 2.0;        // 0 그림자 · 1 밑그림(연필) · 2 원화. 사이 값이면 색이 번지며 칠해진다
uniform float tier = -1.0;       // 0 흔함 … 4 전설: 귀할수록 테가 두껍고 조각·보석·빛이 는다(-1 = 놀이용 얇은 테)
uniform float window = 0.0;      // 1 = 원화 자리를 비운다(아래에 살아난 그림이 있다)
const float H = 1.0 / 0.7;
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, H);
	vec2 hs = vec2(0.5, H * 0.5);
	float aa = fwidth(p.x) * 0.9;
	float d = box(p, hs, 0.055);
	float e = 0.002;
	vec2 n = normalize(vec2(box(p + vec2(e, 0), hs, 0.055) - box(p - vec2(e, 0), hs, 0.055), box(p + vec2(0, e), hs, 0.055) - box(p - vec2(0, e), hs, 0.055)) + 1e-5);
	// 원화
	vec2 uv = UV;
	float k = art_ratio / 0.7;
	if (k > 1.02) { uv = (uv - 0.5) * 0.93; uv.x /= k; uv += 0.5; }        // 가로 그림: 안쪽 줄을 잘라 내고 가운데를 채운다
	else if (k < 0.98) uv.y = (uv.y - 0.5) * k + 0.5;
	vec4 a = texture(art, uv) * has_art;
	float vg = length((UV - vec2(0.5, 0.42)) * vec2(1.0, 0.9));
	vec3 paper = mix(vec3(0.97, 0.93, 0.82), mix(vec3(0.80, 0.70, 0.50), tint, 0.18), smoothstep(0.15, 0.75, vg));
	vec3 c = mix(paper, a.rgb, a.a);
	if (grow < 2.0) {
		vec3 bl = textureLod(art, uv, 5.0).rgb;
		vec3 shade = mix(vec3(0.05, 0.06, 0.09), bl * 0.30, 0.55) + 0.03;
		float e1 = 0.0035;
		float g0 = dot(textureLod(art, uv, 1.0).rgb, vec3(0.33));
		float gx = dot(textureLod(art, uv + vec2(e1, 0), 1.0).rgb, vec3(0.33)) - dot(textureLod(art, uv - vec2(e1, 0), 1.0).rgb, vec3(0.33));
		float gy = dot(textureLod(art, uv + vec2(0, e1 * 0.7), 1.0).rgb, vec3(0.33)) - dot(textureLod(art, uv - vec2(0, e1 * 0.7), 1.0).rgb, vec3(0.33));
		float hat = 0.5 + 0.5 * sin((uv.x * 0.9 + uv.y) * 330.0);
		float ink = clamp(length(vec2(gx, gy)) * 3.4 + (1.0 - smoothstep(0.10, 0.55, g0)) * (0.22 + 0.22 * hat), 0.0, 1.0) * mix(1.0, a.a, 0.9);
		vec3 pencil = mix(vec3(0.93, 0.88, 0.76), vec3(0.24, 0.19, 0.16), ink * 0.86);
		vec3 low = mix(shade, pencil, clamp(grow, 0.0, 1.0));
		float wash = clamp(grow - 1.0, 0.0, 1.0);
		float spread = smoothstep(-0.12, 0.05, wash * 1.35 - length((UV - vec2(0.5, 0.45)) * vec2(1.0, 1.2)) + 0.10 * sin(uv.x * 21.0) * sin(uv.y * 17.0) - 0.10 * (1.0 - wash));
		c = mix(low, c, spread);
	}
	// 이름띠
	float top = H * (0.5 - plate);
	if (plate > 0.0) {
		c *= 1.0 - 0.45 * smoothstep(top - 0.10, top, p.y);
		float on = smoothstep(-aa, aa, p.y - top);
		vec3 band = mix(tint * 0.42, tint * 0.20, (p.y - top) / (H * plate));
		c = mix(c, band, on * 0.96);
	}
	// 금속 테
	vec3 lo = mix(vec3(0.25, 0.15, 0.07), vec3(0.48, 0.28, 0.05), gold);
	vec3 hi = mix(vec3(0.80, 0.62, 0.36), vec3(1.0, 0.86, 0.42), gold);
	float w = 0.034;
	float rich = step(-0.5, tier);
	float k5 = clamp(tier, 0.0, 4.0);
	if (rich > 0.5) {   // 청동 → 녹청 은 → 푸른 은 → 자줏빛 금 → 순금
		w = 0.046 + 0.0035 * k5;
		vec3 L0 = vec3(0.17, 0.10, 0.055), H0 = vec3(0.66, 0.47, 0.28);
		vec3 L1 = vec3(0.10, 0.17, 0.13), H1 = vec3(0.68, 0.80, 0.66);
		vec3 L2 = vec3(0.10, 0.14, 0.24), H2 = vec3(0.78, 0.88, 1.0);
		vec3 L3 = vec3(0.24, 0.10, 0.20), H3 = vec3(1.0, 0.78, 0.62);
		vec3 L4 = vec3(0.44, 0.24, 0.04), H4 = vec3(1.0, 0.88, 0.46);
		lo = mix(mix(mix(mix(L0, L1, step(0.5, k5)), L2, step(1.5, k5)), L3, step(2.5, k5)), L4, step(3.5, k5));
		hi = mix(mix(mix(mix(H0, H1, step(0.5, k5)), H2, step(1.5, k5)), H3, step(2.5, k5)), H4, step(3.5, k5));
	}
	float t = clamp(-d / w, 0.0, 1.0);                                       // 0 바깥 → 1 안쪽
	float bev = dot(n, normalize(vec2(-0.6, -0.8))) * (t < 0.5 ? 1.0 : -1.0);   // 볼록한 테
	vec3 metal = mix(lo, hi, 0.50 + 0.42 * bev);
	metal += hi * 0.35 * smoothstep(0.16, 0.0, abs(t - 0.5));
	if (rich > 0.5) {   // 테에 새긴 덩굴: 둘레를 따라 잎과 줄기가 번갈아 돈다
		bool side = hs.x - abs(p.x) < hs.y - abs(p.y);
		float s = side ? p.y : p.x;
		float a1 = (t - 0.5) * 2.0;
		float cell = fract(s * 13.0) - 0.5;
		float stem = abs(a1 - 0.42 * sin(s * 13.0 * 3.14159)) - 0.10;
		float leaf = length(vec2(cell * 1.7, (a1 + 0.30 * sign(sin(s * 13.0 * 3.14159))) * 1.25)) - 0.30;
		float carve = smoothstep(0.10, -0.06, min(stem, leaf)) * smoothstep(0.92, 0.70, abs(a1));
		metal = mix(lo * 0.62, metal, 0.35 + 0.65 * smoothstep(0.62, 0.86, abs(a1)));
		metal = mix(metal, hi * (0.78 + 0.35 * bev), carve);
		metal += hi * 0.30 * carve * smoothstep(0.05, -0.05, abs(leaf + 0.12));
	}
	float sweep = fract((p.x + p.y * 0.6) * 0.42 - TIME * 0.16 + seed);
	metal += vec3(1.0, 0.95, 0.75) * max(gold, rich * step(1.5, k5) * (0.35 + 0.16 * k5)) * smoothstep(0.10, 0.0, abs(sweep - 0.5)) * 0.65;
	float rim = smoothstep(aa, -aa, abs(d + w * 0.5) - w * 0.5);
	c *= 1.0 - 0.55 * smoothstep(w + 0.030, w, -d);                          // 테 안쪽 그늘
	if (plate > 0.0) {
		float ln = smoothstep(aa, -aa, abs(p.y - top) - 0.006);
		c = mix(c, mix(lo, hi, 0.75), ln);
	}
	// 안쪽 네 모서리의 오목한 장식
	vec2 q = hs - w - abs(p);
	float cr = length(q);
	float cor = smoothstep(aa, -aa, cr - 0.070);
	c = mix(c, mix(lo, hi, 0.35 + 0.5 * smoothstep(0.075, 0.0, cr)), cor);
	c = mix(c, lo * 0.4, smoothstep(aa, -aa, abs(cr - 0.070) - 0.004));
	c = mix(c, tint * 1.25 + 0.06, smoothstep(aa, -aa, length(q - 0.026) - 0.014));
	c = mix(c, metal, rim);
	if (rich > 0.5) {   // 네 모서리 받침과 깎은 보석
		float br = 0.074 + 0.005 * k5;
		vec2 g = hs - 0.052 - abs(p);
		float gd = max(abs(g.x) + abs(g.y) - br * 1.05, max(abs(g.x), abs(g.y)) - br * 0.82);
		float gb = smoothstep(aa, -aa, gd);
		vec2 sg = sign(p) * -g;
		c = mix(c, mix(lo, hi, 0.55 + 0.45 * clamp(dot(normalize(sg + 1e-5), vec2(-0.6, -0.8)) * smoothstep(-0.02, 0.0, gd) - 0.1, -1.0, 1.0)), gb);
		c = mix(c, lo * 0.35, smoothstep(aa, -aa, abs(gd + 0.016) - 0.003));
		float gr = length(g) - br * 0.46;
		float ang = atan(sg.y, sg.x);
		float fac = 0.5 + 0.5 * cos(floor(ang * 8.0 / 6.28318 + 0.5) * 6.28318 / 8.0 - 2.2);
		float tab = smoothstep(aa, -aa, length(g) - br * 0.24);
		vec3 gem = mix(tint * (0.35 + 1.25 * fac), tint * 1.5 + 0.10, tab * 0.7) + vec3(1.0) * pow(max(0.0, 1.0 - length(sg - vec2(-0.010, -0.012)) / 0.014), 2.0) * 0.9;
		c = mix(c, gem, smoothstep(aa, -aa, gr));
		c = mix(c, hi, smoothstep(aa, -aa, abs(gr) - 0.004));
		if (k5 > 3.5) {   // 전설: 그림 위로 엷은 금빛 결이 흐른다
			float fo = smoothstep(0.80, 1.0, sin((p.x * 1.2 + p.y) * 9.0 - TIME * 1.1) * 0.5 + 0.5) * (1.0 - rim) * (1.0 - gb);
			c += vec3(1.0, 0.82, 0.42) * fo * 0.16;
		}
	}
	c = mix(c, vec3(0.05, 0.03, 0.02), smoothstep(aa, -aa, abs(d + 0.002) - 0.003) * 0.8);
	c = mix(c, vec3(0.05, 0.03, 0.02), smoothstep(aa, -aa, abs(d + w) - 0.0025) * 0.7);
	float open = window * (1.0 - rim) * (1.0 - cor) * (plate > 0.0 ? 1.0 - smoothstep(-aa, aa, p.y - top + 0.006) : 1.0);
	COLOR = vec4(c, smoothstep(aa, -aa, d) * COLOR.a * (1.0 - open));
}
