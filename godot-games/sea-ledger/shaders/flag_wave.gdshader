// 바람에 펄럭이는 깃발: 매달린 쪽은 붙고 끝으로 갈수록 크게 물결친다. 끝은 해졌다.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void vertex() {
	float k = UV.x; float p = TIME * 7.5 - k * 7.0 + MODEL_MATRIX[3].y;
	VERTEX.z += sin(p) * 0.16 * k * 4.0 + sin(p * 1.7 + UV.y * 3.0) * 0.05 * k * 4.0; VERTEX.y -= k * k * 0.35 + cos(p) * 0.05 * k;
	NORMAL = normalize(vec3(-cos(p) * 0.75 * k, 0.15, 1.0));
}
void fragment() {
	vec4 t = texture(tex, UV); float e = fract(sin(floor(UV.y * 26.0) * 12.9) * 43758.5) * 0.10;
	if (UV.x > 0.99 - e || t.a < 0.3) discard;
	ALBEDO = t.rgb; ROUGHNESS = 0.95; BACKLIGHT = vec3(0.10); NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
