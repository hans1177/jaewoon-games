shader_type canvas_item;
// 살아난 그림(본보기: 폭풍). 원화를 하늘·바다 / 배 / 집으로 나누고, 붓결을 따라 흐르게 한다. 원화에 없는 것은 비·물방울·번개 빛뿐이다.
uniform sampler2D bg : source_color, filter_linear_mipmap;
uniform sampler2D ship : source_color, filter_linear_mipmap;
uniform sampler2D land : source_color, filter_linear_mipmap;
uniform sampler2D full : source_color, filter_linear_mipmap;
uniform sampler2D m1 : filter_linear;    // r,g = 흐르는 방향, b = 바다
uniform sampler2D m2 : filter_linear;    // r = 물보라, g = 등불 빛, b = 깊이
uniform vec2 tilt = vec2(0.0);           // -1~1 기울임
uniform float alive = 1.0;               // 0 = 멈춘 원화
uniform float now = 0.0;
const vec2 R = vec2(1049.0, 1499.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
vec4 flow(sampler2D t, vec2 uv, vec2 v, float per, float off) {   // 두 겹이 번갈아 흘러 끊김이 없다
	float a = fract(now / per + off), b = fract(a + 0.5);
	return mix(texture(t, uv - v * (a - 0.5)), texture(t, uv - v * (b - 0.5)), abs(a * 2.0 - 1.0));
}
float bolt() {   // 7초쯤마다 두 번 번쩍
	float c = floor(now / 6.5), q = fract(now / 6.5) * 6.5 - 2.4 - h(vec2(c, 3.0));
	return (exp(-max(q, 0.0) * 9.0) * step(0.0, q) * 0.75 + exp(-max(q - 0.22, 0.0) * 4.0) * step(0.22, q)) * alive;
}
float swell(vec2 p) { return sin(p.x * 13.0 + p.y * 22.0 + now * 1.35) * 0.6 + sin(p.x * 27.0 - p.y * 35.0 + now * 1.9) * 0.4; }
float rain(vec2 p, float k, float sp, float w) {   // 그림의 빗줄기와 같은 기울기
	p = vec2(p.x + p.y * 0.42, p.y) * vec2(k, k * 0.075);
	float col = floor(p.x); p.y -= now * sp * (0.85 + 0.3 * h(vec2(col, 1.0))) + h(vec2(col, 7.0)) * 9.0;
	float r = h(vec2(col, floor(p.y)));
	return step(0.62, r) * smoothstep(w, 0.0, abs(fract(p.x) - 0.5)) * smoothstep(0.0, 0.7, fract(p.y)) * smoothstep(1.0, 0.92, fract(p.y));
}
void fragment() {
	vec2 uv = (UV - 0.5) * 0.955 + 0.5;                       // 흔들려도 가장자리가 비지 않게
	float brk = 0.5 + 0.5 * sin(now * 0.95 + 0.6);              // 파도가 부두를 때리는 박자
	brk = pow(brk, 3.0) * alive;
	uv += vec2(sin(now * 0.31), cos(now * 0.23)) * 0.0022 * alive;
	vec2 par = tilt * vec2(0.020, 0.013) + vec2(sin(now * 0.42) * 0.004, 0.0) * alive;
	float dep = texture(m2, uv).b;
	vec2 ub = uv - par * (dep - 0.30) * step(0.0, 1.0);
	vec4 a = texture(m1, ub);
	vec2 dir = (a.rg - 0.5) * 2.0;
	float sea = a.b;
	// 하늘과 바다
	vec2 us = ub;
	us.y += sea * swell(ub * vec2(1.0, 1.4)) * (0.0016 + 0.0075 * smoothstep(0.54, 1.0, ub.y)) * alive;
	us.x += sea * cos(ub.x * 17.0 + ub.y * 26.0 + now * 1.2) * 0.0028 * alive;
	vec3 sky = flow(bg, ub, dir * vec2(0.075, 0.052) * alive, 13.0, n(ub * 5.0) * 0.35).rgb;
	vec3 wat = flow(bg, us, dir * vec2(0.040, 0.028) * (0.45 + ub.y) * alive, 4.6, n(ub * 9.0) * 0.5).rgb;
	vec3 c = mix(sky, wat, sea);
	float lum = dot(c, vec3(0.3, 0.6, 0.1));
	// 번개: 구름이 찢어진 자리에서 번진다
	float bl = bolt();
	float core = exp(-pow(length((ub - vec2(0.79, 0.215)) * vec2(1.0, 1.3)) / 0.30, 1.4));
	c += vec3(0.62, 0.74, 1.0) * bl * (1.0 - sea) * (core * (0.30 + 1.9 * lum) + 0.10 + 0.6 * lum);
	c += vec3(0.55, 0.68, 0.95) * bl * sea * smoothstep(0.16, 0.6, lum) * 0.55;
	// 물마루 반짝임
	c += vec3(0.6, 0.75, 0.85) * sea * smoothstep(0.30, 0.75, lum) * 0.16 * n(ub * vec2(60.0, 110.0) + vec2(now * 2.0, -now)) * alive;
	// 배: 물결에 얹혀 갸우뚱, 돛대 끝일수록 크게
	vec2 piv = vec2(0.795, 0.560);
	float sw = swell(piv * vec2(1.0, 1.4)) * alive;
	vec2 sp = uv - par * 0.02 - piv; sp.y += (0.0062 * sin(now * 0.95) + 0.0025 * sw) * alive;
	float an = (0.030 * sin(now * 0.95 + 0.8) + 0.010 * sin(now * 1.7)) * alive;
	vec2 q = sp * R; q = mat2(vec2(cos(an), -sin(an)), vec2(sin(an), cos(an))) * q; sp = q / R + piv;
	sp.x += sin(sp.y * 60.0 + now * 9.0) * 0.0006 * smoothstep(0.52, 0.30, sp.y) * alive;
	vec2 sc = (sp * R - vec2(600.0, 400.0)) / vec2(449.0, 500.0);   // 잘라 둔 배 조각
	vec4 s = texture(ship, sc) * step(0.0, min(sc.x, sc.y)) * step(max(sc.x, sc.y), 1.0);
	s.rgb += vec3(0.95, 0.52, 0.16) * smoothstep(0.10, 0.35, s.r - s.b) * step(0.53, sp.y) * (0.25 * n(vec2(now * 5.0, 2.0)));   // 선미 등
	float foam = smoothstep(0.545, 0.572, sp.y + 0.006 * swell(sp * 4.0));   // 뱃전에 부서지는 물
	c = mix(c, s.rgb * (1.0 + bl * 0.5), s.a * (1.0 - foam * 0.75));
	// 집과 부두
	vec2 ul = uv - par * (dep - 0.30);
	vec2 hook = vec2(205.0, 694.0) / R;                        // 등: 고리에 매달려 흔들린다
	vec2 lp = (ul - hook) * R;
	float lan = smoothstep(58.0, 34.0, length((lp - vec2(2.0, 60.0)) * vec2(1.35, 0.85))) * smoothstep(-4.0, 10.0, lp.y);
	float la = (0.13 * sin(now * 2.1) + 0.05 * sin(now * 3.7)) * alive * lan;
	lp = mat2(vec2(cos(la), -sin(la)), vec2(sin(la), cos(la))) * lp;
	vec2 ull = lp / R + hook;
	vec4 l = texture(land, ull);
	float fl = 0.80 + 0.32 * n(vec2(now * 6.0, 4.0)) + 0.14 * n(vec2(now * 17.0, 9.0));
	float w = texture(m2, ull).g;
	float wet = smoothstep(0.66, 0.74, ul.y);                  // 젖은 돌바닥에 비친 불빛은 일렁인다
	fl *= mix(1.0, 0.75 + 0.5 * n(vec2(ul.x * 40.0, ul.y * 90.0 - now * 1.6)), wet);
	l.rgb *= mix(1.0, mix(1.0, fl, alive), clamp(w * 1.4, 0.0, 1.0));
	l.rgb += vec3(1.0, 0.55, 0.18) * exp(-length((ul - vec2(0.197, 0.507)) * vec2(1.0, 1.43)) * 13.0) * (fl - 0.72) * 0.55 * alive;
	l.rgb += vec3(0.5, 0.62, 0.9) * bl * dot(l.rgb, vec3(0.33)) * 1.1;
	c = mix(c, l.rgb, l.a);
	// 물보라: 솟았다가 흩어진다
	float sm = texture(m2, ul).r;
	vec2 up = vec2(-0.045 - 0.05 * (0.55 - ul.x), -0.095) * (0.55 + 0.85 * brk) * alive;
	vec3 sprayc = flow(full, ul + vec2(0.0, 0.010 * brk), up, 1.75, n(ul * 7.0) * 0.6).rgb;
	sprayc *= 0.92 + 0.42 * brk; sprayc += vec3(0.5, 0.6, 0.8) * bl * 0.25;
	c = mix(c, sprayc, sm * 0.96);
	// 튀어 오르는 물방울
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		vec2 g = ul * vec2(46.0, 66.0) * (1.0 + 0.45 * k);
		g += vec2(now * (1.6 + k), now * (5.5 + 2.0 * k) * (0.7 + 0.3 * sin(ul.x * 9.0)));
		vec2 id = floor(g); vec2 f = fract(g) - 0.5 - (vec2(h(id), h(id + 9.0)) - 0.5) * 0.7;
		float on = step(0.80, h(id + 3.0)) * smoothstep(0.17, 0.03, length(f * vec2(1.0, 0.7)));
		float zone = exp(-pow(length((ul - vec2(0.37, 0.585 - 0.03 * brk)) * vec2(1.0, 1.5)) / (0.17 + 0.09 * brk), 2.0));
		c += vec3(0.80, 0.86, 0.92) * on * zone * (0.25 + 0.75 * brk) * alive;
	}
	c = mix(c, vec3(0.46, 0.52, 0.58), 0.20 * brk * exp(-pow(length((ul - vec2(0.42, 0.56)) * vec2(0.9, 1.5)) / 0.22, 2.0)) * n(ul * 9.0 + vec2(now * 0.8, now * 1.4)));
	// 비
	float rn = rain(uv, 70.0, 2.6, 0.10) * 0.12 + rain(uv + 0.3, 38.0, 2.2, 0.06) * 0.20 + rain(uv + 0.7, 20.0, 1.9, 0.035) * 0.26;
	c += vec3(0.70, 0.80, 0.95) * rn * alive * (0.75 + 1.3 * bl);
	COLOR = vec4(c, 1.0);
}
