shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/cloth_wear.gdshaderinc"
#include "res://shaders/mare_character_style.gdshaderinc"
// 옷자락: 허리에서 멀수록 몸의 움직임을 늦게 따라오고, 옷감이 가벼울수록 물결친다(뼈 없이 폰에서도 가볍게)
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rou : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.3);
uniform vec4 bake_uv = vec4(0.0); // exact active garment UV atlas origin and inverse span; unset retains tiled cloth
uniform float brocade_k = 0.0;
uniform vec3 thread_tint : source_color = vec3(0.60, 0.41, 0.17);
uniform float uvs = 0.6;
uniform float flex = 0.5;     // 0 뻣뻣한 가죽 … 1 비단
uniform float reach = 2.0;    // 자락 길이(uv)
uniform vec3 sway = vec3(0.0);
uniform float stir = 0.0;     // 걷는 정도
uniform float rim = 0.0;
uniform float flare = 0.0;     // 돌 때 퍼지는 폭(m)
uniform vec3 mid = vec3(0.0);   // 골반 자리
uniform float art = 0.0;     // 1 = 원화에서 오려 입힌 옷: uv 는 그림 자리, 늘어진 길이는 uv2.y
void vertex() {
	lift = VERTEX.y;
	float k = clamp((art > 0.5 ? UV2.y : 1.0 - UV.y) / reach, 0.0, 1.0);
	vec3 rel = VERTEX - mid;
	float a = atan(rel.x, rel.z);
	k = k * k;
	vec3 od = normalize(vec3(rel.x, 0.0, rel.z) + vec3(0.0001));
	VERTEX += sway * k * mix(0.15, 1.0, smoothstep(-0.5, 0.4, dot(od, normalize(sway + vec3(0.00001)))));   // 다리 쪽으로는 덜 밀린다
	VERTEX.z += sign(rel.z) * smoothstep(0.02, 0.16, abs(rel.z)) * k * stir * 0.15;   // 걸음 폭만큼 앞뒤로 벌어져 다리가 뚫고 나오지 않는다
	VERTEX += od * k * flare + vec3(0.0, k * flare * 0.45, 0.0);
	float w = sin(a * 3.0 + TIME * (2.2 + 4.5 * stir) - k * 3.0) * 0.6 + sin(a * 7.0 - TIME * (3.0 + 5.0 * stir) + k * 5.0) * 0.4;
	vec3 out_dir = normalize(vec3(rel.x, 0.0, rel.z) + vec3(0.0001));
	VERTEX += out_dir * k * flex * (0.006 + 0.034 * stir) * (w + 0.55);
	NORMAL = normalize(NORMAL + cross(vec3(0.0, 1.0, 0.0), out_dir) * w * k * flex * (0.10 + 0.35 * stir));
}
void fragment() {
	vec2 u = (bake_uv.z > 0.0) ? (UV - bake_uv.xy) * bake_uv.zw : UV * uvs;
	vec3 rmap = texture(rou, u).rgb;
	vec3 ground_tint = mix(tint, thread_tint, brocade_k * rmap.g * 0.72);
	vec4 w = worn(texture(tex, u).rgb * ground_tint * mix(1.25, 1.0, art), mix(rmap.r, 0.86, art), UV);
	ALBEDO = mare_toon_color(w.rgb, 1.22, abs(dot(NORMAL, VIEW)));
	NORMAL_MAP = texture(nor, u).rgb;
	NORMAL_MAP_DEPTH = mix(1.1, 0.34, mare_visual_toon);
	ROUGHNESS = mix(w.a, min(w.a + 0.04, 1.0), mare_visual_toon);
	SPECULAR = mix(0.3, 0.15, mare_visual_toon);
	RIM = rim;
	RIM_TINT = 0.8;
}
