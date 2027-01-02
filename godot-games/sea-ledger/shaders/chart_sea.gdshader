// 해도 바다: 종이 결, 해안을 따라 번지는 물결선, 깊이 색, 경위선·방위선, 고른 해역 밝히기. 모두 화면 크기에 맞춰 그때그때 계산해 확대해도 또렷하다.
shader_type canvas_item;
uniform sampler2D field : filter_linear, repeat_enable;   // r 해안까지(바다) g 해안까지(땅) b 깊은 바다
uniform sampler2D zone : filter_nearest, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap, repeat_enable;   // 실제 수심(b)
uniform vec2 center = vec2(0.5, 0.4);
uniform float k = 1280.0;          // 세계 가로 1 이 몇 픽셀인가
uniform vec2 px = vec2(1280.0, 720.0);
uniform vec2 yr = vec2(0.112, 0.71);
uniform float grid_step = 15.0;
uniform float picked = -1.0;
uniform vec4 sea_col : source_color = vec4(0.535, 0.665, 0.610, 1.0);
uniform vec4 deep_col : source_color = vec4(0.425, 0.575, 0.545, 1.0);
uniform vec4 ink : source_color = vec4(0.20, 0.22, 0.17, 1.0);

float h2(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float zone_at(vec2 t) { return floor(texture(zone, t).r * 255.0 / 8.0 + 0.5) - 1.0; }

void fragment() {
	vec2 f = center + (UV - 0.5) * px / k;
	vec2 t = vec2(f.x, (f.y - yr.x) / (yr.y - yr.x));
	vec3 q = texture(field, vec2(t.x, clamp(t.y, 0.0, 1.0))).rgb;
	float texel = k / 4096.0;
	float d = q.r * q.r * 64.0 * texel;      // 해안까지 화면 픽셀
	// 종이 결: 확대 단계 둘을 섞어 늘 같은 굵기로 보이게
	float lv = log2(k) - 6.0; float a = floor(lv); float w = lv - a;
	float n = mix(vn(f * exp2(a) * 5.0) * 0.6 + vn(f * exp2(a) * 17.0) * 0.4, vn(f * exp2(a + 1.0) * 5.0) * 0.6 + vn(f * exp2(a + 1.0) * 17.0) * 0.4, w);
	float fine = vn(UV * px * 0.55) - 0.5;
	vec3 c = mix(sea_col.rgb, deep_col.rgb, clamp(q.b * 0.85 + (n - 0.5) * 0.55, 0.0, 1.0));
	float dp = texture(relief, vec2(t.x, clamp(t.y, 0.0, 1.0))).b;      // 진짜 깊이: 대륙붕은 밝고 바다 밑 골짜기는 짙다
	c = mix(c, vec3(0.640, 0.745, 0.660), (1.0 - smoothstep(0.02, 0.16, dp)) * 0.55);
	c = mix(c, vec3(0.270, 0.430, 0.445), smoothstep(0.30, 0.95, dp) * 0.62);
	float iso = abs(fract(dp * 7.0) - 0.5) / max(fwidth(dp * 7.0), 1e-4);                // 등심선
	c = mix(c, ink.rgb, (1.0 - smoothstep(0.35, 1.2, iso)) * 0.10 * step(0.05, dp));
	c *= 0.93 + 0.14 * n; c += fine * 0.022;
	// 얕은 물은 밝게, 해안선을 따라 잉크 물결선 네 줄
	float sp = max(6.0, 0.75 * texel);
	c = mix(c, vec3(0.70, 0.78, 0.69), (1.0 - smoothstep(0.0, sp * 4.2, d)) * 0.42);
	for (int i = 1; i <= 4; i++) { float r = sp * (float(i) * 0.86 + 0.07 * float(i * i)); c = mix(c, ink.rgb, (1.0 - smoothstep(0.45, 1.25, abs(d - r + (n - 0.5) * 1.6))) * (0.40 - 0.085 * float(i))); }
	// 경위선
	float lon = f.x * 360.0 - 180.0; float ml = (0.5 - f.y) * 6.2831853; float lat = degrees(2.0 * atan(exp(ml)) - 1.5707963);
	float dx = 360.0 / k; float dy = dx * cos(radians(lat));
	vec2 g = vec2(abs(fract(lon / grid_step - 0.5) - 0.5) * grid_step / dx, abs(fract(lat / grid_step - 0.5) - 0.5) * grid_step / dy);
	c = mix(c, ink.rgb, (1.0 - smoothstep(0.3, 1.1, min(g.x, g.y))) * 0.20);
	// 방위선: 대양 한복판 세 곳에서 뻗는 서른두 갈래(항해 지도의 거미줄)
	for (int i = 0; i < 3; i++) { vec2 o = i == 0 ? vec2(0.383, 0.417) : (i == 1 ? vec2(0.722, 0.530) : vec2(0.118, 0.470)); vec2 v = (f - o) * k; float r = length(v); float s = abs(sin(atan(v.y, v.x) * 8.0)) * r / 8.0; c = mix(c, ink.rgb, (1.0 - smoothstep(0.3, 1.0, s)) * 0.10 * smoothstep(20.0, 90.0, r)); }
	if (picked >= 0.0) {   // 고른 해역: 네 칸을 섞어 가장자리를 부드럽게
		vec2 zs = vec2(textureSize(zone, 0)); vec2 zt = t * zs - 0.5; vec2 zi = floor(zt); vec2 zf = smoothstep(0.0, 1.0, zt - zi); float m = 0.0;
		for (int j = 0; j < 4; j++) { vec2 o = vec2(float(j & 1), float(j >> 1)); float wt = (o.x > 0.5 ? zf.x : 1.0 - zf.x) * (o.y > 0.5 ? zf.y : 1.0 - zf.y); m += wt * step(abs(zone_at((zi + o + 0.5) / zs) - picked), 0.5); }
		c = mix(c * 0.90, mix(c, vec3(0.93, 0.80, 0.50), 0.30), smoothstep(0.25, 0.75, m));
	}
	COLOR = vec4(c, 1.0);
}
