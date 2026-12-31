// 강·개울·운하·폭포: 흐르는 결. COLOR.a = 가파른 정도(1 이면 폭포 물보라), COLOR.r = 흐림(흙탕)
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/mare_world_style.gdshaderinc"
uniform vec4 deep : source_color = vec4(0.10, 0.40, 0.45, 1.0);
uniform vec4 shallow : source_color = vec4(0.30, 0.60, 0.58, 1.0);
uniform float speed = 0.5;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float st = COLOR.a; float side = abs(UV.x - 0.5) * 2.0;
	vec2 q = vec2(UV.x * 5.0, UV.y * 0.55 + TIME * speed * (1.0 + st * 5.0));
	float w = n(q) * 0.6 + n(q * vec2(2.3, 2.7) + 5.0) * 0.4;
	vec3 c = mix(deep.rgb, shallow.rgb, smoothstep(0.35, 1.0, side) * 0.8 + w * 0.18);
	c = mix(c, vec3(0.34, 0.30, 0.21), COLOR.r * 0.5);
	float fall = st * smoothstep(0.25, 0.70, n(vec2(UV.x * 16.0, UV.y * 0.9 + TIME * speed * 7.0)) * 0.7 + n(vec2(UV.x * 40.0, UV.y * 2.0 + TIME * speed * 11.0)) * 0.3 + st * 0.18);
	float edge = smoothstep(0.86, 1.0, side) * smoothstep(0.45, 0.7, w) * 0.5;
	c = mix(c, vec3(0.80, 0.86, 0.86), clamp(fall + edge, 0.0, 0.92));
	float gz = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0) * (1.0 - fall);   // 멀리서 비스듬히 보면 하늘빛만 비친다(형광처럼 뜨던 것)
	c = mix(c, vec3(0.36, 0.43, 0.46), gz * 0.8);
	ALBEDO = mare_world_color(c, 1.20, 0.0); EMISSION = ALBEDO * mix(0.45, 0.12, gz); ROUGHNESS = mix(mix(0.32, 0.8, fall), 0.68, mare_visual_toon * 0.55); SPECULAR = mix(0.3, 0.16, mare_visual_toon);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((n(q * 1.7) - 0.5) * 0.35, 0.0, (n(q * 1.7 + 9.0) - 0.5) * 0.35, 0.0)).xyz);
}
