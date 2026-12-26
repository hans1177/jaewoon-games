shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float petal = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float streak = exp(-p.x * p.x * 7.0) * (1.0 - p.y * p.y);
	float leaf = smoothstep(1.0, 0.7, length(p * vec2(1.0, 1.0 + 0.6 * p.x)));
	float a = mix(streak, leaf, petal);
	ALBEDO = COLOR.rgb * a * COLOR.a * mix(1.6, 0.9, petal);
	ALPHA = a * COLOR.a;
}
