// One reversible illustrated palette. No extra texture taps, mesh passes or scene objects.
global uniform float mare_visual_toon;
vec3 mare_world_color(vec3 c, float chroma, float warmth) {
	float l = dot(max(c, vec3(0.0)), vec3(0.2126, 0.7152, 0.0722));
	// Broad, deliberately separated color values; keep some fine texture signal.
	float q = 0.055 + 0.19 * smoothstep(0.085, 0.15, l)
		+ 0.26 * smoothstep(0.275, 0.34, l) + 0.26 * smoothstep(0.50, 0.57, l)
		+ 0.22 * smoothstep(0.76, 0.83, l);
	// Give buildings, ships and scenery the same more readable painted planes
	// as the imported material path; retain fine texture detail and provenance.
	float value = mix(l, q, 0.78);
	vec3 color = max(vec3(value) + (c - vec3(l)) * chroma * 1.34, vec3(0.0));
	// Cool painted shadows, warm sunlit surfaces and clean blue water.
	vec3 shade = mix(vec3(0.83, 0.97, 1.16), vec3(1.10, 1.05, 0.92), smoothstep(0.18, 0.70, l));
	color *= mix(vec3(1.0), shade, mix(0.65, 1.0, warmth));
	return mix(c, clamp(color, vec3(0.0), vec3(1.0)), mare_visual_toon);
}
