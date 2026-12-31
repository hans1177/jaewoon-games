// 갈매기: 원을 그리며 활공하다 가끔 날개짓. 자리마다 박자·반지름이 다르다.
shader_type spatial;
#include "res://shaders/mare_character_style.gdshaderinc"
render_mode cull_disabled;
void vertex() {
	float id = MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.61;
	float w = 0.28 + 0.12 * fract(id); float a = TIME * w + id;
	float flap = sin(TIME * 9.0 + id * 5.0) * smoothstep(0.1, 0.7, sin(TIME * 0.6 + id));
	VERTEX.y += abs(VERTEX.x) * (0.18 + 0.55 * flap);
	float bank = 0.45; VERTEX.xy = mat2(vec2(cos(bank), sin(bank)), vec2(-sin(bank), cos(bank))) * VERTEX.xy;
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	float rad = 14.0 + 16.0 * fract(id * 3.7);
	VERTEX.xz = r * (VERTEX.xz + vec2(rad, 0.0));
	VERTEX.y += sin(a * 1.7) * 2.5;
}
void fragment() { ALBEDO = mare_toon_color(vec3(0.86, 0.87, 0.86), 1.0, abs(dot(NORMAL, VIEW))); ROUGHNESS = 0.9; BACKLIGHT = vec3(0.3); }
