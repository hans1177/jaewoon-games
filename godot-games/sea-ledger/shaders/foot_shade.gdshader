shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.03, 0.028, 0.03);
	ALPHA = pow(clamp(1.0 - r, 0.0, 1.0), 1.4) * 0.62;
}
