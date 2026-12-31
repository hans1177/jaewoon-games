shader_type spatial;
render_mode cull_back;
#include "res://shaders/mare_character_style.gdshaderinc"
// 짐승 털: 같은 몸을 조금씩 부풀려 여러 겹 그린다. 털 한 올의 자리는 쉬는 자세의 위치(UV·UV2.x)로 정해 움직여도 미끄러지지 않는다.
// UV2.y = 털 길이(m), TANGENT = 결 방향, COLOR = 털색
uniform float shell = 0.0;      // 0 살갗 … 1 털끝
uniform float len_k = 1.0;
uniform float cell = 250.0;     // 1m 안의 털 다발 수
uniform vec3 sway = vec3(0.0);
uniform float wet = 0.0;
uniform float gone = 0.0;       // 흩어짐 0…1
uniform vec3 aura : source_color = vec3(0.0);   // 정예·보스 고유 빛, 상태 이상 빛
uniform vec3 tint : source_color = vec3(1.0);
uniform float white_coat = 0.0; // 입양 흰빛만: 원래 털결·명암과 코/눈을 보존
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, hint_default_white;   // 참고 시트의 옆모습 털 무늬
uniform vec4 skin_uv = vec4(0.0);      // x0, x배율, y0, y배율 (쉬는 자세의 앞뒤·높이 → 그림 자리)
uniform float skin_k = 0.0;
uniform sampler2D head : source_color, filter_linear_mipmap_anisotropic, hint_default_white;   // 머리 원화: 왼쪽 옆모습, 오른쪽 정면
uniform vec3 head_u = vec3(0.0);      // 옆그림 가로 = u.x + u.y*앞뒤 + u.z*높이
uniform vec3 head_v = vec3(0.0);
uniform float head_x = 0.0;           // 정면 그림 가로 = 0.75 + x*좌우. 0 이면 머리 원화 없음
uniform vec4 eye = vec4(0.0);          // 눈: 옆그림 x·y, 정면 반폭, 크기 → 털 없이 젖은 듯 반짝이게
uniform float front_only = 0.0;       // 귀: 늘 정면 그림
varying float len;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y), mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	len = UV2.y * len_k;
	vec3 rest = vec3(UV, UV2.x);
	float clump = n3(rest * 34.0) - 0.5;
	vec3 dir = normalize(NORMAL * (1.0 - 0.55 * shell) + TANGENT * (0.35 + 1.15 * shell) + vec3(0.0, -0.28 * shell, 0.0) + sway * shell * 3.0 + TANGENT.yzx * clump * 0.55 * shell);
	VERTEX += dir * len * shell * 0.86;
	NORMAL = normalize(NORMAL + TANGENT * clump * 0.5 * smoothstep(0.004, 0.03, len));
}
void fragment() {
	vec3 rest = vec3(UV, UV2.x);
	vec3 q = rest * cell * mix(1.55, 1.0, smoothstep(0.006, 0.03, len));
	vec3 id = floor(q);
	if (gone > 0.0 && n3(rest * 22.0) * 0.7 + n3(rest * 70.0) * 0.3 < gone * 1.1) discard;
	float r = h3(id + 7.0);
	float clump = n3(rest * 60.0);
	float d = length(fract(q) - 0.5);
	if (shell > 0.0) {
		float top = 0.30 + 0.70 * r * (0.65 + 0.6 * clump);
		if (top < shell * 0.96 || d > mix(0.80, 0.24, shell / top)) discard;
	}
	vec3 c = COLOR.rgb; float wet_eye = 0.0;
	if (skin_k > 0.0) {   // 옆면은 그림 그대로, 정면·등·배는 번진 색(늘어난 줄이 안 보이게)
		vec2 su = vec2(skin_uv.x - rest.z * skin_uv.y, skin_uv.z - rest.y * skin_uv.w);
		vec2 fx = dFdx(su) * vec2(1024.0, 512.0); vec2 fy = dFdy(su) * vec2(1024.0, 512.0);
		float lod = max(0.0, 0.5 * log2(max(dot(fx, fx), dot(fy, fy)) + 0.000001));
		vec3 gx = dFdx(rest); vec3 gy = dFdy(rest); float side = abs(normalize(cross(gx, gy) + vec3(0.000000001)).x);
		su += (vec2(h3(id + 1.0), h3(id + 2.0)) - 0.5) * vec2(0.004, 0.008);
		vec3 s = textureLod(skin, su, max(lod, (1.0 - smoothstep(0.12, 0.60, side)) * 5.5)).rgb;
		if (head_x > 0.0) {   // 얼굴: 보는 면에 따라 옆 원화와 정면 원화를 섞는다
			vec3 nr = normalize(cross(gx, gy) + vec3(0.000000001)); float fr = max(front_only, smoothstep(0.42, 0.74, abs(nr.z) + 0.18 * abs(nr.y)));
			float v = head_v.x + head_v.y * rest.z + head_v.z * rest.y; vec2 jit = (vec2(h3(id + 3.0), h3(id + 4.0)) - 0.5) * 0.0035;
			vec2 a = vec2(head_u.x + head_u.y * rest.z + head_u.z * rest.y, v) + jit; vec2 b = vec2(0.75 - abs(rest.x) * head_x, v) + jit;
			vec2 hs = vec2(1152.0, 768.0); vec2 ax = dFdx(a) * hs; vec2 ay = dFdy(a) * hs; vec2 bx = dFdx(b) * hs; vec2 by = dFdy(b) * hs;
			vec3 ha = textureLod(head, vec2(min(a.x, 0.485), a.y), max(0.0, 0.5 * log2(max(dot(ax, ax), dot(ay, ay)) + 0.000001) - 0.4)).rgb;
			vec3 hb = textureLod(head, b, max(0.0, 0.5 * log2(max(dot(bx, bx), dot(by, by)) + 0.000001) - 0.4)).rgb;
			if (eye.w > 0.0) {
				float e1 = length((a - jit - eye.xy) * vec2(1.0, 0.667)); float e2 = length((b - jit - vec2(0.75 - abs(eye.z), eye.y)) * vec2(1.0, 0.667));
				wet_eye = 1.0 - smoothstep(eye.w * 0.72, eye.w, eye.z < 0.0 ? mix(e1, 1.0, step(0.75, fr)) : mix(1.0, e2, step(0.25, fr)));
				if (shell > 0.0 && wet_eye > 0.3) discard;
				if (wet_eye > 0.0) { ha = textureLod(head, a - jit, 0.0).rgb; hb = textureLod(head, b - jit, 0.0).rgb; }
			}
			s = mix(s, mix(ha, hb, fr), max(front_only, smoothstep(0.02, 0.75, COLOR.a)));
		}
		c = mix(c, s * s * 0.25 + s * 0.52, skin_k);
	}
	if (white_coat > 0.0) {
		float tone = dot(c, vec3(0.2126, 0.7152, 0.0722));
		vec3 cream = mix(vec3(0.67, 0.63, 0.56), vec3(0.98, 0.96, 0.91), clamp(tone * 1.85, 0.0, 1.0));
		float dark_face = smoothstep(0.60, 0.95, COLOR.a) * (1.0 - front_only) * (1.0 - smoothstep(0.016, 0.078, tone));
		c = mix(c, mix(cream, c, max(wet_eye, dark_face)), white_coat);
	}
	c *= tint;
	float deep = mix(mix(0.52, 0.72, skin_k), 1.10, pow(shell, 0.8)) * mix(1.0, 0.62 + 0.38, step(len, 0.006));
	if (len < 0.006) deep = mix(0.85, 1.05, shell);
	c *= mix(deep * (0.88 + 0.24 * r) * (0.80 + 0.40 * clump), 0.95, wet_eye);
	vec3 original_fur = mix(c, c * 0.5, wet);
	ALBEDO = mix(mare_toon_color(original_fur, 1.10, abs(dot(NORMAL, VIEW))), original_fur, wet_eye);
	ROUGHNESS = mix(mix(0.78, 0.35, wet), 0.82, mare_visual_toon * 0.65);
	ROUGHNESS = mix(ROUGHNESS, 0.06, wet_eye);
	SPECULAR = mix(mix(0.22, 0.14, mare_visual_toon), 0.75, wet_eye);
	RIM = 0.25 * shell;
	RIM_TINT = 0.7;
	EMISSION = aura * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0) * (0.4 + shell);
	BACKLIGHT = c * 0.25 * shell;
}
