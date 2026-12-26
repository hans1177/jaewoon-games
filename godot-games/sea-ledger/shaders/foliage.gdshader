// 잎 무더기 카드: 법선은 나무 가운데에서 바깥쪽 → 한 덩어리처럼 부드러운 명암. 뒤에서 비치는 빛 조금.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic;
varying vec3 tint;
varying float occ;
varying vec3 wp;
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
void vertex() {
	tint = pow(COLOR.rgb, vec3(2.2)); occ = COLOR.a;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = (MODEL_MATRIX[3].x + MODEL_MATRIX[3].z) * 0.2;
	VERTEX.x += sin(TIME * 1.3 + w + VERTEX.y) * 0.010 * VERTEX.y;
}
void fragment() {
	if (UV.x > 1.5) {   // 나무껍질: 세로로 갈라진 골 + 아래쪽 이끼
		float a = atan(NORMAL.x, NORMAL.z) * 3.0 + wp.x * 6.0 + wp.z * 6.0;
		float r = vn(vec2(a * 2.2, wp.y * 1.6)) * 0.6 + vn(vec2(a * 6.0, wp.y * 5.0)) * 0.4;
		ALBEDO = mix(tint * mix(0.45, 1.15, smoothstep(0.25, 0.65, r)), vec3(0.09, 0.13, 0.04), smoothstep(0.55, 0.85, vn(wp.xz * 2.0 + wp.y)) * 0.35);
	}
	else {
		vec4 t = texture(leaves, UV);
		ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.32;
		float dry = vn(wp.xz * 0.11) * 0.65 + vn(wp.xz * 0.6) * 0.35;   // 자리마다 마른 풀·젖은 풀
		vec3 c = t.rgb * tint * mix(vec3(0.72, 0.86, 0.66), vec3(1.22, 1.08, 0.80), smoothstep(0.3, 0.72, dry));
		c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.84);
		ALBEDO = c * 1.12 * occ * occ;
	}
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;   // 카드 앞뒤가 같은 명암
	ROUGHNESS = 0.9; SPECULAR = 0.15; BACKLIGHT = UV.x > 1.5 ? vec3(0.0) : vec3(0.10, 0.15, 0.04);
}
