// Reversible, inexpensive semi-stylized palette. Zero strength retains the original rendering.
global uniform float mare_visual_toon;
vec3 mare_toon_color(vec3 c, float chroma, float facing) {
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// Retain the original texture detail, skin tones and fabric wear.
	vec3 styled = clamp(mix(vec3(l), c, chroma), 0.0, 1.0);
	// Selective silhouette contrast (no second mesh, screen sampling or thick black outline).
	float edge = mix(0.76, 1.0, smoothstep(0.04, 0.34, facing));
	return mix(c, styled * edge, mare_visual_toon);
}
float mare_toon_light(float n) {
	float x = clamp(n, 0.0, 1.0);
	// Soft transitions, not abrupt binary cel bands.
	float bands = 0.10 + 0.31 * smoothstep(0.10, 0.31, x)
		+ 0.28 * smoothstep(0.40, 0.63, x) + 0.31 * smoothstep(0.73, 0.96, x);
	return mix(n, bands, mare_visual_toon * 0.75);
}
