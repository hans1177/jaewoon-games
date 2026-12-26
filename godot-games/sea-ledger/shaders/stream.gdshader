// 개울·못: 바닥이 비치는 얕은 물, 흐르는 잔물결, 가장자리 거품
shader_type spatial;
render_mode depth_draw_never;
uniform sampler2D ripple : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.10, 0.22, 0.20, 1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 a = texture(ripple, wp.xz * 0.16 + vec2(TIME * 0.05, TIME * 0.02)).xyz; vec3 b = texture(ripple, wp.xz * 0.41 - vec2(TIME * 0.07, -TIME * 0.03)).xyz;
	NORMAL_MAP = normalize((a + b) - 1.0) * 0.5 + 0.5; NORMAL_MAP_DEPTH = 0.55;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = tint.rgb; ALPHA = mix(0.55, 0.92, f); ROUGHNESS = 0.05; SPECULAR = 0.6;
}
