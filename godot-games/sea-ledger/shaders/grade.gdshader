// 유화 붓결(쿠와하라: 네 방향 중 가장 고른 쪽의 평균색) + 영화식 색 보정. 폰(품질 낮음)에서는 끈다. HUD 아래에만 깔려 글자는 안 뭉갠다.
shader_type canvas_item;
#include "res://shaders/mare_world_style.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float paint = 0.38;
uniform float contrast = 1.05;
uniform float saturation = 1.08;
uniform int reach = 2;           // 붓 크기: 2 보통 · 3 야외 장면(원화처럼 굵게)
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 best = c; float bv = 1e6;
	for (int k = 0; k < 4; k++) {
		vec2 d = vec2(k % 2 == 0 ? -1.0 : 1.0, k < 2 ? -1.0 : 1.0);
		vec3 m = vec3(0.0); vec3 s = vec3(0.0);
		for (int i = 0; i <= reach; i++) { for (int j = 0; j <= reach; j++) {
			vec3 t = texture(screen, SCREEN_UV + vec2(float(i), float(j)) * d * px).rgb; m += t; s += t * t; } }
		float n = float((reach + 1) * (reach + 1)); m /= n; s = abs(s / n - m * m); float v = s.r + s.g + s.b;
		if (v < bv) { bv = v; best = m; }
	}
	c = mix(c, best, paint * mix(1.0, 0.72, mare_visual_toon));
	c = (c - 0.5) * contrast + 0.5;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation * mix(1.0, 1.06, mare_visual_toon));
	c *= mix(vec3(0.97, 1.0, 1.04), vec3(1.04, 1.0, 0.94), smoothstep(0.15, 0.85, l));
	vec2 e = SCREEN_UV - 0.5;
	COLOR = vec4(c * (1.0 - dot(e, e) * 0.36), 1.0);
}
