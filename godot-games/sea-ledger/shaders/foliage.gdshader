// 잎 무더기 카드: 법선은 나무 가운데에서 바깥쪽 → 한 덩어리처럼 부드러운 명암. 뒤에서 비치는 빛 조금.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic;
varying vec3 tint;
varying float occ;
void vertex() {
	tint = pow(COLOR.rgb, vec3(2.2)); occ = COLOR.a;
	float w = (MODEL_MATRIX[3].x + MODEL_MATRIX[3].z) * 0.2;
	VERTEX.x += sin(TIME * 1.3 + w + VERTEX.y) * 0.010 * VERTEX.y;
}
void fragment() {
	if (UV.x > 1.5) { ALBEDO = tint * mix(0.7, 1.2, fract(sin(floor(UV.y * 9.0)) * 43.7)); }
	else {
		vec4 t = texture(leaves, UV);
		ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.32;
		ALBEDO = t.rgb * tint * 1.5 * occ;
	}
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;   // 카드 앞뒤가 같은 명암
	ROUGHNESS = 0.9; SPECULAR = 0.15; BACKLIGHT = tint * 0.10;
}
