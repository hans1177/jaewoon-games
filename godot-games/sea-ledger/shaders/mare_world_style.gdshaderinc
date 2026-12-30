// One reversible world palette, no additional texture taps, mesh passes or scene objects.
global uniform float mare_visual_toon;
vec3 mare_world_color(vec3 c, float chroma, float warmth) {
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 color = max(mix(vec3(l), c, chroma), vec3(0.0));
	color *= mix(vec3(1.0), vec3(1.045, 1.012, 0.968), warmth * smoothstep(0.06, 0.70, l));
	return mix(c, color, mare_visual_toon);
}
