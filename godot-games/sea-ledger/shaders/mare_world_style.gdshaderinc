// One reversible illustrated palette. No extra texture taps, mesh passes or scene objects.
global uniform float mare_visual_toon;
vec3 mare_world_color(vec3 c, float chroma, float warmth) {
	float l = dot(max(c, vec3(0.0)), vec3(0.2126, 0.7152, 0.0722));
	// Broad, deliberately separated color values; keep some fine texture signal.
	float q = 0.075 + 0.22 * smoothstep(0.08, 0.20, l)
		+ 0.26 * smoothstep(0.28, 0.42, l) + 0.25 * smoothstep(0.49, 0.64, l)
		+ 0.19 * smoothstep(0.74, 0.90, l);
	float value = mix(l, q, 0.62);
	vec3 color = max(vec3(value) + (c - vec3(l)) * chroma * 1.45, vec3(0.0));
	// Cool painted shadows, warm sunlit surfaces and clean blue water.
	vec3 shade = mix(vec3(0.83, 0.97, 1.16), vec3(1.10, 1.05, 0.92), smoothstep(0.18, 0.70, l));
	color *= mix(vec3(1.0), shade, mix(0.65, 1.0, warmth));
	return mix(c, clamp(color, vec3(0.0), vec3(1.0)), mare_visual_toon);
}
