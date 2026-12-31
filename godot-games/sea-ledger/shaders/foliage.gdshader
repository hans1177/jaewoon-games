// 잎 무더기 카드: 법선은 나무 가운데에서 바깥쪽 → 한 덩어리처럼 부드러운 명암. 뒤에서 비치는 빛 조금.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/mare_world_style.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic;
varying vec3 tint;
varying float occ;
varying vec3 wp;
void vertex() {
	tint = pow(COLOR.rgb, vec3(2.2)); occ = COLOR.a;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = wind_bend(VERTEX, MODEL_MATRIX, wp, TIME);
}
void fragment() {
	float gentle = mix(0.62, 1.0, alive) * mare_visual_toon;
	if (UV.x > 1.5) {   // 나무껍질: 세로로 갈라진 골 + 아래쪽 이끼
		float a = atan(NORMAL.x, NORMAL.z) * 3.0 + wp.x * 6.0 + wp.z * 6.0;
		float r = vn(vec2(a * 2.2, wp.y * 1.6)) * 0.6 + vn(vec2(a * 6.0, wp.y * 5.0)) * 0.4;
		vec3 bark = mix(tint * mix(0.45, 1.15, smoothstep(0.25, 0.65, r)), vec3(0.09, 0.13, 0.04), smoothstep(0.55, 0.85, vn(wp.xz * 2.0 + wp.y)) * 0.35);
		ALBEDO = alive > 0.5 ? mare_outdoor_color(bark, 0.91, 0.30) : mare_outdoor_color(bark, 0.96, 0.30);
	}
	else {
		// Mip footprints stay inside the original 4×3 tile, including distance.
		vec2 atlas_size = vec2(textureSize(leaves, 0));
		vec2 footprint = max(abs(dFdx(UV) * atlas_size), abs(dFdy(UV) * atlas_size));
		float lod = clamp(log2(max(max(footprint.x, footprint.y), 1.0)), 0.0, 7.0);
		vec2 grid = vec2(4.0, 3.0);
		vec2 safe_uv = clamp(UV, vec2(0.0), vec2(0.999999));
		vec2 tile = floor(safe_uv * grid);
		vec2 pad = min(vec2(0.48), grid * (exp2(ceil(lod)) * 0.5 + 1.0) / atlas_size);
		vec2 at = (tile + clamp(fract(safe_uv * grid), pad, 1.0 - pad)) / grid;
		vec4 t = textureLod(leaves, at, lod);
		ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.32;
		float dry = vn(wp.xz * 0.11) * 0.65 + vn(wp.xz * 0.6) * 0.35;   // 자리마다 마른 풀·젖은 풀
		vec3 c = t.rgb * tint * mix(vec3(0.72, 0.86, 0.66), vec3(1.10, 1.00, 0.78), smoothstep(0.3, 0.72, dry));
		c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.84);
		c *= mix(cloud_shade(wp.xz, TIME), 1.0, 0.52 * gentle);   // 구름 그림자
		c *= mix(1.12 * occ * occ, 0.92 * (0.42 + 0.58 * occ), gentle);
		ALBEDO = alive > 0.5 ? mare_outdoor_color(c, 0.86, 0.35) : mare_outdoor_color(c, 0.93, 0.40);
	}
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;   // 카드 앞뒤가 같은 명암
	ROUGHNESS = 0.9; SPECULAR = 0.15; BACKLIGHT = UV.x > 1.5 ? vec3(0.0) : mix(vec3(0.10, 0.15, 0.04), vec3(0.045, 0.058, 0.034), gentle);
}
