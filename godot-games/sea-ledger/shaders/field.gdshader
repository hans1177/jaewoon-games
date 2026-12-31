// 들: COLOR.rgb = 작물 빛, COLOR.a = 종류(0 이랑 · 0.33 물 댄 논 · 0.66 풀밭 · 1 흙길)
shader_type spatial;
#include "res://shaders/mare_world_style.gdshaderinc"
render_mode cull_disabled;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float k = COLOR.a; vec3 crop = pow(COLOR.rgb, vec3(2.2)); vec3 soil = vec3(0.20, 0.145, 0.085);
	float g = n(UV * 1.3) * 0.5 + n(UV * 5.0) * 0.3 + n(UV * 17.0) * 0.2; float aa = clamp(1.0 - fwidth(UV.x) * 1.3, 0.0, 1.0);
	vec3 c; float r = 0.95;
	if (k < 0.17) { float row = 0.5 + 0.5 * sin(UV.x * 6.28318); c = mix(mix(soil, crop, 0.62), mix(soil, crop, 0.22 + 0.78 * smoothstep(0.15, 0.80, row + (g - 0.5) * 0.7)), aa) * mix(0.70, 1.10, g) * 0.85; }
	else if (k < 0.5) { float row = 0.5 + 0.5 * sin(UV.x * 7.5) * sin(UV.y * 7.5); c = mix(vec3(0.13, 0.17, 0.17), crop, smoothstep(0.45, 0.8, row + (g - 0.5) * 0.5) * 0.75); r = 0.25; }
	else if (k < 0.83) { c = crop * mix(0.65, 1.2, g); c = mix(c, soil * 1.4, smoothstep(0.66, 0.80, n(UV * 0.6 + 4.0)) * 0.6); }
	else { float rut = smoothstep(0.10, 0.03, abs(abs(UV.x - 0.5) - 0.20)); c = crop * mix(0.70, 1.15, g) * (1.0 - 0.32 * rut); }
	ALBEDO = mare_world_color(c, 1.16, 0.45); ROUGHNESS = mix(r, min(r + 0.10, 1.0), mare_visual_toon); SPECULAR = mix(k > 0.17 && k < 0.5 ? 0.5 : 0.2, 0.15, mare_visual_toon);
}
