shader_type spatial;
render_mode cull_disabled;
// 손때 묻은 무기: 나무(기름 먹은 결·긁힘·모서리 닳음), 쇠(간 자국·곰보·녹·그을음), 놋(손 닿은 곳만 반들). 그림은 자루 길이(y)를 따라 놓는다.
uniform int kind = 0;                      // 0 나무 · 1 갈아 낸 쇠 · 2 검은 쇠 · 3 놋
uniform vec3 base : source_color = vec3(0.23, 0.12, 0.055);
uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float soot_y = 99.0;               // 총구·약실: 이 높이 둘레가 그을렸다
uniform float soot_y2 = 99.0;
uniform float wear = 1.0;
// 사냥 장면 전용 장식. 실제 물리나 판정에 연결하지 않는 화면상의 연출 값.
uniform int cosmetic_role = 0;
uniform float display_pose : hint_range(0.0, 1.0) = 0.0;
uniform vec2 display_span = vec2(0.0, 1.0);
varying vec3 lp;
varying vec3 ln;
float h3(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x) {
	vec3 i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fb(vec3 p) { return n3(p) * 0.55 + n3(p * 2.1 + 3.1) * 0.29 + n3(p * 4.3 + 7.7) * 0.16; }
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	if (cosmetic_role == 1 || cosmetic_role == 2) {
		float span = max(display_span.y - display_span.x, 0.001);
		float p = clamp((VERTEX.y - display_span.x) / span, 0.0, 1.0);
		// 단순 화면 연출: 양 끝과 중앙은 고정한 채 중간의 그림만 살짝 변형.
		float ripple = sin(p * TAU);
		VERTEX.x += span * 0.028 * ripple * ripple * display_pose;
	}
}
void fragment() {
	if (cosmetic_role == 4) {
		// 기존 색상 영역을 장식 재질로 읽는다. 모형의 외곽/꼭짓점은 건드리지 않는다.
		vec3 c0 = COLOR.rgb;
		float feather = smoothstep(0.58, 0.84, min(c0.r, c0.g));
		float cool = 1.0 - smoothstep(0.04, 0.20, abs(c0.r - c0.b));
		float metal_art = cool * (1.0 - feather);
		float grain_art = fb(lp * vec3(420.0, 420.0, 55.0));
		float weave_art = fb(lp * vec3(110.0, 110.0, 340.0));
		float near_art = 1.0 - smoothstep(0.0006, 0.006, length(fwidth(lp)));
		vec3 c = c0 * mix(0.72, 1.13, grain_art);
		float feather_art = smoothstep(0.3, 0.7, sin((lp.z + abs(lp.x) + abs(lp.y)) * 390.0) * 0.5 + 0.5);
		vec3 feather_tone = c0 * mix(0.69, 1.09, weave_art) * mix(0.82, 1.0, feather_art * near_art);
		c = mix(c, feather_tone, feather * near_art);
		c = mix(c, c * vec3(0.78, 0.81, 0.84), metal_art * 0.6);
		ALBEDO = c;
		METALLIC = metal_art * 0.40;
		ROUGHNESS = mix(0.82, 0.46, metal_art);
	} else {
	vec3 a = abs(ln);
	vec2 uv = a.x > a.z ? lp.zy : lp.xy;
	float close = 1.0 - smoothstep(0.0006, 0.004, fwidth(lp.y));       // 멀면 잔무늬를 지워 어른거리지 않게
	float big = fb(lp * vec3(26.0, 9.0, 26.0));
	float fine = mix(0.5, fb(lp * vec3(420.0, 60.0, 420.0)), close);
	float edge = clamp(length(fwidth(NORMAL)) * 1.1 - 0.10, 0.0, 1.0) * step(0.25, close);
	float ding = smoothstep(0.80, 0.90, n3(lp * vec3(210.0, 85.0, 210.0))) * close;
	float hand = exp(-pow((lp.y + 0.02) * 7.0, 2.0)) + 0.7 * exp(-pow((lp.y - 0.36) * 8.0, 2.0));   // 손이 닿는 두 자리
	float scr = smoothstep(0.90, 0.985, n3(vec3(uv.x * 900.0 + uv.y * 260.0, uv.y * 26.0, 3.0))) * smoothstep(0.45, 0.65, n3(lp * 38.0)) * close;
	float soot = max(exp(-abs(lp.y - soot_y) * 26.0), exp(-abs(lp.y - soot_y2) * 22.0));
	vec3 c;
	float ro;
	float me;
	float bump = 0.0;
	if (kind == 0) {
		vec3 g = texture(wood, vec2(uv.x * 7.0, uv.y * 0.55)).rgb;
		float lum = dot(g, vec3(0.33));
		c = base * mix(0.55, 1.45, smoothstep(0.10, 0.70, lum)) * mix(vec3(1.0), vec3(0.72, 0.62, 0.55), smoothstep(0.35, 0.75, n3(lp * vec3(9.0, 3.0, 9.0))));
		c *= 0.80 + 0.45 * fine;                                             // 가는 숨구멍
		c = mix(c, c * vec3(0.40, 0.34, 0.30), clamp(hand * (0.45 + 0.7 * big) + smoothstep(0.45, 0.85, big) * 0.45, 0.0, 0.85) * wear);   // 손기름과 때
		c = mix(c, base * 1.9 + vec3(0.03, 0.02, 0.012), max(edge * 0.40, scr * 0.55) * wear);  // 모서리와 긁힌 자리는 속나무
		c *= 1.0 - 0.45 * ding * wear;
		ro = mix(0.50, 0.84, big) + 0.10 * scr - 0.18 * clamp(hand, 0.0, 1.0);
		me = 0.0;
		bump = lum * 0.6 + fine * 0.35 - ding * 0.9 - scr * 0.5;
	} else {
		float pit = smoothstep(0.58, 0.86, fine) * 0.7;
		float rust = smoothstep(0.50, 0.86, big + 0.30 * (fine - 0.5)) * wear * (kind == 3 ? 0.35 : 1.0);
		c = base * (0.72 + 0.42 * n3(vec3(uv.x * 700.0, uv.y * 40.0, 1.0)) * close + 0.20 * big);
		ro = (kind == 1 ? 0.30 : 0.48) + 0.22 * fine;
		me = kind == 1 ? 0.92 : 0.80;
		c = mix(c, base * 1.9 + 0.05, max(edge * 0.8, scr * 0.8) * wear);
		ro = mix(ro, 0.22, max(edge, scr) * 0.7);
		vec3 rc = kind == 3 ? vec3(0.055, 0.075, 0.045) : mix(vec3(0.085, 0.034, 0.013), vec3(0.17, 0.065, 0.020), fine);
		c = mix(c, rc, rust * 0.85);
		ro = mix(ro, 0.92, rust);
		me = mix(me, 0.10, rust);
		c *= 1.0 - 0.35 * pit * wear;
		bump = -pit * 0.6 - scr * 0.5 + rust * 0.25;
	}
	c = mix(c, vec3(0.012, 0.011, 0.010), clamp(soot, 0.0, 1.0) * 0.85 * (0.6 + 0.4 * big));
	ro = mix(ro, 0.95, soot * 0.8);
	me *= 1.0 - 0.6 * soot;
	if (cosmetic_role == 2) {
		// 매트한 짙은 색 장식. 색과 광택 차이만 만든다.
		c *= mix(0.78, 1.15, big);
		ro = mix(0.56, 0.72, fine);
	}
	if (cosmetic_role == 3) {
		float fabric_art = fb(lp * vec3(180.0, 240.0, 180.0));
		c = base * mix(0.70, 1.26, fabric_art) * mix(0.86, 1.12, big);
		ro = 0.9;
		bump = fabric_art * 0.45;
	}
	ALBEDO = c;
	ROUGHNESS = clamp(ro, 0.18, 1.0);
	METALLIC = me;
	vec3 vp = VERTEX;   // 높낮이로 결을 세운다
	vec3 dx = dFdx(vp), dy = dFdy(vp);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 gr = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2) * 0.0011 * close;
	NORMAL = normalize(abs(det) * NORMAL - gr);
	}
}
