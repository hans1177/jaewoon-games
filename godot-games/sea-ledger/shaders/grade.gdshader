// 유화 붓결(쿠와하라: 네 방향 중 가장 고른 쪽의 평균색) + 영화식 색 보정. 폰(품질 낮음)에서는 끈다. HUD 아래에만 깔려 글자는 안 뭉갠다.
shader_type canvas_item;
#include "res://shaders/mare_world_style.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, filter_nearest;
// Same framebuffer; explicit linear read avoids nearest-neighbour block edges.
uniform sampler2D outdoor_screen : hint_screen_texture, filter_linear;
uniform bool outdoor_soft = false;
uniform float paint = 0.38;
uniform float contrast = 1.05;
uniform float saturation = 1.08;
uniform int reach = 2;           // 붓 크기: 2 보통 · 3 야외 장면(원화처럼 굵게)
void fragment() {
	if (outdoor_soft && mare_visual_toon > 0.0) {
		// Materials already carry the illustrated palette. No second
		// luminance posterization, nearest-neighbour brush or 36-tap pass.
		vec3 raw = texture(outdoor_screen, SCREEN_UV).rgb;
		float lum = dot(raw, vec3(0.299, 0.587, 0.114));
		vec3 clean = mix(vec3(lum), raw, 0.95);
		clean = (clean - 0.5) * 1.015 + 0.5;
		clean *= mix(vec3(0.985, 1.0, 1.015), vec3(1.015, 1.0, 0.985), smoothstep(0.12, 0.85, lum));
		vec2 e = SCREEN_UV - 0.5;
		COLOR = vec4(mix(raw, clamp(clean, vec3(0.0), vec3(1.0)), mare_visual_toon) * (1.0 - dot(e,e) * 0.08), 1.0);
	} else {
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
	c = mix(c, best, paint * mix(1.0, 1.25, mare_visual_toon));
	c = (c - 0.5) * contrast + 0.5;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation * mix(1.0, 1.17, mare_visual_toon));
	c *= mix(vec3(0.97, 1.0, 1.04), vec3(1.04, 1.0, 0.94), smoothstep(0.15, 0.85, l));
	// Stronger illustration on the existing high-quality 3D layer, HUD untouched.
	float tone = dot(c, vec3(0.299, 0.587, 0.114));
	float poster = 0.07 + 0.24 * smoothstep(0.11, 0.25, tone)
		+ 0.25 * smoothstep(0.34, 0.48, tone) + 0.24 * smoothstep(0.57, 0.71, tone)
		+ 0.18 * smoothstep(0.79, 0.93, tone);
	vec3 stylized = c + vec3((poster - tone) * 0.64);
	stylized *= mix(vec3(0.84, 0.98, 1.15), vec3(1.10, 1.05, 0.93), smoothstep(0.20, 0.72, tone));
	c = mix(c, clamp(stylized, vec3(0.0), vec3(1.0)), mare_visual_toon);
	vec2 e = SCREEN_UV - 0.5;
	COLOR = vec4(c * (1.0 - dot(e, e) * 0.36), 1.0);
	}
}

