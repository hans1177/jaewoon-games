shader_type spatial;
#include "octo.gdshaderinc"
render_mode cull_back;
#include "res://shaders/mare_character_style.gdshaderinc"
// 바다 괴물의 긴 몸·촉수: 등뼈 점(path)을 따라 관을 휜다. VERTEX.x = 머리 0 → 꼬리 1, VERTEX.y = 둘레 각(0 = 등), 겉무늬는 옆모습 그림의 목 부분을 등→배로 입힌다.
uniform vec3 path[24];
uniform float radius = 2.0;
uniform vec4 taper = vec4(0.8, 1.0, 0.85, 0.05);   // 머리·앞몸·뒷몸·꼬리 굵기
uniform float fin = 0.0;
uniform float fin_n = 40.0;
uniform float belly = 0.0;                          // 촉수 빨판 줄
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 strip = vec4(0.5, 0.95, 0.2, 0.8);    // 그림에서 목이 있는 자리 u0 u1 v등 v배
uniform float rep = 8.0;
uniform float arc[24];                              // 등뼈를 따라 잰 길이(무늬 폭 기준). 굽은 곳에서도 비늘이 늘어나지 않는다
uniform float arc_on = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 aura : source_color = vec3(0.0);
uniform float gone = 0.0;
uniform float sea_y = 0.0;
varying vec2 q; varying float run; varying vec3 rest; varying float wy; varying vec3 nx; varying vec3 nu; varying vec3 nt;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y), mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
vec3 at(float t) {
	float x = clamp(t, 0.0, 1.0) * 23.0; int i = int(min(floor(x), 22.0)); float f = x - float(i);
	vec3 a = path[max(i - 1, 0)]; vec3 b = path[i]; vec3 c = path[i + 1]; vec3 d = path[min(i + 2, 23)];
	return 0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - a - 3.0 * c + d) * f * f * f);
}
float girth(float t) {
	float r = t < 0.12 ? mix(taper.x, taper.y, smoothstep(0.0, 0.12, t)) : mix(taper.y, taper.z, smoothstep(0.12, 0.6, t));
	return radius * (t > 0.6 ? mix(r, taper.w, pow((t - 0.6) / 0.4, 1.3)) : r);
}
void vertex() {
	float t = VERTEX.x; float a = VERTEX.y;
	vec3 p = at(t); vec3 T = normalize(at(t - 0.006) - at(t + 0.006));   // 머리 쪽
	vec3 X = normalize(vec3(1.0, 0.0, 0.0) - T * T.x + vec3(0.0001, 0.0, 0.0)); vec3 U = normalize(cross(X, T));
	float r = girth(t);
	float ridge = exp(-a * a * 90.0);
	float spike = fin * ridge * r * (0.45 + 0.55 * abs(fract(t * fin_n) * 2.0 - 1.0)) * smoothstep(0.02, 0.08, t) * smoothstep(1.0, 0.8, t);
	float low = 1.0 - 0.14 * smoothstep(0.4, 1.0, -cos(a));                      // 배는 조금 납작
	float bump = belly * smoothstep(0.82, 0.98, -cos(a)) * 0.12 * r * (0.5 + 0.5 * sin(t * 260.0));
	vec3 d = X * sin(a) + U * cos(a);
	VERTEX = p + d * (r * low + bump) + U * spike;
	NORMAL = normalize(mix(d, X * sign(a) , min(1.0, ridge * step(0.001, fin) * step(0.001, abs(a)))));
	{ float x = clamp(t, 0.0, 1.0) * 23.0; int i = int(min(floor(x), 22.0)); run = mix(t * rep, mix(arc[i], arc[i + 1], x - float(i)), arc_on); }
	q = vec2(t, a); rest = vec3(t * 60.0, sin(a) * r, cos(a) * r);
	mat3 mv = mat3(MODELVIEW_MATRIX); nx = normalize(mv * X); nu = normalize(mv * U); nt = normalize(mv * T);
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	if (gone > 0.0 && n3(rest * 1.3) < gone * 1.1) discard;
	float m = abs(fract(run * 0.5) * 2.0 - 1.0);
	float v = clamp((1.0 - cos(q.y)) * 0.5, 0.02, 0.98);
	vec2 uv = vec2(mix(strip.x, strip.y, m), mix(strip.z, strip.w, v));
	vec3 c = textureGrad(skin, uv, dFdx(vec2(run * (strip.y - strip.x), v * (strip.w - strip.z))), dFdy(vec2(run * (strip.y - strip.x), v * (strip.w - strip.z)))).rgb;
	vec2 e = vec2(1.6) / vec2(textureSize(skin, 0));
	float hx = dot(texture(skin, uv + vec2(e.x, 0.0)).rgb - texture(skin, uv - vec2(e.x, 0.0)).rgb, vec3(0.33));
	float hy = dot(texture(skin, uv + vec2(0.0, e.y)).rgb - texture(skin, uv - vec2(0.0, e.y)).rgb, vec3(0.33));
	float n1 = n3(rest * vec3(0.5, 0.8, 0.8)); float n2 = n3(rest * vec3(3.0, 4.0, 4.0));
	c *= tint * (0.74 + 0.5 * n1) * (0.88 + 0.24 * n2);
	float gloss = 0.0;
	if (belly > 0.0) {   // 촉수: 머리통과 똑같은 살결 + 빨판 두 줄(옅은 테, 어두운 가운데, 끝으로 갈수록 작다)
		vec3 o = vec3(q.x * 34.0, rest.y, rest.z);
		float under = 3.14159 - abs(q.y); float inb = 1.0 - smoothstep(0.75, 1.05, under);
		vec4 k = octo(o, 1.0 - inb * 0.9); float e2 = 0.07;
		vec3 g3 = vec3(octo(o + vec3(e2, 0, 0), 1.0).a, octo(o + vec3(0, e2, 0), 1.0).a, octo(o + vec3(0, 0, e2), 1.0).a) - k.a;
		NORMAL = normalize(NORMAL - (nx * g3.y + nu * g3.z - nt * g3.x) * 3.0 * (1.0 - inb));
		c = k.rgb;
		float g = q.x * (1.0 - 0.35 * q.x) * 46.0; vec2 s = vec2(fract(g) - 0.5, (under - 0.34) * 2.4); float r = length(s);
		float cup = 1.0 - smoothstep(0.36, 0.44, r);
		c = mix(c, mix(vec3(0.07, 0.03, 0.03), vec3(0.50, 0.37, 0.31), smoothstep(0.10, 0.26, r)) * (0.8 + 0.3 * n1), cup * inb);
		gloss = 1.0;
	}
	float wet = 1.0 - smoothstep(0.0, 2.6, wy - sea_y);
	ALBEDO = mare_toon_color((c * c * 0.30 + c * 0.62) * mix(1.0, 0.62, wet), 1.10, abs(dot(NORMAL, VIEW)));
	vec3 vx = normalize(cross(VIEW, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
	if (gloss < 0.5) NORMAL = normalize(NORMAL + (vx * hx + vec3(0.0, 1.0, 0.0) * hy) * 1.8 + (vec3(n1, n2, n1) - 0.5) * 0.08);
	ROUGHNESS = mix(mix(0.36 + 0.2 * n2, 0.16, wet), 0.62, mare_visual_toon * 0.65); SPECULAR = mix(0.55, 0.24, mare_visual_toon);
	RIM = 0.25; RIM_TINT = 0.4;
	EMISSION = aura * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
}
