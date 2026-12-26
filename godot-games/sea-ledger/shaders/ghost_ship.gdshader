shader_type spatial;
render_mode blend_mix, unshaded, shadows_disabled;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; VERTEX += NORMAL * 0.02; }
void fragment() {
	float e = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 1.6);
	float f = 0.5 + 0.5 * sin(w.y * 1.3 + w.x * 0.4 + TIME * 1.4);
	ALBEDO = mix(vec3(0.10, 0.22, 0.22), vec3(0.42, 0.95, 0.84), e);
	ALPHA = clamp(0.34 + 0.55 * e + 0.10 * f, 0.0, 0.92);
}
