// 실물 스캔 풀·고사리·덤불(CC0): 사진 색·요철 그대로, 바람·헤침은 다른 풀과 같은 식. 유화풍 마감은 화면 전체(grade)가 맡는다.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/mare_world_style.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap;
uniform float leaf = 1.0;   // 0 = 바위·통나무(바람 없음, 뒤에서 비치지 않음)
varying vec3 wp; varying vec3 tint; varying float up;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; tint = COLOR.rgb; up = VERTEX.y;
	if (leaf > 0.5) VERTEX = wind_bend(VERTEX, MODEL_MATRIX, wp, TIME);
}
void fragment() {
	vec4 t = texture(tex, UV);
	float gentle = mix(0.62, 1.0, alive) * mare_visual_toon;
	if (leaf > 0.5) { ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.35; BACKLIGHT = mix(vec3(0.10, 0.14, 0.04), vec3(0.045, 0.058, 0.034), gentle); }
	vec3 c = t.rgb * tint * mix(cloud_shade(wp.xz, TIME), 1.0, 0.52 * gentle) * mix(leaf > 0.5 ? mix(0.45, 0.70, gentle) : 0.70, 1.0, smoothstep(0.0, 0.28, up));
	ALBEDO = alive > 0.5 ? mare_outdoor_color(c, 0.89, 0.30) : mare_outdoor_color(c, 0.95, 0.30);
	if (leaf > 0.5) {   // 잎은 하늘 쪽을 보게 눕혀 역광에서 새까맣게 죽지 않게
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.65)); EMISSION = ALBEDO * 0.05;
	} else { NORMAL_MAP = texture(nrm, UV).xyz; NORMAL_MAP_DEPTH = mix(1.0, 0.48, mare_visual_toon); }
	 ROUGHNESS = 0.88; SPECULAR = 0.2;
}
