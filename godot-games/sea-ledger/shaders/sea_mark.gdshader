// 바다 위 표식: 적 포탄이 떨어질 자리(붉음)·내 조준(금). 가운데부터 차오르고 테두리가 숨 쉰다. 파도에 가려지지 않게 깊이 검사를 끈다.
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.2, 0.1, 1.0);
uniform float fill = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = atan(p.y, p.x);
	float edge = smoothstep(0.90, 0.94, r) * smoothstep(1.0, 0.97, r);
	float dash = smoothstep(0.35, 0.45, abs(fract(a / 6.28318 * 24.0 + TIME * 0.6) - 0.5) * 2.0);
	float body = smoothstep(fill, fill - 0.12, r) * 0.30 * smoothstep(0.0, 0.6, r + 0.25);
	float inner = smoothstep(fill - 0.05, fill, r) * smoothstep(fill + 0.03, fill, r) * step(r, 0.95);
	ALBEDO = tint.rgb * 1.2; ALPHA = clamp(edge * mix(0.55, 1.0, dash) + body + inner * 0.8, 0.0, 1.0) * (0.85 + 0.15 * sin(TIME * 9.0));
}
