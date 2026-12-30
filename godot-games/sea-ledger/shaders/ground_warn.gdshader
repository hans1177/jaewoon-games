shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float k = 0.0;
uniform float inner = 0.0;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float edge = smoothstep(0.06, 0.0, abs(r - 0.96)) + (inner > 0.0 ? smoothstep(0.04, 0.0, abs(r - inner)) : 0.0);
	float fill = step(r, mix(inner, 1.0, k)) * step(inner, r) * step(r, 0.98);
	ALBEDO = mix(vec3(1.0, 0.62, 0.20), vec3(1.0, 0.16, 0.08), k);
	ALPHA = clamp(edge * 0.9 + fill * 0.26, 0.0, 1.0) * step(r, 1.0) * smoothstep(0.0, 0.08, k);
}
