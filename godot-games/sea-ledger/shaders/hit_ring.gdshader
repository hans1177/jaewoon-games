shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float k = 0.0;       // 0 시작 … 1 사라짐
uniform float dust = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float rr = 0.15 + 0.80 * k;
	float w = mix(0.035, 0.16, dust) * (1.0 - 0.4 * k);
	float v = n2(vec2(a * 5.0, r * 7.0 - k * 3.0));
	float ring = exp(-pow((r - rr - (v - 0.5) * 0.10 * dust) / w, 2.0));
	float ray = (1.0 - dust) * smoothstep(0.55, 0.95, n2(vec2(a * 9.0, 2.0))) * smoothstep(rr, rr * 0.3, r) * 0.0;
	float e = (ring * mix(1.0, 0.35 + 0.9 * v, max(dust, 0.4)) + ray) * (1.0 - k) * smoothstep(1.0, 0.9, r);
	ALBEDO = tint.rgb * mix(1.5, 1.0, dust);
	ALPHA = clamp(e * tint.a, 0.0, 1.0);
}
