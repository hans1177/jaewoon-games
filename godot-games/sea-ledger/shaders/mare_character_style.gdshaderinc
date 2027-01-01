// Illustrated character palette. Zero strength retains the original rendering.
global uniform float mare_visual_toon;
vec3 mare_toon_color(vec3 c, float chroma, float facing) {
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float material = smoothstep(1.0, 1.2, chroma); // less stylization on skin, more on dyed cloth
	float q = 0.065 + 0.21 * smoothstep(0.07, 0.18, l)
		+ 0.28 * smoothstep(0.27, 0.42, l) + 0.26 * smoothstep(0.49, 0.64, l)
		+ 0.18 * smoothstep(0.76, 0.92, l);
	float value = mix(l, q, mix(0.33, 0.70, material));
	vec3 styled = clamp(vec3(value) + (c - vec3(l)) * chroma * mix(1.0, 1.38, material), 0.0, 1.0);
	// Soft ink-colored silhouette rather than a second outline mesh.
	float edge = mix(0.44, 1.0, smoothstep(0.06, 0.28, facing));
	styled *= mix(vec3(0.84, 0.91, 1.04), vec3(1.0), edge) * edge;
	return mix(c, styled, mare_visual_toon);
}
float mare_toon_light(float n) {
	float x = clamp(n, 0.0, 1.0);
	// Three visibly separate painted light values, with a small smooth transition.
	float bands = 0.12 + 0.37 * smoothstep(0.22, 0.35, x)
		+ 0.51 * smoothstep(0.62, 0.75, x);
	return mix(n, bands, mare_visual_toon * 0.96);
}
