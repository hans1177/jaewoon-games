shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform float frost = 0.0;
void vertex() { VERTEX += NORMAL * 0.0015; }
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float pulse = 0.75 + 0.25 * sin(TIME * 6.0) * (1.0 - frost);
	ALBEDO = tint * (f * 0.9 + 0.10 + frost * 0.28) * pulse;
	ALPHA = clamp(f + 0.12 + frost * 0.3, 0.0, 1.0);
}
