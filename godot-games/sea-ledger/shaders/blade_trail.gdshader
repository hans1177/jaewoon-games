shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.85, 0.92, 1.0);
uniform float grade = 1.0;   // 숙련 등급 1~3: 넓이·겹·일렁임이 늘어난다
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float x = UV.x;
	float y = UV.y;
	float wide = mix(2.6, 1.1, (grade - 1.0) * 0.5);
	float body = pow(1.0 - x, 1.7) * pow(smoothstep(0.0, 1.0, y), wide);
	float wisp = mix(1.0, n2(vec2(x * 5.0 - TIME * 3.0, y * 22.0)), clamp(grade - 1.0, 0.0, 1.0) * 0.75);
	float line = smoothstep(0.93, 1.0, y) * pow(1.0 - x, 0.7);
	float line2 = step(1.5, grade) * smoothstep(0.05, 0.0, abs(y - 0.72 - 0.05 * sin(x * 9.0))) * (1.0 - x) * 0.6;
	float a = body * wisp * (0.35 + 0.22 * grade) + line + line2;
	ALBEDO = mix(tint, vec3(1.0), clamp(line * 0.8, 0.0, 1.0)) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
