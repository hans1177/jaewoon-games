shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// 물을 뚫고 나온 몸 둘레의 거품 고리(안쪽 진하고 바깥으로 레이스처럼 풀린다)
uniform sampler2D foam_tex : repeat_enable, filter_linear_mipmap;
uniform float r0 = 0.3;
uniform float seed = 0.0;
uniform float power = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = atan(p.y, p.x);
	float l = texture(foam_tex, p * 0.55 + seed + vec2(TIME * 0.03, -TIME * 0.02)).r * 0.7 + texture(foam_tex, p * 1.3 - seed - TIME * 0.05).r * 0.5;
	float ring = smoothstep(r0 * 0.7, r0 * 1.05, r) * pow(1.0 - smoothstep(r0, 1.0, r + 0.08 * sin(a * 3.0 + seed + TIME)), 1.4);
	float wave = 0.5 + 0.5 * sin((r - TIME * 0.18) * 26.0);
	float k = ring * power * (0.75 + 0.35 * wave);
	ALBEDO = vec3(0.86, 0.90, 0.91); ROUGHNESS = 0.8; SPECULAR = 0.1;
	ALPHA = clamp(smoothstep(1.05 - k, 1.25 - k * 0.4, l + k * 0.45), 0.0, 1.0) * 0.9;
}
