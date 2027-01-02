shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// 회오리 물기둥·해일 벽: 물결 그림을 위로 감아 올린다. UV.x 둘레, UV.y 0 = 바닥 → 1 = 꼭대기
uniform sampler2D foam_tex : repeat_enable, filter_linear_mipmap;
uniform float power = 1.0;
uniform float spin = 0.5;
uniform float wall = 0.0;      // 1 = 해일(꼭대기에 흰 물마루)
uniform vec3 deep : source_color = vec3(0.05, 0.20, 0.27);
uniform vec3 crest : source_color = vec3(0.80, 0.90, 0.93);
void vertex() {
	float w = sin(UV.x * 18.85 + UV.y * 9.0 - TIME * 5.0) * 0.06 + sin(UV.y * 14.0 - TIME * 7.0) * 0.05;
	VERTEX += NORMAL * w * (0.6 + UV.y) * mix(3.0, 6.0, wall);
}
void fragment() {
	vec2 p = vec2(UV.x * 3.0 + UV.y * 1.6 - TIME * spin, UV.y * 1.7 - TIME * mix(0.55, 0.25, wall));
	float f = texture(foam_tex, p).r * 0.65 + texture(foam_tex, p * 2.3 + 0.37).r * 0.45;
	float top = smoothstep(0.62, 0.98, UV.y);
	float white = smoothstep(0.42, 0.80, f + wall * top * 0.55 + (1.0 - smoothstep(0.0, 0.18, UV.y)) * 0.4);
	float rim = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = mix(deep, crest, white);
	ROUGHNESS = mix(0.12, 0.7, white); SPECULAR = 0.5;
	float edge = mix(1.0 - smoothstep(0.70, 1.0, UV.y + (f - 0.5) * 0.35), 1.0 - smoothstep(0.90, 1.02, UV.y + (f - 0.5) * 0.25), wall);
	ALPHA = clamp(mix(0.30, 0.92, max(white, rim * 0.6)) * edge * power, 0.0, 0.95);
	if (wall > 0.5) ALPHA *= smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
}
