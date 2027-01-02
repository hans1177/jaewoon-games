// 개울·못: 바닥이 비치는 얕은 물, 흐르는 잔물결, 가장자리 거품
shader_type spatial;
render_mode depth_draw_never;
#include "res://shaders/mare_world_style.gdshaderinc"
uniform sampler2D ripple : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.10, 0.22, 0.20, 1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 a = texture(ripple, wp.xz * 0.16 + vec2(TIME * 0.05, TIME * 0.02)).xyz; vec3 b = texture(ripple, wp.xz * 0.41 - vec2(TIME * 0.07, -TIME * 0.03)).xyz;
	NORMAL_MAP = normalize((a + b) - 1.0) * 0.5 + 0.5; NORMAL_MAP_DEPTH = mix(0.55, 0.27, mare_visual_toon);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mare_world_color(tint.rgb, 1.20, 0.0); ALPHA = mix(0.55, 0.92, f); ROUGHNESS = mix(0.05, 0.32, mare_visual_toon); SPECULAR = mix(0.6, 0.23, mare_visual_toon);
}
