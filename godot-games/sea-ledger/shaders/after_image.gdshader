shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.6, 0.8, 1.0);
uniform float alpha = 0.3;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = tint * (0.12 + f) * alpha;
	ALPHA = clamp((0.12 + f) * alpha, 0.0, 1.0);
}
