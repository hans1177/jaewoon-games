shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.2, 0.12, 0.07);
uniform sampler2D strand : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float cut : hint_range(0, 1) = 0.45;
uniform float lid = 99.0;   // 모자 밑단보다 위(dm)는 숨긴다
void fragment() {
	if (UV2.x > lid) discard;
	vec4 t = texture(tex, UV);
	float s1 = texture(strand, vec2(UV.x * 46.0, UV.y * 1.1)).r;
	float s2 = texture(strand, vec2(UV.x * 17.0 + 0.3, UV.y * 0.7)).r;
	float g = clamp(t.r * 0.62 + (s1 - 0.5) * 0.75 + (s2 - 0.5) * 0.6 + 0.16, 0.0, 1.0);
	ALBEDO = tint * mix(0.25, 1.55, g);
	ALPHA = clamp((t.a - cut) / max(fwidth(t.a), 0.0001) * 0.7 + 0.5, 0.0, 1.0);
	NORMAL = normalize(NORMAL + TANGENT * (s1 - 0.5) * 0.9 + TANGENT * (s2 - 0.5) * 0.6);
	ROUGHNESS = 0.62;
	SPECULAR = 0.30;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += clamp(nl * 0.75 + 0.25, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float th = NORMAL.y * 0.0 + abs(dot(normalize(cross(NORMAL, vec3(1.0, 0.0, 0.0)) + vec3(0.0001)), h));
	SPECULAR_LIGHT += pow(sqrt(max(0.0, 1.0 - th * th)), 40.0) * (0.05) * max(nl, 0.0) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
