shader_type spatial;
render_mode cull_back, diffuse_toon, specular_disabled;

// Only the simple opaque imported StandardMaterial3D path uses this shader.
// Source albedo/normal resources, UVs, vertex colors and geometry are retained.
// One albedo fetch, optional original normal fetch, no screen texture/passes.
uniform sampler2D source_albedo : source_color, hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D source_normal : hint_normal, filter_linear_mipmap, repeat_disable;
uniform vec4 source_tint : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform bool srgb_vertex_color = false;
uniform bool has_normal = false;
uniform float normal_strength = 0.5;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform float surface_roughness = 0.7;
uniform float surface_metallic = 0.0;
uniform float paint_chroma = 1.35;
uniform float paint_strength = 0.75;
varying vec3 paint_vertex;

void vertex() {
	// Compatibility already shades in sRGB; Forward+/Mobile use linear.
	paint_vertex = use_vertex_color ? (srgb_vertex_color && !OUTPUT_IS_SRGB ? pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) : COLOR.rgb) : vec3(1.0);
}

vec3 painted_palette(vec3 c) {
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// Broad painted value planes with soft transitions (not a hard quantizer).
	float q = 0.055 + 0.19 * smoothstep(0.085, 0.15, l)
		+ 0.26 * smoothstep(0.275, 0.34, l)
		+ 0.26 * smoothstep(0.50, 0.57, l)
		+ 0.22 * smoothstep(0.76, 0.83, l);
	float value = mix(l, q, paint_strength);
	vec3 hues = vec3(value) + (c - vec3(l)) * paint_chroma;
	// Cool shadow colors and warm illuminated colors. No invented species hue.
	vec3 tone = mix(vec3(0.87, 0.95, 1.13), vec3(1.09, 1.04, 0.92), smoothstep(0.22, 0.67, l));
	return clamp(hues * tone, vec3(0.0), vec3(1.0));
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 c = texture(source_albedo, uv).rgb * source_tint.rgb * paint_vertex;
	// Work in a consistent linear-color palette on both renderer families.
	if (OUTPUT_IS_SRGB) {
		ALBEDO = pow(painted_palette(pow(max(c, vec3(0.0)), vec3(2.2))), vec3(1.0 / 2.2));
	} else {
		ALBEDO = painted_palette(c);
	}
	ROUGHNESS = surface_roughness;
	METALLIC = surface_metallic;
	SPECULAR = 0.0;
	if (has_normal) {
		NORMAL_MAP = texture(source_normal, uv).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}

void light() {
	float n = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	// Three visible illuminated planes, softened at the transitions. Preserve
	// real light attenuation and shadows. The back face gets ambient only.
	float band = 0.14 * smoothstep(0.0, 0.08, n)
		+ 0.40 * smoothstep(0.25, 0.36, n)
		+ 0.46 * smoothstep(0.62, 0.74, n);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * band / PI;
}
